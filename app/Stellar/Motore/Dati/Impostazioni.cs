using System;
using System.Collections.Generic;
using System.Linq;
using System.Text.RegularExpressions;
using D = System.Collections.Generic.Dictionary<string, object?>;

namespace Stellar;

// settings.json. Le voci restano in un dizionario, così quelle sconosciute si conservano; chi usa la classe
// vede solo proprietà e metodi, senza i nomi dei campi JSON. Le modifiche si scrivono con Salva().
public sealed class Impostazioni
{
    public const string UrlPredefinito = "https://raw.githubusercontent.com/Pietrothegamer/stellar/main/";
    static readonly string[] Temi = { "viola", "ciano", "blu", "rosso", "verde" };

    readonly FileJson json;
    readonly string file;
    readonly D d;

    Impostazioni(FileJson json, string file, D dati)
    {
        this.json = json; this.file = file; d = dati;
        Opzioni = new Opzioni(Json.Oggetto(d, "opt"));
        Discord = new ImpostazioniDiscord(Json.Oggetto(d, "discord"));
        BackupAutomatico = new ImpostazioniBackup(Json.Oggetto(d, "autoBackup"));
        Avvisi = new ImpostazioniAvvisi(Json.Oggetto(d, "notify"));
        Uso = new Utilizzo(Json.Oggetto(d, "usage"));
    }

    public static Impostazioni Carica(FileJson json, Percorsi percorsi, Diario diario)
    {
        var dati = DiFabbrica();
        if (json.Leggi(percorsi.Impostazioni) is D letti)
        {
            if (!letti.ContainsKey("opt"))
            {
                letti = ImpostazioniVecchie.Converti(letti);
                diario.Registra("Impostazioni della versione precedente convertite");
            }
            Unisci(dati, letti);
        }
        Correggi(dati);
        return new Impostazioni(json, percorsi.Impostazioni, dati);
    }

    public bool Salva() => json.Scrivi(file, d);

    public Opzioni Opzioni { get; }
    public ImpostazioniDiscord Discord { get; }
    public ImpostazioniBackup BackupAutomatico { get; }
    public ImpostazioniAvvisi Avvisi { get; }
    public Utilizzo Uso { get; }

    // "max", "bal", "none" o "custom"
    public string Profilo { get => Leggi("profile"); set => d["profile"] = value; }
    public string SelezionatoId { get => Leggi("selectedId"); set => d["selectedId"] = value; }
    // "name", "recent" o "hours"
    public string Ordinamento { get => Leggi("sort"); set => d["sort"] = value; }
    public string Vista { get => Leggi("view"); set => d["view"] = value; }
    public string Filtro { get => Leggi("filter"); set => d["filter"] = value; }
    public int GrandezzaCopertine { get => (int)Json.Numero(d, "coverSize", 160); set => d["coverSize"] = Math.Min(260, Math.Max(130, value)); }
    public string UrlAggiornamenti { get => Leggi("updateUrl"); set => d["updateUrl"] = value; }
    public bool AggiornaDaSolo { get => Si("autoUpdate"); set => d["autoUpdate"] = value; }
    public string PianoPrestazioni { get => Leggi("perfPlan"); set => d["perfPlan"] = value; }
    public bool SteamCollegato { get => Si("steamLinked"); set => d["steamLinked"] = value; }
    public string SteamNome { get => Leggi("steamName"); set => d["steamName"] = value; }
    public string Tema { get => Leggi("theme"); set => d["theme"] = value; }
    public string Bagliore { get => Leggi("glow"); set => d["glow"] = value; }
    public bool Animazioni { get => Si("anim"); set => d["anim"] = value; }
    public bool Led { get => Si("led"); set => d["led"] = value; }
    public bool Titoli { get => Si("titles"); set => d["titles"] = value; }
    public string ModoFinestra { get => Leggi("windowMode"); set => d["windowMode"] = value; }
    public bool AvvioConWindows { get => Si("autostart"); set => d["autostart"] = value; }
    public bool AvvioRidotto { get => Si("startMin"); set => d["startMin"] = value; }
    public string Lingua { get => Leggi("lang"); set => d["lang"] = value; }
    public bool RiduciDuranteIlGioco { get => Si("minimizeOnGame"); set => d["minimizeOnGame"] = value; }
    public string CartellaBackup { get => Leggi("backupDir"); set => d["backupDir"] = value; }
    public string UltimaNovita { get => Leggi("lastNews"); set => d["lastNews"] = value; }
    public string PresentMon { get => Leggi("presentMon"); set => d["presentMon"] = value; }
    public bool FpsAutomatici { get => Si("fpsAuto"); set => d["fpsAuto"] = value; }
    public string PrimaVersione { get => Leggi("firstVersion"); set => d["firstVersion"] = value; }

    public IReadOnlyList<string> CartelleExtra { get => Testi("extraDirs"); set => d["extraDirs"] = value.Cast<object?>().ToList(); }

    public IReadOnlyList<ProgrammaSfondo> Programmi
    {
        get => Json.Elenco(d, "programs").OfType<D>()
            .Select(p => new ProgrammaSfondo(Json.Testo(p, "name"), Json.Testo(p, "cat"), Json.Testo(p, "action"))).ToList();
        set => d["programs"] = value.Select(p => (object?)Programma(p.Nome, p.Categoria, p.Azione)).ToList();
    }

    public IReadOnlyList<string> Preferiti => Testi("favs");
    public bool Preferito(string id) => Preferiti.Contains(id, StringComparer.OrdinalIgnoreCase);
    public void ImpostaPreferito(string id, bool si)
    {
        var l = Preferiti.Where(x => !string.Equals(x, id, StringComparison.OrdinalIgnoreCase)).ToList();
        if (si) l.Add(id);
        d["favs"] = l.Cast<object?>().ToList();
    }

    // null = nessuna scelta per quel gioco
    public string? CopertinaScelta(string id) => Voce("covers", id);
    public void ImpostaCopertina(string id, string? immagine) => Imposta("covers", id, immagine);
    public string? ProfiloGioco(string id) => Voce("gameProfiles", id);
    public void ImpostaProfiloGioco(string id, string? profilo) => Imposta("gameProfiles", id, profilo);

    public static string CategoriaProgramma(string nome)
    {
        string n = (nome ?? "").ToLowerInvariant();
        bool Inizia(string modello) => Regex.IsMatch(n, "^(" + modello + ")");
        if (Inizia("spotify|itunes|vlc|musicbee|deezer|applemusic")) return "Musica";
        if (Inizia("onedrive|dropbox|googledrivefs|icloud")) return "Cloud";
        if (Inizia("msedge|chrome|firefox|opera|brave|vivaldi")) return "Browser";
        if (Inizia("discord|teams|ms-teams|slack|telegram|whatsapp|skype|zoom")) return "Chat";
        if (Inizia("obs|obs64|streamlabs|shadowplay|nvidia share")) return "Registrazione";
        if (Inizia("adobe|creative cloud|ccxprocess")) return "Grafica";
        return "Altro";
    }

    string Leggi(string nome) => Json.Testo(d, nome);
    bool Si(string nome) => Json.Booleano(d, nome);
    List<string> Testi(string nome) => Json.Elenco(d, nome).OfType<string>().Where(x => x.Length > 0).ToList();
    string? Voce(string gruppo, string id)
    {
        string v = Json.Testo(Json.Oggetto(d, gruppo), id);
        return v.Length == 0 ? null : v;
    }
    void Imposta(string gruppo, string id, string? valore)
    {
        var o = Json.Oggetto(d, gruppo);
        if (valore == null) o.Remove(id); else o[id] = valore;
    }

    internal static D Programma(string nome, string categoria, string azione) => Nuovo(("name", nome), ("cat", categoria), ("action", azione));

    static D Nuovo(params (string nome, object? valore)[] voci)
    {
        var o = Json.Dizionario();
        foreach (var (nome, valore) in voci) o[nome] = valore;
        return o;
    }

    static D DiFabbrica() => Nuovo(
        ("opt", Nuovo(("power", true), ("close", true), ("lower", true), ("ram", true), ("gamemode", true), ("dvr", true), ("gameprio", true), ("smart", true), ("reopen", false))),
        ("profile", "max"),
        ("programs", new List<object?> { Programma("Spotify", "Musica", "close"), Programma("OneDrive", "Cloud", "close"), Programma("msedge", "Browser", "close"), Programma("Discord", "Chat", "lower") }),
        ("gameProfiles", Json.Dizionario()),
        ("selectedId", "steam:2807960"),
        ("sort", "name"), ("view", "grid"), ("filter", "all"), ("coverSize", 160),
        ("favs", new List<object?>()),
        ("updateUrl", UrlPredefinito), ("autoUpdate", true),
        ("perfPlan", ""),
        ("steamLinked", false), ("steamName", ""),
        ("theme", "viola"), ("glow", "media"), ("anim", true), ("led", true), ("titles", true),
        ("covers", Json.Dizionario()),
        ("windowMode", "normal"),
        ("autostart", false), ("startMin", false), ("lang", "it"),
        ("notify", Nuovo(("ok", true), ("err", true), ("update", true), ("game", true))),
        ("minimizeOnGame", true),
        ("extraDirs", new List<object?>()),
        ("backupDir", ""),
        ("autoBackup", Nuovo(("on", false), ("dir", ""), ("last", ""))),
        ("discord", Nuovo(("presence", false), ("showGame", true), ("id", ""), ("name", ""), ("avatar", ""))),
        ("lastNews", ""),
        ("presentMon", ""), ("fpsAuto", false),
        ("usage", Nuovo(("opens", 0), ("launches", 0), ("lastOpenMs", 0), ("avgOpenMs", 0))),
        ("firstVersion", ""));

    // I gruppi si uniscono voce per voce; le scelte per gioco si prendono intere. Un gruppo rovinato resta di fabbrica.
    static void Unisci(D fabbrica, D letti)
    {
        foreach (var c in letti)
        {
            if (fabbrica.TryGetValue(c.Key, out var v) && v is D gruppo && !c.Key.Equals("gameProfiles", StringComparison.OrdinalIgnoreCase) && !c.Key.Equals("covers", StringComparison.OrdinalIgnoreCase))
            {
                if (c.Value is D nuovo) Unisci(gruppo, nuovo);
            }
            else fabbrica[c.Key] = c.Value;
        }
    }

    static void Correggi(D d)
    {
        if (Json.Testo(d, "updateUrl").Trim().Length == 0) d["updateUrl"] = UrlPredefinito;
        string tema = Json.Testo(d, "theme").ToLowerInvariant();
        d["theme"] = Temi.Contains(tema) ? tema : "viola";
        d["coverSize"] = (int)Math.Min(260, Math.Max(130, Json.Numero(d, "coverSize", 160)));
        d["favs"] = Json.Elenco(d, "favs").Where(x => x is string { Length: > 0 }).ToList();
        d["programs"] = Json.Elenco(d, "programs").Where(x => x is D p && Json.Testo(p, "name").Length > 0).ToList();
        d["extraDirs"] = Json.Elenco(d, "extraDirs").Where(x => x is string { Length: > 0 }).ToList();
        Json.Oggetto(d, "gameProfiles");
        Json.Oggetto(d, "covers").Remove("");
        // la Libreria si apre sempre sui giochi installati
        string filtro = Json.Testo(d, "filter");
        if (filtro == "todo" || filtro == "inst") d["filter"] = "all";
    }
}
