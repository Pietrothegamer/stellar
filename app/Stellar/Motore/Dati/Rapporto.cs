using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Text;
using System.Text.RegularExpressions;

namespace Stellar;

// Rapporto errori: si crea solo su richiesta, non parte da solo
public sealed class Rapporto
{
    readonly Percorsi percorsi;

    public Rapporto(Percorsi percorsi) { this.percorsi = percorsi; }

    public static string Nascondi(string testo, IEnumerable<string> nomi, string? cartellaUtente = null)
    {
        string utente = cartellaUtente ?? Environment.GetFolderPath(Environment.SpecialFolder.UserProfile);
        string t = testo;
        if (utente.Length > 0) t = Regex.Replace(t, Regex.Escape(utente), "%USERPROFILE%", RegexOptions.IgnoreCase);
        t = Regex.Replace(t, @"\\\\[^\\\s]+\\", @"\\server\");
        t = Regex.Replace(t, @"\b\d{1,3}\.\d{1,3}\.\d{1,3}\.\d{1,3}\b", "x.x.x.x");
        foreach (string nome in nomi)
            if (nome != null && nome.Length >= 3) t = Regex.Replace(t, Regex.Escape(nome), "***", RegexOptions.IgnoreCase);
        return t;
    }

    public string Crea(string versione, IEnumerable<string> nomi)
    {
        Directory.CreateDirectory(percorsi.Rapporti);
        string registro;
        try
        {
            var righe = File.ReadAllLines(percorsi.Registro, Encoding.UTF8);
            registro = string.Join("\r\n", righe.Skip(Math.Max(0, righe.Length - 300)));
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException) { registro = "registro non disponibile"; }

        string inizio = $"Rapporto di Stellar Launcher {versione}\r\nCreato il {DateTime.Now:dd'/'MM'/'yyyy HH:mm}\r\nWindows {Environment.OSVersion.Version}, .NET {Environment.Version}\r\n\r\n"
            + "Nomi, indirizzi di rete e cartelle personali sono stati nascosti. Rileggilo prima di mandarlo a qualcuno.\r\n\r\n";
        string file = Path.Combine(percorsi.Rapporti, "rapporto_" + DateTime.Now.ToString("yyyyMMdd_HHmmss") + ".txt");
        File.WriteAllText(file, inizio + Nascondi(registro, nomi), new UTF8Encoding(true));
        return file;
    }
}
