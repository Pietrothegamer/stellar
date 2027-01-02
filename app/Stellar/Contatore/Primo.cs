using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Runtime.InteropServices;
using System.Text;

namespace Stellar;

// La finestra in primo piano, e se il suo programma è un gioco
public static class Primo
{
    static readonly string[] Cartelle = { @"\steamapps\common\", @"\XboxGames\", @"\Epic Games\", @"\GOG Galaxy\Games\", @"\GOG Games\", @"\EA Games\", @"\Ubisoft Game Launcher\games\" };

    public static bool Gioco(string programma, IEnumerable<string> cartelleGiochi)
    {
        if (programma.Length == 0 || programma.IndexOf(@"\Epic Games\Launcher\", StringComparison.OrdinalIgnoreCase) >= 0) return false;
        return Cartelle.Any(c => programma.IndexOf(c, StringComparison.OrdinalIgnoreCase) >= 0)
            || cartelleGiochi.Select(c => c.TrimEnd('\\')).Any(c => c.Length > 3 && programma.StartsWith(c + "\\", StringComparison.OrdinalIgnoreCase));
    }

    public static IEnumerable<string> CartelleDi(IEnumerable<Gioco> giochi) =>
        giochi.Where(g => g.Installato).SelectMany(g => new[] { g.Cartella, g.Avvio.EndsWith(".exe", StringComparison.OrdinalIgnoreCase) && Path.IsPathRooted(g.Avvio) ? Path.GetDirectoryName(g.Avvio) ?? "" : "" }).Where(c => c.Length > 0).Distinct();

    public static (IntPtr Finestra, int Processo) Adesso()
    {
        IntPtr f = GetForegroundWindow();
        if (f == IntPtr.Zero) return (f, 0);
        GetWindowThreadProcessId(f, out int p);
        return (f, p);
    }

    // solo il percorso: il permesso chiesto non lascia leggere né cambiare niente del gioco
    public static string Programma(int processo)
    {
        IntPtr p = OpenProcess(0x1000, false, processo);
        if (p == IntPtr.Zero) return "";
        try
        {
            var testo = new StringBuilder(1024); int n = testo.Capacity;
            return QueryFullProcessImageName(p, 0, testo, ref n) ? testo.ToString() : "";
        }
        finally { CloseHandle(p); }
    }

    // l'angolo in alto a sinistra dell'immagine del gioco, senza barra del titolo
    public static (int X, int Y) Angolo(IntPtr finestra) { var p = new Punto(); ClientToScreen(finestra, ref p); return (p.X, p.Y); }

    [StructLayout(LayoutKind.Sequential)] struct Punto { public int X, Y; }
    [DllImport("user32.dll")] static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] static extern int GetWindowThreadProcessId(IntPtr finestra, out int processo);
    [DllImport("user32.dll")] static extern bool ClientToScreen(IntPtr finestra, ref Punto p);
    [DllImport("kernel32.dll")] static extern IntPtr OpenProcess(int permesso, bool eredita, int processo);
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode)] static extern bool QueryFullProcessImageName(IntPtr p, int modo, StringBuilder testo, ref int n);
    [DllImport("kernel32.dll")] static extern bool CloseHandle(IntPtr p);
}
