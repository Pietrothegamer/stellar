using System;
using System.Collections.Generic;
using System.Linq;
using System.Runtime.InteropServices;
using System.Windows;
using System.Windows.Interop;
using System.Windows.Media;
using System.Windows.Threading;

namespace Stellar;

// Finestrella sempre in primo piano: non prende clic né tastiera e si vede solo mentre il gioco è davanti
public sealed class SopraIlGioco : Window
{
    readonly Etichetta etichetta = new();
    readonly List<string> cartelle;
    readonly ContaFotogrammi conta;
    readonly TracciaFps traccia;
    readonly DispatcherTimer giro = new() { Interval = TimeSpan.FromMilliseconds(500) };
    int ultimo;
    bool gioco;

    public SopraIlGioco(ContaFotogrammi conta, TracciaFps traccia, IEnumerable<string> cartelle)
    {
        this.conta = conta; this.traccia = traccia; this.cartelle = cartelle.ToList();
        Title = "Contatore FPS di Stellar"; Content = etichetta;
        WindowStyle = WindowStyle.None; AllowsTransparency = true; Background = Brushes.Transparent; ResizeMode = ResizeMode.NoResize;
        ShowInTaskbar = false; ShowActivated = false; Topmost = true; Focusable = false; IsHitTestVisible = false; SizeToContent = SizeToContent.WidthAndHeight;
        SourceInitialized += (_, _) =>
        {
            IntPtr h = Maniglia;
            SetWindowLong(h, -20, GetWindowLong(h, -20) | 0x20 | 0x80 | 0x08000000);   // i clic passano sotto, niente Alt+Tab, mai attiva
            ((HwndSource)PresentationSource.FromVisual(this)).CompositionTarget.RenderMode = RenderMode.SoftwareOnly;   // la scheda video resta tutta al gioco
        };
        giro.Tick += (_, _) => Aggiorna();
        Closed += (_, _) => giro.Stop();
        new WindowInteropHelper(this).EnsureHandle();
        giro.Start();
    }

    IntPtr Maniglia => new WindowInteropHelper(this).Handle;

    void Aggiorna()
    {
        var (finestra, processo) = Primo.Adesso();
        if (processo != ultimo) { ultimo = processo; gioco = processo != 0 && Primo.Gioco(Primo.Programma(processo), cartelle); }
        // passando a un'altra finestra il conteggio si ferma
        traccia.Processo = gioco ? processo : 0;
        if (!gioco || conta.Leggi(DateTime.UtcNow.ToFileTimeUtc()) is not { } fps) { if (IsVisible) Hide(); return; }
        etichetta.Fps = fps;
        if (!IsVisible) Show();
        var (x, y) = Primo.Angolo(finestra);
        SetWindowPos(Maniglia, new IntPtr(-1), x + 10, y + 10, 0, 0, 0x0001 | 0x0010);
    }

    [DllImport("user32.dll", EntryPoint = "GetWindowLongW")] static extern int GetWindowLong(IntPtr h, int cosa);
    [DllImport("user32.dll", EntryPoint = "SetWindowLongW")] static extern int SetWindowLong(IntPtr h, int cosa, int valore);
    [DllImport("user32.dll")] static extern bool SetWindowPos(IntPtr h, IntPtr dopo, int x, int y, int l, int a, uint opzioni);
}
