using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Text.RegularExpressions;

namespace Stellar;

public sealed class UtenteSteam
{
    internal UtenteSteam(string id, string nome) { Id = id; Nome = nome; }
    public string Id { get; }
    public string Nome { get; }
}

// Quello che Steam sa di un gioco su questo PC
public sealed class DatiSteam
{
    public DatiSteam(int minuti, DateTime? ultima) { Minuti = minuti; Ultima = ultima; }
    public int Minuti { get; }
    public DateTime? Ultima { get; }
}

// Legge i file di Steam sul PC: nessuna password e nessuna richiesta in rete
public static class SteamLocale
{
    // "" se Steam non c'è
    public static string Cartella(Ambiente pc)
    {
        string radice = pc.Registro.Valore(Radice.Utente, @"Software\Valve\Steam", "SteamPath") ?? "";
        if (radice.Length == 0)
            radice = new[] { pc.ProgrammiX86, pc.Programmi }.Where(c => c.Length > 0).Select(c => Path.Combine(c, "Steam")).FirstOrDefault(Directory.Exists) ?? "";
        return radice.Replace('/', '\\');
    }

    // l'account usato più di recente, da loginusers.vdf
    public static UtenteSteam? Utente(Ambiente pc)
    {
        string radice = Cartella(pc);
        string file = Path.Combine(radice, "config", "loginusers.vdf");
        if (radice.Length == 0 || !File.Exists(file)) return null;
        UtenteSteam? scelto = null;
        foreach (Match m in Regex.Matches(File.ReadAllText(file), "\"(\\d{17})\"\\s*\\{([^}]*)\\}"))
        {
            string corpo = m.Groups[2].Value;
            var u = new UtenteSteam(m.Groups[1].Value, Regex.Match(corpo, "\"PersonaName\"\\s*\"([^\"]*)\"").Groups[1].Value);
            if (scelto == null || Regex.IsMatch(corpo, "\"MostRecent\"\\s*\"1\"", RegexOptions.IgnoreCase)) scelto = u;
        }
        return scelto;
    }

    // Numero del gioco -> minuti e ultima partita. Comprende i giochi dell'account mai avviati su questo PC.
    public static Dictionary<string, DatiSteam> Giochi(Ambiente pc)
    {
        var giochi = new Dictionary<string, DatiSteam>();
        try
        {
            string radice = Cartella(pc);
            if (radice.Length == 0 || Utente(pc) is not { } utente) return giochi;
            string conto = (ulong.Parse(utente.Id) - 76561197960265728UL).ToString();
            // acquistati ma mai avviati: Steam non li scrive nelle ore, però ne tiene la cartella o le immagini
            foreach (string id in Conosciuti(radice, conto)) giochi[id] = new DatiSteam(0, null);

            string file = Path.Combine(radice, "userdata", conto, "config", "localconfig.vdf");
            if (!File.Exists(file)) return giochi;
            object? voce = Vdf.Leggi(File.ReadAllText(file));
            foreach (string passo in new[] { "UserLocalConfigStore", "Software", "Valve", "Steam", "apps" })
                voce = voce is Dictionary<string, object> d && d.TryGetValue(passo, out var v) ? v : null;
            if (voce is not Dictionary<string, object> apps) return giochi;
            foreach (var a in apps)
            {
                if (a.Value is not Dictionary<string, object> dati) continue;
                int.TryParse(Campo(dati, "Playtime"), out int minuti);
                long.TryParse(Campo(dati, "LastPlayed"), out long secondi);
                giochi[a.Key] = new DatiSteam(minuti, secondi > 0 && secondi < 253402300800L ? DateTimeOffset.FromUnixTimeSeconds(secondi).LocalDateTime : (DateTime?)null);
            }
        }
        // Steam sta scrivendo o un file è rovinato: si tiene quello letto fin qui
        catch (Exception e) when (e is IOException or UnauthorizedAccessException or FormatException or OverflowException) { }
        return giochi;
    }

    static string Campo(Dictionary<string, object> d, string nome) => d.TryGetValue(nome, out var v) ? v as string ?? "" : "";

    static IEnumerable<string> Conosciuti(string radice, string conto)
    {
        var ids = new HashSet<string>();
        string utente = Path.Combine(radice, "userdata", conto);
        if (Directory.Exists(utente))
            foreach (string d in Directory.GetDirectories(utente).Select(Path.GetFileName))
                if (Regex.IsMatch(d, @"^\d{2,}$")) ids.Add(d);
        // le immagini della libreria sono comuni a tutti gli account del PC: le uso solo se ce n'è uno
        string accessi = Path.Combine(radice, "config", "loginusers.vdf");
        string immagini = Path.Combine(radice, "appcache", "librarycache");
        if (File.Exists(accessi) && Regex.Matches(File.ReadAllText(accessi), "\"\\d{17}\"\\s*\\{").Count == 1 && Directory.Exists(immagini))
        {
            foreach (string d in Directory.GetDirectories(immagini).Select(Path.GetFileName))
                if (Regex.IsMatch(d, @"^\d{2,}$")) ids.Add(d);
            foreach (string f in Directory.GetFiles(immagini).Select(Path.GetFileName))
            {
                var m = Regex.Match(f, @"^(\d{2,})_library");
                if (m.Success) ids.Add(m.Groups[1].Value);
            }
        }
        return ids;
    }
}
