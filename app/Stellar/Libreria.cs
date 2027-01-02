using System;
using System.Collections.Generic;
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
    public string? Copertina { get; set; }
    public bool Verticale { get; set; }
    public string Stato => Installato ? Negozio : Negozio + ", da installare";
    public string Iniziale => Nome.Length > 0 ? Nome.Substring(0, 1).ToUpperInvariant() : "?";
    public string? SteamId => Id.StartsWith("steam:", StringComparison.Ordinal) ? Id.Substring(6) : null;
}

// Legge i dati salvati da Stellar 3.6. Non scrive mai niente.
public static class Libreria
{
    public static string CartellaDati => Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData), "StellarLauncher");

    public static List<Gioco> Leggi(string file)
    {
        if (!File.Exists(file)) return new List<Gioco>();
        var json = new JavaScriptSerializer { MaxJsonLength = 64 * 1024 * 1024 };
        if (json.DeserializeObject(File.ReadAllText(file)) is not Dictionary<string, object?> radice) return new List<Gioco>();
        var visti = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
        var giochi = new List<Gioco>();
        // prima quelli installati: se un gioco è in più elenchi vale il primo
        foreach (var (elenco, installato) in new[] { ("scanned", true), ("manual", true), ("owned", false) })
        {
            if (!radice.TryGetValue(elenco, out var v) || v is not object[] voci) continue;
            foreach (var g in voci.OfType<Dictionary<string, object?>>())
            {
                string id = Testo(g, "Id"), nome = Testo(g, "Name");
                if (id.Length == 0 || nome.Length == 0 || !visti.Add(id)) continue;
                giochi.Add(new Gioco(id, nome, Testo(g, "Source"), installato));
            }
        }
        return giochi;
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
            g.Copertina = f ?? Esiste(Path.Combine(cartellaImmagini, id + "_header.jpg"))
                            ?? (indice.TryGetValue(id + "|header.jpg", out var h) ? h : null);
        }
    }

    static string? Esiste(string f) => File.Exists(f) ? f : null;
}
