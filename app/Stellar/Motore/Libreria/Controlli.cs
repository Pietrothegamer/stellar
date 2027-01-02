using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Text.RegularExpressions;

namespace Stellar;

// Il programma del gioco dentro la sua cartella: livello per livello, fermandosi presto. "" se non c'è.
public static class CercaEseguibile
{
    static readonly Regex Scarti = new Regex("unins|setup|install|crash|redist|^vc_|dxsetup|dotnet|helper|report|^eac|easyanticheat|battleye|beservice|touchup|cleanup|prereq", RegexOptions.IgnoreCase);

    public static string Trova(string cartella, string nome)
    {
        if (cartella.Length == 0 || !Directory.Exists(cartella)) return "";
        string voluto = Pulito(nome);
        var livello = new List<string> { cartella };
        int viste = 0;
        for (int profondita = 0; profondita < 6 && livello.Count > 0; profondita++)
        {
            var sotto = new List<string>();
            string migliore = "";
            double punti = -1;
            foreach (string c in livello)
            {
                if (++viste > 500) break;
                try
                {
                    foreach (var f in new DirectoryInfo(c).GetFiles("*.exe"))
                    {
                        string senza = Path.GetFileNameWithoutExtension(f.Name);
                        if (Scarti.IsMatch(senza)) continue;
                        string b = Pulito(senza);
                        double p = f.Length;
                        if (voluto.Length > 0 && b.Length >= 3 && (voluto.StartsWith(b, StringComparison.Ordinal) || b.StartsWith(voluto, StringComparison.Ordinal))) p += 1e12;
                        if (p > punti) { migliore = f.FullName; punti = p; }
                    }
                    sotto.AddRange(Directory.GetDirectories(c));
                }
                catch (Exception e) when (e is IOException or UnauthorizedAccessException) { }   // cartella protetta: passo oltre
            }
            if (migliore.Length > 0) return migliore;
            livello = sotto;
        }
        return "";
    }

    static string Pulito(string s) => Regex.Replace(s, "[^A-Za-z0-9]", "").ToLowerInvariant();
}

// Il gioco c'è davvero? Controllo veloce su cartella, programma e scheda del negozio.
public static class ControlloInstallato
{
    // Con saltaRete i percorsi di rete valgono come presenti: un server spento bloccherebbe la finestra.
    public static bool Installato(Gioco g, bool saltaRete = false)
    {
        if (g.Id.Length == 0) return false;
        if (g.Negozio == "Manuale")
        {
            if (g.Avvio.Length == 0) return false;
            return saltaRete && DiRete(g.Avvio) || File.Exists(g.Avvio);
        }
        if (g.Cartella.Length == 0) return false;
        if (saltaRete && DiRete(g.Cartella)) return true;
        return Directory.Exists(g.Cartella) && new[] { g.Eseguibile, g.Prova }.All(f => f.Length == 0 || File.Exists(f));
    }

    static bool DiRete(string percorso)
    {
        if (percorso.StartsWith(@"\\", StringComparison.Ordinal)) return true;
        if (!Regex.IsMatch(percorso, "^[A-Za-z]:")) return false;
        return new DriveInfo(percorso.Substring(0, 1)).DriveType == DriveType.Network;
    }
}

// Unisce le fonti senza doppioni: stesso Id, stessa cartella vista da due negozi, gioco a mano dentro la cartella di un gioco trovato
public static class UnioneLibreria
{
    public static List<Gioco> Unisci(IEnumerable<Gioco> trovati, IEnumerable<Gioco> manuali)
    {
        var tutti = trovati.ToList();
        var lista = new List<Gioco>();
        var visti = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
        var cartelle = new Dictionary<string, string>();   // cartella -> negozio
        string[] ordine = { "Steam", "Epic", "GOG", "Xbox", "Ubisoft", "EA", "" };
        foreach (string negozio in ordine)
            foreach (var g in tutti)
            {
                if (visti.Contains(g.Id) || negozio.Length > 0 && g.Negozio != negozio) continue;
                string c = g.Cartella.Length > 0 ? g.Cartella.TrimEnd('\\', '/').ToLowerInvariant().Replace('/', '\\') + "\\" : "";
                // due giochi dello stesso negozio possono dividere la cartella; tra negozi diversi è lo stesso gioco
                if (c.Length > 0 && cartelle.Any(x => x.Value != g.Negozio && (c.StartsWith(x.Key, StringComparison.Ordinal) || x.Key.StartsWith(c, StringComparison.Ordinal)))) continue;
                visti.Add(g.Id); lista.Add(g);
                if (c.Length > 0) cartelle[c] = g.Negozio;
            }
        foreach (var g in manuali)
        {
            if (visti.Contains(g.Id)) continue;
            string avvio = g.Avvio.ToLowerInvariant().Replace('/', '\\');
            if (cartelle.Keys.Any(c => avvio.StartsWith(c, StringComparison.Ordinal))) continue;
            visti.Add(g.Id); lista.Add(g);
        }
        SegnaGemelli(lista);
        return lista;
    }

    // Lo stesso gioco installato davvero due volte (per esempio da Steam e da Epic)
    static void SegnaGemelli(List<Gioco> lista)
    {
        foreach (var gruppo in lista.GroupBy(g => Regex.Replace(g.Nome.ToLowerInvariant(), @"[^\w]", "")).Where(x => x.Key.Length > 0 && x.Count() > 1))
            foreach (var g in gruppo)
                g.AltriNegozi = gruppo.Where(x => x.Id != g.Id).Select(x => x.Negozio).Distinct().ToList();
    }
}
