using System;
using System.Diagnostics;
using System.IO;
using System.Runtime.InteropServices;
using System.Security.Principal;
using System.Threading;
using System.Windows.Automation;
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
        Console.WriteLine($"::notice::FPS: disegnate {vera.Vere:N1} al secondo, contate {vera.Contate:N1}");
        Prova("misura vera: conta le immagini di un programma Direct3D", vera.Contate is { } n && Math.Abs(n - vera.Vere) < vera.Vere * 0.1);
    }

    // mostra immagini a un ritmo noto con il Direct3D di Windows e le fa contare
    static (double Vere, double? Contate) MisuraVera(int ritmo)
    {
        var conta = new ContaFotogrammi();
        using var traccia = new TracciaFps(conta) { Processo = Process.GetCurrentProcess().Id };
        double vere = Disegna(ritmo, 5);
        Thread.Sleep(1300);   // i segnali arrivano con al massimo un secondo di ritardo
        return (vere, conta.Leggi(DateTime.UtcNow.ToFileTimeUtc()));
    }

    static double Disegna(int ritmo, int secondi, bool davanti = false)
    {
        IntPtr finestra = CreateWindowEx(0, "STATIC", "prova", 0x10CF0000, 50, 50, 320, 200, IntPtr.Zero, IntPtr.Zero, IntPtr.Zero, IntPtr.Zero);
        // solo su GitHub: il terminale si riduce a icona e il finto gioco passa davanti
        if (davanti) { ShowWindow(Primo.Adesso().Finestra, 6); keybd_event(0x12, 0, 0, IntPtr.Zero); keybd_event(0x12, 0, 2, IntPtr.Zero); SetForegroundWindow(finestra); }
        var d = new Catena { L = 320, A = 200, Num = 60, Den = 1, Formato = 28, Campioni = 1, Uso = 0x20, Quante = 2, Finestra = finestra, InFinestra = 1 };
        Marshal.ThrowExceptionForHR(D3D11CreateDeviceAndSwapChain(IntPtr.Zero, 5, IntPtr.Zero, 0, IntPtr.Zero, 0, 7, ref d, out var catena, out _, out _, out _));
        var mostra = (Mostra)Marshal.GetDelegateForFunctionPointer(Marshal.ReadIntPtr(Marshal.ReadIntPtr(catena), 8 * IntPtr.Size), typeof(Mostra));
        var t = Stopwatch.StartNew();
        int n = 0;
        while (t.Elapsed.TotalSeconds < secondi)
        {
            while (PeekMessage(out var m, IntPtr.Zero, 0, 0, 1)) DispatchMessage(ref m);   // una finestra che non risponde non può stare davanti
            if (davanti && n == 40) SetForegroundWindow(finestra);
            mostra(catena, 0, 1);   // solo un controllo: non va contato
            Marshal.ThrowExceptionForHR(mostra(catena, 0, 0)); n++;
            while (t.Elapsed.TotalSeconds < (double)n / ritmo) Thread.Sleep(1);
        }
        double vere = n / t.Elapsed.TotalSeconds;
        DestroyWindow(finestra);
        return vere;
    }

    static void FintoGioco() => Disegna(40, 14, true);

    // tutto insieme: un finto gioco in primo piano, Stellar.exe --fps, e si legge il numero sull'etichetta. Serve l'amministratore.
    static void ProvaContatore(string stellar)
    {
        string radice = Path.Combine(Path.GetTempPath(), "stellar " + Guid.NewGuid().ToString("N")), cartella = Path.Combine(radice, "steamapps", "common", "Prova");
        Directory.CreateDirectory(cartella);
        string gioco = Path.Combine(cartella, "gioco.exe");
        File.Copy(typeof(Prove).Assembly.Location, gioco);
        using var ferma = new EventWaitHandle(false, EventResetMode.ManualReset, @"Local\StellarFpsFerma");
        using var contatore = Process.Start(new ProcessStartInfo(stellar, "--fps " + Process.GetCurrentProcess().Id) { UseShellExecute = false })!;
        Thread.Sleep(3000);
        Prova("senza gioco l'etichetta non si vede", !contatore.HasExited && Etichetta(contatore.Id) == null);
        using var finto = Process.Start(new ProcessStartInfo(gioco, "--finto-gioco") { UseShellExecute = false })!;
        string? letto = null;
        for (int i = 0; i < 20 && !(int.TryParse(letto, out int n) && n is >= 34 and <= 44); i++) { Thread.Sleep(500); letto = Etichetta(contatore.Id); }
        Console.WriteLine($"::notice::Etichetta: {letto ?? "non visibile"}, primo piano: {Primo.Programma(Primo.Adesso().Processo)}");
        Prova("sopra il gioco si legge il numero giusto", int.TryParse(letto, out int fps) && fps is >= 34 and <= 44);
        finto.WaitForExit();
        Thread.Sleep(3500);
        Prova("chiuso il gioco l'etichetta sparisce", Etichetta(contatore.Id) == null);
        ferma.Set();
        Prova("si spegne quando Stellar lo chiede", contatore.WaitForExit(6000) && contatore.ExitCode == 0);
        if (!contatore.HasExited) contatore.Kill();
        Directory.Delete(radice, true);
    }

    static string? Etichetta(int processo)
    {
        var w = AutomationElement.RootElement.FindFirst(TreeScope.Children, new AndCondition(new PropertyCondition(AutomationElement.ProcessIdProperty, processo), new PropertyCondition(AutomationElement.NameProperty, "Contatore FPS di Stellar")));
        return w?.FindFirst(TreeScope.Descendants, new PropertyCondition(AutomationElement.AutomationIdProperty, "Numero"))?.Current.Name;
    }

    delegate int Mostra(IntPtr catena, uint sincronia, uint opzioni);
    [StructLayout(LayoutKind.Sequential)]
    struct Catena { public uint L, A, Num, Den, Formato, Righe, Scala, Campioni, Qualita, Uso, Quante; public IntPtr Finestra; public int InFinestra; public uint Effetto, Opzioni; }
    [DllImport("d3d11.dll")] static extern int D3D11CreateDeviceAndSwapChain(IntPtr scheda, int tipo, IntPtr modulo, uint opzioni, IntPtr livelli, uint quanti, uint versione, ref Catena d, out IntPtr catena, out IntPtr dispositivo, out int livello, out IntPtr contesto);
    [DllImport("user32.dll", CharSet = CharSet.Unicode, EntryPoint = "CreateWindowExW")] static extern IntPtr CreateWindowEx(int ex, string classe, string titolo, int stile, int x, int y, int l, int a, IntPtr padre, IntPtr menu, IntPtr modulo, IntPtr dato);
    [StructLayout(LayoutKind.Sequential)] struct Messaggio { public IntPtr Finestra; public uint Tipo; public IntPtr W, L; public uint Ora; public int X, Y; }
    [DllImport("user32.dll", EntryPoint = "PeekMessageW")] static extern bool PeekMessage(out Messaggio m, IntPtr h, uint da, uint a, uint togli);
    [DllImport("user32.dll", EntryPoint = "DispatchMessageW")] static extern IntPtr DispatchMessage(ref Messaggio m);
    [DllImport("user32.dll")] static extern bool ShowWindow(IntPtr h, int come);
    [DllImport("user32.dll")] static extern void keybd_event(byte tasto, byte codice, uint opzioni, IntPtr extra);
    [DllImport("user32.dll")] static extern bool SetForegroundWindow(IntPtr h);
    [DllImport("user32.dll")] static extern bool DestroyWindow(IntPtr h);
}
