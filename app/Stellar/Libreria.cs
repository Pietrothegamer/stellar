using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Text.RegularExpressions;

namespace Stellar;

public sealed class Gioco
{
    public Gioco(string id, string nome, string negozio, bool installato)
    {
        Id = id; Nome = nome; Negozio = negozio; Installato = installato;
    }
    public string Id { get; }
    public string Nome { get; }
    public string Negozio { get; }
    public bool Installato { get; }
    public string Avvio { get; set; } = "";
    public string Cartella { get; set; } = "";
    public string Processo { get; set; } = "";
    public string Eseguibile { get; set; } = "";
    public string Prova { get; set; } = "";   // scheda del negozio: se sparisce, il gioco non c'è più
    public bool Extra { get; set; }   // trovato in una cartella extra
    public IReadOnlyList<string> AltriNegozi { get; set; } = Array.Empty<string>();
    public bool CopertinaScelta { get; set; }
    public double Secondi { get; set; }
    public DateTime? Ultima { get; set; }
    public int Sessioni { get; set; }
    public bool Preferito { get; set; }
    public string? Copertina { get; set; }
    public bool Verticale { get; set; }
    public string? Sfondo { get; set; }
    public string Stato => Installato ? Negozio : Negozio + ", da installare";
    public string Tempo => Secondi > 0 ? Testi.Ore(Secondi) + (Ultima is { } u ? ", " + Testi.QuantoFa(u, DateTime.Now) : "") : "mai giocato";
    public string UltimaVolta => "ultima: " + Testi.QuantoFa(Ultima, DateTime.Now);
    public string Iniziale => Nome.Length > 0 ? Nome.Substring(0, 1).ToUpperInvariant() : "?";
    public string? SteamId => Id.StartsWith("steam:", StringComparison.Ordinal) ? Id.Substring(6) : null;
}

// Legge i dati salvati. Non scrive mai la libreria (se deve recuperare un file rovinato lo annota nel registro).
public static class Libreria
{
    // STELLAR_DATI: cartella di dati finti per le prove, così non si toccano quelli veri
    public static string CartellaDati => Environment.GetEnvironmentVariable("STELLAR_DATI") is { Length: > 0 } prova ? prova : Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData), "StellarLauncher");

    // presente: quali giochi installati ci sono ancora (di solito ControlloInstallato). Gli altri restano solo tra quelli da installare.
    public static List<Gioco> Leggi(string file, Func<Gioco, bool>? presente = null)
    {
        var (_, _, json) = Dati(Path.GetDirectoryName(Path.GetFullPath(file))!);
        if (json.Leggi(file) is not Dictionary<string, object?> radice) return new List<Gioco>();
        List<Gioco> Elenco(string nome, bool installato) => Json.Elenco(radice, nome).OfType<Dictionary<string, object?>>()
            .Select(d => VociLibreria.Leggi(d, installato)).Where(g => g.Id.Length > 0 && g.Nome.Length > 0).ToList();

        var giochi = UnioneLibreria.Unisci(Elenco("scanned", true).Where(g => presente == null || presente(g)),
                                           Elenco("manual", true).Where(g => presente == null || presente(g)));
        var visti = new HashSet<string>(giochi.Select(g => g.Id), StringComparer.OrdinalIgnoreCase);
        giochi.AddRange(Elenco("owned", false).Where(g => visti.Add(g.Id)));
        return giochi;
    }

    // Ore totali, anche dei giochi disinstallati, e numero di partite registrate
    public static (double Secondi, int Partite) Totali(string cartella, IReadOnlyDictionary<string, DatiSteam>? steam = null)
    {
        var (percorsi, _, json) = Dati(cartella);
        var ore = Statistiche.Carica(json, percorsi).Giochi.ToDictionary(g => g.Key, g => g.Value, StringComparer.OrdinalIgnoreCase);
        // contano anche i giochi disinstallati: le ore restano tue
        if (steam != null)
            foreach (var s in steam)
                ore["steam:" + s.Key] = Math.Max(ore.TryGetValue("steam:" + s.Key, out var nostre) ? nostre : 0, s.Value.Minuti * 60.0);
        return (ore.Values.Sum(), Sessioni.Carica(json, percorsi).Elenco.Count);
    }

    // Ore, ultima partita, sessioni, preferiti e copertine scelte salvati da Stellar
    public static void AggiungiOre(List<Gioco> giochi, string cartella, IReadOnlyDictionary<string, DatiSteam>? steam = null)
    {
        var (percorsi, diario, json) = Dati(cartella);
        var ore = Statistiche.Carica(json, percorsi);
        var sessioni = Sessioni.Carica(json, percorsi).Elenco.GroupBy(s => s.Id, StringComparer.OrdinalIgnoreCase)
            .ToDictionary(g => g.Key, g => g.Count(), StringComparer.OrdinalIgnoreCase);
        var impostazioni = Impostazioni.Carica(json, percorsi, diario);
        foreach (var g in giochi)
        {
            g.Secondi = ore.Secondi(g.Id);
            g.Ultima = ore.UltimaVolta(g.Id);
            g.Sessioni = sessioni.TryGetValue(g.Id, out int n) ? n : 0;
            g.Preferito = impostazioni.Preferito(g.Id);
            if (steam != null && g.SteamId is { } numero && steam.TryGetValue(numero, out var dati))
            {
                g.Secondi = Math.Max(g.Secondi, dati.Minuti * 60.0);
                if (dati.Ultima is { } u && !(g.Ultima >= u)) g.Ultima = u;
            }
            if (impostazioni.CopertinaScelta(g.Id) is not { } nome) continue;
            string immagine = Path.Combine(percorsi.CopertineScelte, nome);
            if (!File.Exists(immagine)) continue;
            g.Copertina = g.Sfondo = immagine;
            g.Verticale = nome.EndsWith("_v.jpg", StringComparison.OrdinalIgnoreCase);
            g.CopertinaScelta = true;
        }
    }

    static (Percorsi, Diario, FileJson) Dati(string cartella)
    {
        var percorsi = new Percorsi(cartella);
        var diario = new Diario(percorsi);
        return (percorsi, diario, new FileJson(percorsi, diario));
    }
}

// Cerca le copertine tra le immagini di Steam e quelle già scaricate da Stellar
public static class Copertine
{
    static readonly string[] Verticali = { "library_600x900.jpg", "library_600x900_2x.jpg", "library_capsule.jpg", "library_capsule_2x.jpg" };

    public static Dictionary<string, string> IndiceSteam(string? steam)
    {
        var indice = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase);
        if (string.IsNullOrEmpty(steam)) return indice;
        string radice = Path.Combine(steam, "appcache", "librarycache");
        if (!Directory.Exists(radice)) return indice;
        foreach (string f in Directory.EnumerateFiles(radice, "*.jpg", SearchOption.AllDirectories))
        {
            string nome = Path.GetFileName(f), relativo = f.Substring(radice.Length + 1);
            var m = Regex.Match(nome, @"^(\d+)_(.+)$");
            if (!m.Success) m = Regex.Match(relativo, @"^(\d+)\\(?:.*\\)?([^\\]+)$");
            if (!m.Success) continue;
            string chiave = m.Groups[1].Value + "|" + m.Groups[2].Value;
            if (!indice.ContainsKey(chiave)) indice[chiave] = f;
        }
        return indice;
    }

    public static void Assegna(IEnumerable<Gioco> giochi, Dictionary<string, string> indice, string cartellaImmagini)
    {
        foreach (var g in giochi)
        {
            if (g.CopertinaScelta || g.SteamId is not { } id) continue;
            string? f = Verticali.Select(n => indice.TryGetValue(id + "|" + n, out var p) ? p : null).FirstOrDefault(p => p != null)
                        ?? Esiste(Path.Combine(cartellaImmagini, id + "_portrait.jpg"));
            g.Verticale = f != null;
            g.Sfondo = (indice.TryGetValue(id + "|library_hero.jpg", out var s) ? s : null) ?? Esiste(Path.Combine(cartellaImmagini, id + "_bg.jpg"));
            g.Copertina = f ?? Esiste(Path.Combine(cartellaImmagini, id + "_header.jpg"))
                            ?? (indice.TryGetValue(id + "|header.jpg", out var h) ? h : null);
        }
    }

    static string? Esiste(string f) => File.Exists(f) ? f : null;
}
