using System;
using System.ComponentModel;
using System.Diagnostics;
using System.IO;
using System.Linq;

namespace Stellar;

// Apre giochi, negozi e cartelle. Accetta solo i collegamenti dei negozi e i programmi che esistono davvero.
public static class Collegamenti
{
    static readonly string[] Ammessi = { "steam", "com.epicgames.launcher", "goggalaxy", "xbox", "ms-xbl", "origin", "origin2", "link2ea", "uplay", "ubisoft", "https" };

    public static bool Consentito(string indirizzo)
    {
        if (string.IsNullOrWhiteSpace(indirizzo)) return false;
        if (indirizzo.EndsWith(".exe", StringComparison.OrdinalIgnoreCase)) return Path.IsPathRooted(indirizzo) && !indirizzo.StartsWith(@"\\", StringComparison.Ordinal) && File.Exists(indirizzo);
        if (indirizzo.StartsWith(@"shell:AppsFolder\", StringComparison.OrdinalIgnoreCase)) return true;   // giochi Xbox
        return Uri.TryCreate(indirizzo, UriKind.Absolute, out var u) && Ammessi.Contains(u.Scheme.ToLowerInvariant());
    }

    // Risponde con il motivo se non ci riesce, altrimenti null
    public static string? Apri(string indirizzo)
    {
        if (!Consentito(indirizzo)) return "Questo collegamento non si può aprire.";
        try
        {
            var p = new ProcessStartInfo(indirizzo) { UseShellExecute = true };
            if (indirizzo.EndsWith(".exe", StringComparison.OrdinalIgnoreCase)) p.WorkingDirectory = Path.GetDirectoryName(indirizzo);
            Process.Start(p)?.Dispose();
            return null;
        }
        catch (Exception e) when (e is Win32Exception or FileNotFoundException or InvalidOperationException) { return "Non si apre: " + e.Message; }
    }

    public static string? ApriCartella(string cartella)
    {
        if (!Directory.Exists(cartella)) return "La cartella non c'è più.";
        Process.Start(new ProcessStartInfo(cartella) { UseShellExecute = true })?.Dispose();
        return null;
    }
}
