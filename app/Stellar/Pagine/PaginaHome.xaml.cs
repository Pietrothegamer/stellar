using System;
using System.Collections.Generic;
using System.Globalization;
using System.Linq;
using System.Threading.Tasks;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Media;
using System.Windows.Media.Animation;
using System.Windows.Media.Effects;
using System.Windows.Threading;

namespace Stellar.Pagine;

public partial class PaginaHome : UserControl
{
    public event Action? ApriLibreria;
    public event Action<Gioco>? ApriGioco;

    readonly Misure misure = new();
    readonly DispatcherTimer misura = new() { Interval = TimeSpan.FromMilliseconds(Misuratore.Intervallo) }, avvio = new() { Interval = TimeSpan.FromSeconds(6) };
    readonly Dictionary<Gioco, Task<Aspetto>> aspetti = new();
    // il colore del gioco: questi pennelli cambiano piano piano, e con loro tutto quello che li usa
    readonly SolidColorBrush colore = new(), scritte = new(Colors.White);
    readonly GradientStop avvia1 = new() { Offset = 0 }, avvia2 = new() { Offset = 1 };
    Aspetto? aspetto;
    Gioco? scelto;
    bool leggendo, visibile, attiva = true;

    public PaginaHome()
    {
        InitializeComponent();
        string nome = App.Impostazioni.SteamNome;
        SalutoNome.Text = nome.Length > 0 ? "Ciao, " + nome : "Ciao";
        SalutoPunto.Fill = colore; Scelta.Foreground = colore; AvviaOmbra.Background = colore;
        Avvia.Background = new LinearGradientBrush(new GradientStopCollection { avvia1, avvia2 }, new Point(0, 0), new Point(1, 1));
        Avvia.Foreground = scritte;
        Prendi(null, false);
        misura.Tick += async (_, _) => await Misura();
        avvio.Tick += (_, _) => InAvvio(false);
        foreach (var v in new FrameworkElement[] { VetroNegozio, VetroCopertine, Dettagli }) v.SizeChanged += (_, _) => Vetri();
        Scena.SizeChanged += (_, _) => Dispatcher.BeginInvoke(new Action(Vetri), DispatcherPriority.Loaded);
    }

    // misure e animazioni solo mentre la Home si vede
    public async void Attiva(bool si)
    {
        if (si == visibile) return;
        visibile = si;
        Muovi(attiva);
        if (!si) { misura.Stop(); return; }
        misura.Start();
        await Misura();
    }

    // con un'altra finestra davanti (per esempio il gioco) restano solo i numeri
    public void Muovi(bool si)
    {
        attiva = si;
        bool vivo = si && visibile;
        Scena.Vivi(vivo);
        Cpu.Mosso = Ram.Mosso = Gpu.Mosso = vivo;
        if (!si) InAvvio(false);
    }

    public void Imposta(Archivio a)
    {
        var recenti = a.Giochi.Where(g => g.Ultima != null).OrderByDescending(g => g.Ultima).ToList();
        var evidenza = recenti.Concat(a.Giochi.Where(g => g.Preferito)).Concat(a.Giochi).Where(g => g.Installato).Distinct().Take(6).ToList();
        OreTotali.Text = Testi.Ore(a.SecondiTotali);
        Partite.Text = a.Partite.ToString(CultureInfo.CurrentCulture);
        Ultima.Text = Testi.QuantoFa(recenti.FirstOrDefault()?.Ultima, DateTime.Now);
        UltimaTesto.Text = recenti.Count > 0 ? "ultima partita: " + recenti[0].Nome : "ultima partita";
        Avvia.IsEnabled = evidenza.Count > 0;
        if (a.Errore != null) Messaggio.Text = "Non riesco a leggere la libreria: " + a.Errore;
        else if (evidenza.Count == 0) Messaggio.Text = "Nessun gioco installato: scegline uno dalla libreria.";
        InEvidenza.Visibility = evidenza.Count > 0 ? Visibility.Visible : Visibility.Collapsed;
        VetroCopertine.Visibility = evidenza.Count > 1 ? Visibility.Visible : Visibility.Collapsed;
        Dettagli.Content = evidenza.Count > 0 ? "Scheda del gioco" : "Apri la libreria";
        // tutte pronte subito: cambiando gioco non c'è da aspettare
        aspetti.Clear();
        foreach (var g in evidenza) aspetti[g] = Task.Run(() => Aspetto.Prepara(g));
        Scelta.ItemsSource = evidenza;
        Scelta.SelectedIndex = evidenza.Count > 0 ? 0 : -1;
    }

    async void Scelta_SelectionChanged(object sender, SelectionChangedEventArgs e)
    {
        scelto = Scelta.SelectedItem as Gioco;
        if (scelto is not { } g) return;
        var nuovo = await aspetti[g];
        if (scelto != g) return;   // nel frattempo ne è stato scelto un altro
        InAvvio(false);
        aspetto = nuovo;
        Nome.Text = g.Nome; Negozio.Text = g.Negozio; Messaggio.Text = "";
        Logo.Source = nuovo.Logo;
        System.Windows.Automation.AutomationProperties.SetName(Logo, g.Nome);
        Logo.Visibility = nuovo.Logo != null ? Visibility.Visible : Visibility.Collapsed;
        Nome.Visibility = nuovo.Logo == null ? Visibility.Visible : Visibility.Collapsed;
        Giocato.Text = g.Secondi > 0 ? "Ci hai giocato " + Testi.Ore(g.Secondi) + (g.Ultima != null ? ", l'ultima volta " + Testi.QuantoFa(g.Ultima, DateTime.Now) : "") : "Non ci hai ancora giocato";
        OreGioco.Text = Testi.Ore(g.Secondi); OreGiocoTesto.Text = "su " + g.Nome;
        Scena.Mostra(nuovo.Grande);
        Prendi(nuovo.Colore, nuovo.ScritteScure);
        FrameworkElement[] righe = { Saluto, Titolo, Giocato, Pulsanti };
        for (int i = 0; i < righe.Length; i++) Movimento.Sali(righe[i], i);
        Movimento.Sali(OreGioco, 0);
        _ = Dispatcher.BeginInvoke(new Action(Vetri), DispatcherPriority.Loaded);
    }

    // senza un colore chiaro nella copertina si usa quello del tema
    void Prendi(Color? c, bool scure)
    {
        var tema = ((SolidColorBrush)FindResource("Acc")).Color;
        var su = c == null ? ((SolidColorBrush)FindResource("On")).Color : scure ? Color.FromRgb(0x14, 0x11, 0x1C) : Colors.White;
        var x = c ?? tema;
        Color Con(byte a) => Color.FromArgb(a, x.R, x.G, x.B);
        byte Schiarito(byte v) => (byte)(v + (255 - v) * 0.22);
        Movimento.Colora(colore, SolidColorBrush.ColorProperty, x);
        Movimento.Colora(scritte, SolidColorBrush.ColorProperty, su);
        Movimento.Colora(avvia1, GradientStop.ColorProperty, x);
        Movimento.Colora(avvia2, GradientStop.ColorProperty, Color.FromRgb(Schiarito(x.R), Schiarito(x.G), Schiarito(x.B)));
        Movimento.Colora(AvviaLuce, DropShadowEffect.ColorProperty, x);
        Movimento.Colora(Alone1, GradientStop.ColorProperty, Con(0x66)); Movimento.Colora(Alone2, GradientStop.ColorProperty, Con(0));
        Movimento.Colora(Velo1, GradientStop.ColorProperty, Con(0x55)); Movimento.Colora(Velo2, GradientStop.ColorProperty, Con(0));
    }

    void Vetri()
    {
        foreach (var v in new Control[] { VetroNegozio, VetroCopertine, Dettagli })
            if (v.IsVisible && Scena.Dietro(v, aspetto?.Sfocata) is { } b) v.Background = b; else v.ClearValue(BackgroundProperty);
    }

    // la scena prende tutto lo spazio che resta: la pagina si vede intera senza scorrere
    void Spazio_SizeChanged(object sender, SizeChangedEventArgs e) =>
        Riquadrone.Height = Math.Max(350, e.NewSize.Height - Misurazioni.ActualHeight - Numeri.ActualHeight - 28);

    void Riquadrone_MouseMove(object sender, MouseEventArgs e)
    {
        var p = e.GetPosition(Riquadrone);
        Scena.Guarda((p.X / Riquadrone.ActualWidth - 0.5) * 2, (p.Y / Riquadrone.ActualHeight - 0.5) * 2);
    }
    void Riquadrone_MouseLeave(object sender, MouseEventArgs e) => Scena.Guarda(0, 0);

    async Task Misura()
    {
        if (leggendo) return;
        leggendo = true;
        try { await Task.Run(misure.Aggiorna); }
        finally { leggendo = false; }
        Cpu.Mostra(misure.Cpu, Environment.ProcessorCount + " processori logici");
        Ram.Mostra(misure.Ram, $"{misure.RamUsata:N1} di {misure.RamTotale:N1} GB usati");
        Gpu.Mostra(misure.Gpu, misure.Gpu == null && misure.Cpu != null ? "non leggibile su questo PC" : "uso 3D");
    }

    void InAvvio(bool si)
    {
        avvio.Stop();
        AvviaTesto.Text = si ? "Avvio in corso…" : "AVVIA GIOCO";
        AvviaFreccia.Visibility = si ? Visibility.Collapsed : Visibility.Visible;
        AvviaBarra.Visibility = si ? Visibility.Visible : Visibility.Collapsed;
        AvviaCorsa.BeginAnimation(TranslateTransform.XProperty, si && Movimento.Si ? new DoubleAnimation(-86, 216, TimeSpan.FromSeconds(1.1)) { RepeatBehavior = RepeatBehavior.Forever, EasingFunction = new SineEase { EasingMode = EasingMode.EaseInOut } } : null);
        if (si) avvio.Start();   // finisce quando il gioco passa davanti, o dopo 6 secondi
    }

    void Avvia_Click(object sender, RoutedEventArgs e)
    {
        if (scelto is not { } g || avvio.IsEnabled) return;
        Contatore.PrimaDelGioco();
        string? errore = Collegamenti.Apri(g.Avvio);
        Messaggio.Text = errore ?? "";
        InAvvio(errore == null);
    }
    void Dettagli_Click(object sender, RoutedEventArgs e) { if (scelto is { } g) ApriGioco?.Invoke(g); else ApriLibreria?.Invoke(); }
}
