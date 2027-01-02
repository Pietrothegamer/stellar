using System;
using System.Collections.Generic;
using System.Globalization;
using System.Linq;
using System.Threading.Tasks;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using System.Windows.Media.Animation;
using System.Windows.Shapes;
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
    readonly Queue<double> storiaCpu = new(), storiaRam = new(), storiaGpu = new();
    List<Gioco> evidenza = new();
    int scelto, frase;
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
        evidenza = recenti.Concat(a.Giochi.Where(g => g.Preferito)).Concat(a.Giochi).Where(g => g.Installato).Distinct().Take(6).ToList();
        Recenti.ItemsSource = recenti.Take(5).ToList();
        NessunRecente.Visibility = recenti.Count == 0 ? Visibility.Visible : Visibility.Collapsed;
        OreTotali.Text = Testi.Ore(a.SecondiTotali);
        Partite.Text = a.Partite.ToString(CultureInfo.CurrentCulture);
        Ultima.Text = Testi.QuantoFa(recenti.FirstOrDefault()?.Ultima, DateTime.Now);
        UltimaTesto.Text = recenti.Count > 0 ? "ultima partita: " + recenti[0].Nome : "ultima partita";
        Avvia.IsEnabled = evidenza.Count > 0;
        if (a.Errore != null) Messaggio.Text = "Non riesco a leggere la libreria: " + a.Errore;
        else if (evidenza.Count == 0) Messaggio.Text = "Nessun gioco installato: aprine uno dalla libreria.";
        Scegli(0);
    }

    void Scegli(int i)
    {
        InEvidenza.Visibility = evidenza.Count > 0 ? Visibility.Visible : Visibility.Collapsed;
        if (evidenza.Count == 0) return;
        scelto = (i + evidenza.Count) % evidenza.Count;
        var g = evidenza[scelto];
        Nome.Text = g.Nome; Negozio.Text = g.Negozio; Messaggio.Text = "";
        Giocato.Text = g.Secondi > 0 ? "Ci hai giocato " + Testi.Ore(g.Secondi) + (g.Ultima != null ? ", l'ultima volta " + Testi.QuantoFa(g.Ultima, DateTime.Now) : "") : "Non ci hai ancora giocato";
        OreGioco.Text = Testi.Ore(g.Secondi); OreGiocoTesto.Text = "ore giocate a " + g.Nome;
        Sfondo.Background = ImmagineConverter.Leggi(g.Sfondo ?? g.Copertina, 1100) ?? (Brush)FindResource("Acd");
        Sfondo.BeginAnimation(OpacityProperty, new DoubleAnimation(0.25, 1, TimeSpan.FromMilliseconds(350)));
        Scorrimento.Visibility = evidenza.Count > 1 ? Visibility.Visible : Visibility.Collapsed;
        Punti.Children.Clear();
        for (int n = 0; n < evidenza.Count; n++)
            Punti.Children.Add(new Border { Width = n == scelto ? 22 : 7, Height = 6, CornerRadius = new CornerRadius(3), Margin = new Thickness(3, 0, 3, 0), Background = n == scelto ? (Brush)FindResource("Acl") : new SolidColorBrush(Color.FromArgb(0x55, 255, 255, 255)) });
    }

    void MostraFrase()
    {
        Frase.Children.Clear();
        bool evidenza = false;
        foreach (string p in Frasi[frase].Split(' '))
        {
            if (p[0] == '*') evidenza = true;
            Frase.Children.Add(new TextBlock { Text = p.Trim('*'), FontFamily = (FontFamily)FindResource("Disp"), FontSize = 54, FontWeight = FontWeights.Bold, LineHeight = 62, LineStackingStrategy = LineStackingStrategy.BlockLineHeight, Margin = new Thickness(0, 0, 15, 0), Foreground = evidenza ? (Brush)FindResource("Acl") : Brushes.White });
            if (p[p.Length - 1] == '*') evidenza = false;
        }
    }

    async Task Misura()
    {
        if (leggendo) return;
        leggendo = true;
        try { await Task.Run(misure.Aggiorna); }
        finally { leggendo = false; }
        Disegna(misure.Cpu, storiaCpu, AnelloCpu, ValoreCpu, GraficoCpu);
        Disegna(misure.Ram, storiaRam, AnelloRam, ValoreRam, GraficoRam);
        Disegna(misure.Gpu, storiaGpu, AnelloGpu, ValoreGpu, GraficoGpu);
        SottoCpu.Text = Environment.ProcessorCount + " processori logici";
        SottoRam.Text = $"{misure.RamUsata:N1} di {misure.RamTotale:N1} GB usati";
        SottoGpu.Text = misure.Gpu == null && misure.Cpu != null ? "non leggibile su questo PC" : "uso 3D";
    }

    static void Disegna(double? valore, Queue<double> storia, Ellipse anello, TextBlock testo, Canvas grafico)
    {
        testo.Text = valore is { } v ? v.ToString("N0", CultureInfo.CurrentCulture) + "%" : "--";
        if (valore is not { } x) return;
        anello.BeginAnimation(Shape.StrokeDashOffsetProperty, new DoubleAnimation(42.41 * (1 - x / 100), TimeSpan.FromMilliseconds(400)));   // 42,41 = circonferenza divisa per lo spessore
        storia.Enqueue(x);
        while (storia.Count > 40) storia.Dequeue();
        double l = grafico.ActualWidth, a = grafico.ActualHeight;
        if (l <= 0 || storia.Count < 2) return;
        var linea = new PointCollection(storia.Select((y, i) => new Point(l - (storia.Count - 1 - i) * l / 39, 2 + (a - 4) * (1 - y / 100))));
        ((Polyline)grafico.Children[1]).Points = linea;
        ((Polygon)grafico.Children[0]).Points = new PointCollection(linea.Concat(new[] { new Point(l, a), new Point(linea[0].X, a) }));
    }

    void Avvia_Click(object sender, RoutedEventArgs e) => Messaggio.Text = Collegamenti.Apri(evidenza[scelto].Avvio) ?? "Avvio richiesto.";
    void Libreria_Click(object sender, RoutedEventArgs e) => ApriLibreria?.Invoke();
    void Scorri_Click(object sender, RoutedEventArgs e) => Scegli(scelto + (sender == Dopo ? 1 : -1));
    void Recente_Click(object sender, RoutedEventArgs e) => ApriGioco?.Invoke((Gioco)((Button)sender).DataContext);
}
