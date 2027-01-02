using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Text.RegularExpressions;

namespace Stellar;

public sealed class NegozioSteam : INegozio
{
    readonly Ambiente pc;
    public NegozioSteam(Ambiente pc) { this.pc = pc; }
    public string Nome => "Steam";

    // "" se Steam non c'è
    internal static string Radice_(Ambiente pc)
    {
        string radice = pc.Registro.Valore(Radice.Utente, @"Software\Valve\Steam", "SteamPath") ?? "";
        if (radice.Length == 0)
            radice = new[] { pc.ProgrammiX86, pc.Programmi }.Where(c => c.Length > 0).Select(c => Path.Combine(c, "Steam")).FirstOrDefault(Directory.Exists) ?? "";
        return radice.Replace('/', '\\');
    }

    List<string> Librerie()
    {
        string radice = Radice_(pc);
        if (radice.Length == 0) return new List<string>();
        var librerie = new List<string> { radice };
        string vdf = Path.Combine(radice, "steamapps", "libraryfolders.vdf");
        if (File.Exists(vdf))
            foreach (Match m in Regex.Matches(File.ReadAllText(vdf), "\"path\"\\s+\"([^\"]+)\"")) librerie.Add(m.Groups[1].Value.Replace(@"\\", @"\"));
        var viste = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
        return librerie.Where(l => viste.Add(l.TrimEnd('\\'))).ToList();
    }

    public string Impronta() => Negozi.Impronta(Librerie().SelectMany(l => new[] { l }.Concat(Negozi.File_(Path.Combine(l, "steamapps"), "appmanifest_*.acf"))));

    public List<Gioco> Leggi()
    {
        var giochi = new List<Gioco>();
        foreach (string libreria in Librerie())
        {
            string steamapps = Path.Combine(libreria, "steamapps");
            if (!Directory.Exists(steamapps)) continue;
            foreach (string scheda in Directory.GetFiles(steamapps, "appmanifest_*.acf"))
            {
                string t;
                try { t = File.ReadAllText(scheda); }
                catch (Exception e) when (e is IOException or UnauthorizedAccessException) { continue; }
                string id = Campo(t, "appid", @"\d+"), nome = Campo(t, "name", "[^\"]+"), cartella = Campo(t, "installdir", "[^\"]+");
                if (id.Length == 0 || nome.Length == 0 || cartella.Length == 0) continue;
                if (Regex.IsMatch(nome, "Steamworks|Proton|Steam Linux Runtime|Redistributable|Steam Controller|SteamVR", RegexOptions.IgnoreCase)) continue;
                // StateFlags: 4 = installato del tutto. Un gioco in aggiornamento lo perde per un po' ma ha già una versione (buildid) sul disco.
                string stato = Campo(t, "StateFlags", @"\d+"), versione = Campo(t, "buildid", @"\d+");
                bool completo = long.TryParse(stato, out long f) && (f & 4) != 0;
                if (stato.Length > 0 && !completo && (versione.Length == 0 || versione == "0" || stato == "1")) continue;
                string percorso = Path.Combine(steamapps, "common", cartella);
                if (!Directory.Exists(percorso)) continue;
                string exe = CercaEseguibile.Trova(percorso, nome);
                // senza .exe accetto solo quello che Steam dichiara installato e che ha dei file (qualche gioco parte da .bat o Java)
                if (exe.Length == 0 && !(completo && Directory.EnumerateFileSystemEntries(percorso).Any())) continue;
                giochi.Add(Negozi.Nuovo("steam:" + id, nome, Nome, "steam://rungameid/" + id, percorso, exe, id == "2807960" ? "bf6" : "", scheda));
            }
        }
        return giochi;
    }

    static string Campo(string testo, string nome, string valore) => Regex.Match(testo, $"\"{nome}\"\\s+\"({valore})\"", RegexOptions.IgnoreCase).Groups[1].Value;
}
