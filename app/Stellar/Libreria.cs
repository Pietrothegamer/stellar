using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Linq;
using System.Text.RegularExpressions;
using System.Web.Script.Serialization;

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

// Legge i dati salvati da Stellar 3.6. Non scrive mai niente.
public static class Libreria
{
    // STELLAR_DATI: cartella di dati finti per le prove, così non si toccano quelli veri
    public static string CartellaDati => Environment.GetEnvironmentVariable("STELLAR_DATI") is { Length: > 0 } prova ? prova : Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData), "StellarLauncher");

    public static List<Gioco> Leggi(string file)
    {
        if (LeggiOggetto(file) is not { } radice) return new List<Gioco>();
        var visti = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
        var giochi = new List<Gioco>();
        // prima quelli installati: se un gioco è in più elenchi vale il primo
        foreach (var (elenco, installato) in new[] { ("scanned", true), ("manual", true), ("owned", false) })
        {
            if (!radice.TryGetValue(elenco, out var v) || v is not object[] voci) continue;
            foreach (var g in voci.OfType<Dictionary<string, object?>>().Select(SenzaMaiuscole))
            {
                string id = Testo(g, "Id"), nome = Testo(g, "Name");
                if (id.Length == 0 || nome.Length == 0 || !visti.Add(id)) continue;
                giochi.Add(new Gioco(id, nome, Testo(g, "Source"), installato) { Avvio = Testo(g, "Launch"), Cartella = Testo(g, "Dir") });
            }
        }
        return giochi;
    }

    // Ore totali, anche dei giochi disinstallati, e numero di partite registrate
    public static (double Secondi, int Partite) Totali(string cartella)
    {
        var ore = LeggiOggetto(Path.Combine(cartella, "stats.json"));
        double tot = ore != null && ore.TryGetValue("games", out var a) && a is Dictionary<string, object?> d
            ? d.Values.Where(v => v is IConvertible and not string).Sum(v => Convert.ToDouble(v, CultureInfo.InvariantCulture)) : 0;
        return (tot, LeggiJson(Path.Combine(cartella, "sessions.json")) switch { object[] e => e.Length, Dictionary<string, object?> => 1, _ => 0 });
    }

    // Ore, ultima partita, sessioni e preferiti salvati da Stellar
    public static void AggiungiOre(List<Gioco> giochi, string cartella)
    {
        var ore = LeggiOggetto(Path.Combine(cartella, "stats.json"));
        var perGioco = ore != null && ore.TryGetValue("games", out var a) ? a as Dictionary<string, object?> : null;
        var ultime = ore != null && ore.TryGetValue("last", out var b) ? b as Dictionary<string, object?> : null;
        var sessioni = (LeggiJson(Path.Combine(cartella, "sessions.json")) switch
        {
            object[] elenco => elenco.OfType<Dictionary<string, object?>>(),
            Dictionary<string, object?> una => new[] { una },   // PowerShell salva un elenco di un solo elemento senza parentesi
            _ => Enumerable.Empty<Dictionary<string, object?>>()
        }).GroupBy(s => Testo(s, "id")).ToDictionary(g => g.Key, g => g.Count(), StringComparer.OrdinalIgnoreCase);
        var impostazioni = LeggiOggetto(Path.Combine(cartella, "settings.json"));
        object? favs = null;
        impostazioni?.TryGetValue("favs", out favs);
        var preferiti = new HashSet<string>(favs switch { object[] e => e.OfType<string>(), string s => new[] { s }, _ => Enumerable.Empty<string>() }, StringComparer.OrdinalIgnoreCase);
        foreach (var g in giochi)
        {
            if (perGioco != null && perGioco.TryGetValue(g.Id, out var s) && s is IConvertible and not string) g.Secondi = Convert.ToDouble(s, CultureInfo.InvariantCulture);
            if (ultime != null && DateTime.TryParse(Testo(ultime, g.Id), CultureInfo.InvariantCulture, DateTimeStyles.AdjustToUniversal | DateTimeStyles.AssumeUniversal, out var d)) g.Ultima = d.ToLocalTime();
            g.Sessioni = sessioni.TryGetValue(g.Id, out int n) ? n : 0;
            g.Preferito = preferiti.Contains(g.Id);
        }
    }

    static object? LeggiJson(string file) =>
        File.Exists(file) ? new JavaScriptSerializer { MaxJsonLength = 64 * 1024 * 1024 }.DeserializeObject(File.ReadAllText(file)) : null;

    // i nomi dei campi si leggono senza distinguere maiuscole e minuscole, come faceva PowerShell
    static Dictionary<string, object?>? LeggiOggetto(string file) => LeggiJson(file) is Dictionary<string, object?> d ? SenzaMaiuscole(d) : null;

    static Dictionary<string, object?> SenzaMaiuscole(Dictionary<string, object?> d)
    {
        var r = new Dictionary<string, object?>(StringComparer.OrdinalIgnoreCase);
        foreach (var v in d) r[v.Key] = v.Value is Dictionary<string, object?> f ? SenzaMaiuscole(f) : v.Value;
        return r;
    }

    static string Testo(Dictionary<string, object?> g, string campo) => g.TryGetValue(campo, out var v) ? v as string ?? "" : "";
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
            if (g.SteamId is not { } id) continue;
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
