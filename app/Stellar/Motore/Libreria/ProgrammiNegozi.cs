using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Text.RegularExpressions;

namespace Stellar;

public sealed class ProgrammaNegozio
{
    internal ProgrammaNegozio(string nome, string nomeCompleto, string sito) { Nome = nome; NomeCompleto = nomeCompleto; Sito = sito; }
    public string Nome { get; }
    public string NomeCompleto { get; }
    public string Sito { get; }   // da dove si scarica
    public bool Installato { get; internal set; }
    public string Programma { get; internal set; } = "";      // programma da aprire
    public string Collegamento { get; internal set; } = "";   // se non ha un file avviabile
}

// I programmi dei negozi su questo PC (finestra "Collega negozi")
public static class ProgrammiNegozi
{
    public static IReadOnlyList<ProgrammaNegozio> Elenco(Ambiente pc)
    {
        var steam = new ProgrammaNegozio("Steam", "Steam", "https://store.steampowered.com/about/");
        string radice = SteamLocale.Cartella(pc);
        if (radice.Length > 0) steam.Programma = Path.Combine(radice, "steam.exe");
        steam.Installato = File.Exists(steam.Programma);

        var xbox = new ProgrammaNegozio("Xbox", "Xbox", "https://www.xbox.com/apps/xbox-app-for-pc");
        if (pc.Registro.Sottochiavi(Radice.Utente, NegozioXbox.Pacchetti).Any(n => n.StartsWith("Microsoft.GamingApp_", StringComparison.OrdinalIgnoreCase)))
        {
            xbox.Installato = true;
            xbox.Collegamento = "msgamingapp:";
        }

        return new[]
        {
            steam,
            DaCollegamento(pc, new ProgrammaNegozio("Epic", "Epic Games", "https://store.epicgames.com/download"), "com.epicgames.launcher"),
            DaCollegamento(pc, new ProgrammaNegozio("GOG", "GOG Galaxy", "https://www.gog.com/galaxy"), "goggalaxy"),
            xbox,
            DaCollegamento(pc, new ProgrammaNegozio("EA", "EA app", "https://www.ea.com/ea-app"), "link2ea", "origin2"),
            DaCollegamento(pc, new ProgrammaNegozio("Ubisoft", "Ubisoft Connect", "https://www.ubisoft.com/ubisoft-connect"), "uplay"),
        };
    }

    // dopo una disinstallazione la voce nel registro può restare: conta solo se il programma esiste ancora
    static ProgrammaNegozio DaCollegamento(Ambiente pc, ProgrammaNegozio p, params string[] schemi)
    {
        foreach (string schema in schemi)
        {
            string comando = pc.Registro.Valore(Radice.Classi, schema + @"\shell\open\command", "") ?? "";
            var m = Regex.Match(comando, "^\\s*\"([^\"]+\\.exe)\"", RegexOptions.IgnoreCase);
            if (!m.Success) m = Regex.Match(comando, @"^\s*(.+?\.exe)", RegexOptions.IgnoreCase);
            if (!m.Success) continue;
            string exe = Environment.ExpandEnvironmentVariables(m.Groups[1].Value);
            if (!File.Exists(exe)) continue;
            p.Installato = true;
            p.Programma = exe;
            break;
        }
        return p;
    }
}
