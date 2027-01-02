using System;
using System.Diagnostics;
using System.Runtime.InteropServices;
using System.Security.Principal;
using System.Threading;
using Stellar;

static partial class Prove
{
    static void ProveFps()
    {
        Console.WriteLine("\nContatore FPS");
        const long s = 10_000_000;
        var c = new ContaFotogrammi();
        Prova("senza immagini non c'è un numero", c.Leggi(s) == null);
        for (int i = 0; i <= 300; i++) c.Segna(1, i * s / 144);
        Prova("144 immagini al secondo", Math.Abs(c.Leggi(300 * s / 144)!.Value - 144) < 0.5);
        for (int i = 0; i <= 60; i++) c.Segna(2, 300 * s / 144 - s + i * s / 60);
        Prova("due superfici: conta la più veloce", Math.Abs(c.Leggi(300 * s / 144)!.Value - 144) < 0.5);
        Prova("gioco fermo: il numero sparisce", c.Leggi(300 * s / 144 + 3 * s) == null);
        for (int i = 0; i <= 60; i++) { c.Segna(ContaFotogrammi.DalSistema, i * s / 60); }
        Prova("Vulkan e OpenGL: conta Windows", Math.Abs(c.Leggi(s)!.Value - 60) < 0.5);
        for (int i = 0; i <= 30; i++) c.Segna(3, i * s / 30);
        Prova("se il gioco si conta da solo vince lui", Math.Abs(c.Leggi(s)!.Value - 30) < 0.5);

        Prova("riconosce i giochi", Primo.Gioco(@"D:\Steam\steamapps\common\Among Us\Among Us.exe", new string[0]) && Primo.Gioco(@"E:\Giochi\Mio\g.exe", new[] { @"E:\giochi\mio\" }));
        Prova("non conta gli altri programmi", !Primo.Gioco(@"C:\Windows\explorer.exe", new[] { @"C:\", "" }) && !Primo.Gioco(@"C:\Program Files\Epic Games\Launcher\x.exe", new string[0]) && !Primo.Gioco(@"E:\Giochi\Mio2\g.exe", new[] { @"E:\Giochi\Mio" }) && !Primo.Gioco("", new string[0]));

        if (!new WindowsPrincipal(WindowsIdentity.GetCurrent()).IsInRole(WindowsBuiltInRole.Administrator)) { Console.WriteLine("  --   misura vera: saltata, servono i diritti di amministratore (si fa su GitHub)"); return; }
        var vera = MisuraVera(40);
        Console.WriteLine($"       disegnate {vera.Vere:N1} al secondo, contate {vera.Contate:N1}");
        Prova("misura vera: conta le immagini di un programma Direct3D", vera.Contate is { } n && Math.Abs(n - vera.Vere) < vera.Vere * 0.1);
    }

    // mostra immagini a un ritmo noto con il Direct3D di Windows e le fa contare
    static (double Vere, double? Contate) MisuraVera(int ritmo)
    {
        var conta = new ContaFotogrammi();
        using var traccia = new TracciaFps(conta) { Processo = Process.GetCurrentProcess().Id };
        IntPtr finestra = CreateWindowEx(0, "STATIC", "prova", 0x10CF0000, 50, 50, 320, 200, IntPtr.Zero, IntPtr.Zero, IntPtr.Zero, IntPtr.Zero);
        var d = new Catena { L = 320, A = 200, Num = 60, Den = 1, Formato = 28, Campioni = 1, Uso = 0x20, Quante = 2, Finestra = finestra, InFinestra = 1 };
        Marshal.ThrowExceptionForHR(D3D11CreateDeviceAndSwapChain(IntPtr.Zero, 5, IntPtr.Zero, 0, IntPtr.Zero, 0, 7, ref d, out var catena, out _, out _, out _));
        var mostra = (Mostra)Marshal.GetDelegateForFunctionPointer(Marshal.ReadIntPtr(Marshal.ReadIntPtr(catena), 8 * IntPtr.Size), typeof(Mostra));
        var t = Stopwatch.StartNew();
        int n = 0;
        while (t.Elapsed.TotalSeconds < 5)
        {
            mostra(catena, 0, 1);   // solo un controllo: non va contato
            Marshal.ThrowExceptionForHR(mostra(catena, 0, 0)); n++;
            while (t.Elapsed.TotalSeconds < (double)n / ritmo) Thread.Sleep(1);
        }
        double vere = n / t.Elapsed.TotalSeconds;
        Thread.Sleep(1300);   // i segnali arrivano con al massimo un secondo di ritardo
        var contate = conta.Leggi(DateTime.UtcNow.ToFileTimeUtc());
        DestroyWindow(finestra);
        return (vere, contate);
    }

    delegate int Mostra(IntPtr catena, uint sincronia, uint opzioni);
    [StructLayout(LayoutKind.Sequential)]
    struct Catena { public uint L, A, Num, Den, Formato, Righe, Scala, Campioni, Qualita, Uso, Quante; public IntPtr Finestra; public int InFinestra; public uint Effetto, Opzioni; }
    [DllImport("d3d11.dll")] static extern int D3D11CreateDeviceAndSwapChain(IntPtr scheda, int tipo, IntPtr modulo, uint opzioni, IntPtr livelli, uint quanti, uint versione, ref Catena d, out IntPtr catena, out IntPtr dispositivo, out int livello, out IntPtr contesto);
    [DllImport("user32.dll", CharSet = CharSet.Unicode, EntryPoint = "CreateWindowExW")] static extern IntPtr CreateWindowEx(int ex, string classe, string titolo, int stile, int x, int y, int l, int a, IntPtr padre, IntPtr menu, IntPtr modulo, IntPtr dato);
    [DllImport("user32.dll")] static extern bool DestroyWindow(IntPtr h);
}
