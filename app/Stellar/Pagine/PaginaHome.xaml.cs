using System;
using System.Collections.Generic;
using System.Globalization;
using System.Linq;
using System.Threading.Tasks;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using System.Windows.Media.Animation;
using System.Windows.Threading;

namespace Stellar.Pagine;

public partial class PaginaHome : UserControl
{
    // tra asterischi le parole in evidenza
    static readonly string[] Frasi = { "YOUR *GAMING.* YOUR *RULES.*", "READY TO *PLAY?*", "*UNLEASH* YOUR PERFORMANCE.", "ENTER THE *GAME.*", "YOUR NEXT *GAMING* SESSION STARTS HERE." };

    public event Action? ApriLibreria;
    public event Action<Gioco>? ApriGioco;

    readonly Misure misure = new();
    readonly DispatcherTimer misura = new() { Interval = TimeSpan.FromSeconds(2) }, cambiaFrase = new() { Interval = TimeSpan.FromSeconds(7.5) };
    Gioco? scelto;
    int frase;
    bool leggendo;

    public PaginaHome()
    {
        InitializeComponent();
        MostraFrase();
        misura.Tick += async (_, _) => await Misura();
        cambiaFrase.Tick += (_, _) =>
        {
            frase = (frase + 1) % Frasi.Length;
            var via = new DoubleAnimation(0, TimeSpan.FromMilliseconds(350));
            via.Completed += (_, _) => { MostraFrase(); Frase.BeginAnimation(OpacityProperty, new DoubleAnimation(1, TimeSpan.FromMilliseconds(450))); };
            Frase.BeginAnimation(OpacityProperty, via);
        };
    }

    // misure e animazioni solo mentre la Home si vede
    public async void Attiva(bool si)
    {
        if (si == misura.IsEnabled) return;
        if (!si) { misura.Stop(); cambiaFrase.Stop(); return; }
        misura.Start(); cambiaFrase.Start();
        await Misura();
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
        Dettagli.Content = evidenza.Count > 0 ? "Scheda del gioco" : "Apri la libreria";
        Scelta.ItemsSource = evidenza;
        Scelta.SelectedIndex = evidenza.Count > 0 ? 0 : -1;
    }

    void Scelta_SelectionChanged(object sender, SelectionChangedEventArgs e)
    {
        scelto = Scelta.SelectedItem as Gioco;
        if (scelto is not { } g) return;
        Nome.Text = g.Nome; Negozio.Text = g.Negozio; Messaggio.Text = "";
        Giocato.Text = g.Secondi > 0 ? "Ci hai giocato " + Testi.Ore(g.Secondi) + (g.Ultima != null ? ", l'ultima volta " + Testi.QuantoFa(g.Ultima, DateTime.Now) : "") : "Non ci hai ancora giocato";
        OreGioco.Text = Testi.Ore(g.Secondi); OreGiocoTesto.Text = "su " + g.Nome;
        Sfondo.Background = ImmagineConverter.Leggi(g.Sfondo ?? g.Copertina, 1400) ?? (Brush)FindResource("Acd");
        Sfondo.BeginAnimation(OpacityProperty, new DoubleAnimation(0.25, 1, TimeSpan.FromMilliseconds(350)));
    }

    // la scena prende tutto lo spazio che resta: la pagina si vede intera senza scorrere
    void Spazio_SizeChanged(object sender, SizeChangedEventArgs e) =>
        Scena.Height = Math.Max(350, e.NewSize.Height - Misurazioni.ActualHeight - Numeri.ActualHeight - 28);

    void MostraFrase()
    {
        Frase.Children.Clear();
        bool evidenza = false;
        foreach (string p in Frasi[frase].Split(' '))
        {
            if (p[0] == '*') evidenza = true;
            Frase.Children.Add(new TextBlock { Text = p.Trim('*'), FontFamily = (FontFamily)FindResource("Disp"), FontSize = 28, FontWeight = FontWeights.Bold, LineHeight = 34, LineStackingStrategy = LineStackingStrategy.BlockLineHeight, Margin = new Thickness(0, 0, 8, 0), Foreground = evidenza ? (Brush)FindResource("Acl") : Brushes.White });
            if (p[p.Length - 1] == '*') evidenza = false;
        }
    }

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

    void Avvia_Click(object sender, RoutedEventArgs e) { if (scelto is not { } g) return; Contatore.PrimaDelGioco(); Messaggio.Text = Collegamenti.Apri(g.Avvio) ?? "Avvio richiesto."; }
    void Dettagli_Click(object sender, RoutedEventArgs e) { if (scelto is { } g) ApriGioco?.Invoke(g); else ApriLibreria?.Invoke(); }
}
