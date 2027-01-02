using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Text.RegularExpressions;
using D = System.Collections.Generic.Dictionary<string, object?>;

namespace Stellar;

public sealed class EsitoSteam
{
    public int Scaricati { get; internal set; }         // giochi con dati o copertine nuove
    public bool SteamNonRisponde { get; internal set; }  // riprovare tra 5 minuti
    public bool Altri { get; internal set; }             // ne restano: richiamare più tardi
}

// Nomi, immagini e giochi posseduti presi da Steam, pochi alla volta. Non è fatta per più thread insieme.
// Quando chiamarla decide chi la usa: Steam accetta circa 200 richieste ogni 5 minuti (tra un gruppo e l'altro
// aspettare 75 secondi, 5 minuti se non risponde) e durante il gioco non si scarica niente.
public sealed class SincronizzaSteam
{
    const int GiorniPrimaDiRiprovare = 14;
    readonly Percorsi percorsi;
    readonly IRete rete;
    readonly Func<DateTime> adesso;
    readonly NomiSteam nomi;
    readonly HashSet<string> verticaliProvate = new HashSet<string>();

    public SincronizzaSteam(Percorsi percorsi, FileJson json, IRete rete, Func<DateTime>? adesso = null)
    {
        this.percorsi = percorsi; this.rete = rete; this.adesso = adesso ?? (() => DateTime.Now);
        nomi = NomiSteam.Carica(json, percorsi);
    }

    // Aggiorna l'elenco "da installare" e risponde con i giochi di cui non si conosce ancora il nome, i più giocati per primi
    public IReadOnlyList<string> AggiornaPosseduti(IReadOnlyDictionary<string, DatiSteam> giochi, ArchivioLibreria archivio)
    {
        var installati = new HashSet<string>(archivio.Trovati.Select(g => Json.Testo(g, "Id")), StringComparer.OrdinalIgnoreCase);
        var elenco = new List<D>();
        var daFare = new List<string>();
        foreach (var g in giochi.OrderByDescending(x => x.Value.Minuti).ThenBy(x => long.TryParse(x.Key, out long n) ? n : long.MaxValue))
        {
            if (installati.Contains("steam:" + g.Key)) continue;
            var voce = nomi.Voce(g.Key);
            if (voce == null) { daFare.Add(g.Key); continue; }
            if (Json.Testo(voce, "type") != "game" || Json.Testo(voce, "name").Length == 0) continue;
            var d = VociLibreria.Scrivi(new Gioco("steam:" + g.Key, Json.Testo(voce, "name"), "Steam", false) { Avvio = "steam://rungameid/" + g.Key });
            d["Installed"] = false;
            elenco.Add(d);
        }
        string Firma(IEnumerable<D> l) => string.Join("|", l.Select(g => Json.Testo(g, "Id") + " " + Json.Testo(g, "Name")));
        // Steam chiuso o dati non leggibili: resta l'elenco di prima
        if (giochi.Count > 0 && Firma(archivio.Posseduti) != Firma(elenco))
        {
            archivio.Posseduti.Clear();
            archivio.Posseduti.AddRange(elenco);
            archivio.Salva();
        }
        return daFare;
    }

    // Fino a 40 nomi, senza immagini
    public EsitoSteam ScaricaNomi(IReadOnlyList<string> ids) => Gruppo(ids.Take(40).ToList(), false, new HashSet<string>(), ids.Count > 40);

    // Fino a 20 giochi senza immagini: per gli installati copertina e sfondo, per quelli da installare solo la copertina
    public EsitoSteam ScaricaImmagini(IReadOnlyList<Gioco> installati, IReadOnlyList<Gioco> daInstallare)
    {
        var ids = new List<string>();
        var leggeri = new HashSet<string>();
        foreach (var g in installati)
        {
            if (g.SteamId is not { } id || ids.Contains(id)) continue;
            var voce = nomi.Voce(id);
            if (voce != null && (g.Copertina != null && g.Sfondo != null || Recente(voce, "at"))) continue;
            ids.Add(id);
        }
        foreach (var g in daInstallare)
        {
            if (g.SteamId is not { } id || ids.Contains(id) || g.Copertina != null) continue;
            if (nomi.Voce(id) is { } voce && Recente(voce, "img")) continue;
            ids.Add(id); leggeri.Add(id);
        }
        return Gruppo(ids.Take(20).ToList(), true, leggeri, ids.Count > 20);
    }

    // Copertine verticali che Steam non ha messo sul PC: una sola richiesta per 50 giochi
    public EsitoSteam ScaricaVerticali(IReadOnlyList<Gioco> giochi)
    {
        var esito = new EsitoSteam();
        var tutti = giochi.Where(g => !g.Verticale && g.SteamId != null).Select(g => g.SteamId!).Distinct()
            .Where(id => Regex.IsMatch(id, @"^\d+$") && !verticaliProvate.Contains(id) && !(nomi.Voce(id) is { } v && Recente(v, "port"))).ToList();
        var ids = tutti.Take(50).ToList();
        esito.Altri = tutti.Count > ids.Count;
        if (ids.Count == 0) return esito;
        foreach (string id in ids) verticaliProvate.Add(id);   // una prova sola per ogni apertura

        string domanda = "{\"ids\":[" + string.Join(",", ids.Select(id => "{\"appid\":" + id + "}")) + "],\"context\":{\"language\":\"italian\",\"country_code\":\"IT\"},\"data_request\":{\"include_assets\":true}}";
        var risposta = Oggetto(rete.Testo("https://api.steampowered.com/IStoreBrowseService/GetItems/v1/?input_json=" + Uri.EscapeDataString(domanda), 15));
        if (risposta == null || !risposta.TryGetValue("response", out var r) || r is not D corpo || Json.Elenco(corpo, "store_items").Count == 0)
        {
            esito.SteamNonRisponde = true;
            return esito;
        }

        var falliti = new HashSet<string>();
        foreach (var voce in Json.Elenco(corpo, "store_items").OfType<D>())
        {
            string id = Json.Testo(voce, "appid");
            if (!ids.Contains(id) || !voce.TryGetValue("assets", out var a) || a is not D immagini) continue;
            string capsula = Json.Testo(immagini, "library_capsule"), modello = Json.Testo(immagini, "asset_url_format");
            if (capsula.Length == 0 || modello.Length == 0) continue;
            // sotto i 4 KB è il riquadro vuoto di Steam, non una copertina
            bool? salvata = Salva("https://shared.steamstatic.com/store_item_assets/" + modello.Replace("${FILENAME}", capsula), id + "_portrait.jpg", 4096);
            if (salvata == null) falliti.Add(id);
            else if (salvata == true) esito.Scaricati++;
        }

        bool cambiato = false;
        foreach (string id in ids.Where(i => !falliti.Contains(i)))
            if (nomi.Voce(id) is { } v) { v["port"] = Date.Scrivi(adesso()); cambiato = true; }
        if (cambiato) nomi.Salva();
        return esito;
    }

    EsitoSteam Gruppo(List<string> ids, bool immagini, HashSet<string> leggeri, bool altri)
    {
        var esito = new EsitoSteam { Altri = altri };
        foreach (string id in ids)
        {
            var voce = Dettagli(id, immagini, leggeri.Contains(id));
            if (voce == null) { esito.SteamNonRisponde = true; break; }
            if (immagini) voce["img"] = voce["at"];
            nomi.Imposta(id, voce);
            esito.Scaricati++;
        }
        if (esito.Scaricati > 0) nomi.Salva();
        return esito;
    }

    // null = Steam non risponde (di solito troppe richieste)
    D? Dettagli(string id, bool immagini, bool soloCopertina)
    {
        var risposta = Oggetto(rete.Testo($"https://store.steampowered.com/api/appdetails?appids={Uri.EscapeDataString(id)}&l=italian", 8));
        if (risposta == null) return null;
        var voce = Json.Dizionario();
        voce["name"] = ""; voce["type"] = "none"; voce["header"] = ""; voce["bg"] = ""; voce["desc"] = ""; voce["at"] = Date.Scrivi(adesso());
        if (!risposta.TryGetValue(id, out var e) || e is not D scheda || !Json.Booleano(scheda, "success") || !scheda.TryGetValue("data", out var x) || x is not D dati) return voce;

        string descrizione = Regex.Replace(Json.Testo(dati, "short_description"), "<[^>]+>", "").Replace("&quot;", "\"").Replace("&amp;", "&").Replace("&#39;", "'");
        voce["name"] = Json.Testo(dati, "name"); voce["type"] = Json.Testo(dati, "type"); voce["header"] = Json.Testo(dati, "header_image");
        voce["bg"] = Json.Testo(dati, "background_raw"); voce["desc"] = descrizione.Trim();
        if (immagini)
        {
            if (Json.Testo(voce, "header").Length > 0) Salva(Json.Testo(voce, "header"), id + "_header.jpg", 1024);
            if (!soloCopertina && Json.Testo(voce, "bg").Length > 0) Salva(Json.Testo(voce, "bg"), id + "_bg.jpg", 1024);
        }
        return voce;
    }

    // true salvata (o c'era già), false scartata perché troppo piccola, null non scaricata.
    // Passa da un file provvisorio: la finestra non deve mai leggere un'immagine a metà.
    bool? Salva(string indirizzo, string nome, int minimo)
    {
        string destinazione = Path.Combine(percorsi.Immagini, nome), provvisorio = destinazione + ".tmp";
        try
        {
            if (File.Exists(destinazione)) return true;
            Directory.CreateDirectory(percorsi.Immagini);
            if (!rete.Scarica(indirizzo, provvisorio, 10)) { File.Delete(provvisorio); return null; }
            if (new FileInfo(provvisorio).Length < minimo) { File.Delete(provvisorio); return false; }
            File.Move(provvisorio, destinazione);
            return true;
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException) { return null; }
    }

    bool Recente(D voce, string campo) => Date.Leggi(Json.Testo(voce, campo)) is { } d && (adesso() - d).TotalDays < GiorniPrimaDiRiprovare;

    static D? Oggetto(string? testo)
    {
        if (testo == null) return null;
        try { return Json.Leggi(testo) as D; }
        catch (Exception e) when (e is ArgumentException or InvalidOperationException) { return null; }
    }
}
