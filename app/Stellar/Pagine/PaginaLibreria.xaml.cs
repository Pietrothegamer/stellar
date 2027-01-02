using System;
using System.Collections.Generic;
using System.Collections.ObjectModel;
using System.Globalization;
using System.IO;
using System.Linq;
using System.Threading.Tasks;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Data;
using System.Windows.Input;
using System.Windows.Media;
using System.Windows.Media.Animation;
using System.Windows.Media.Imaging;
using Microsoft.Win32;

namespace Stellar.Pagine;

public partial class PaginaLibreria : UserControl
{
    public static readonly DependencyProperty LarghezzaProperty = DependencyProperty.Register(nameof(Larghezza), typeof(double), typeof(PaginaLibreria), new PropertyMetadata(160.0));
    public static readonly DependencyProperty AltezzaProperty = DependencyProperty.Register(nameof(Altezza), typeof(double), typeof(PaginaLibreria), new PropertyMetadata(240.0));
    public static readonly DependencyProperty LarghezzaRigaProperty = DependencyProperty.Register(nameof(LarghezzaRiga), typeof(double), typeof(PaginaLibreria), new PropertyMetadata(680.0));
    public double Larghezza { get => (double)GetValue(LarghezzaProperty); set => SetValue(LarghezzaProperty, value); }
    public double Altezza { get => (double)GetValue(AltezzaProperty); set => SetValue(AltezzaProperty, value); }
    public double LarghezzaRiga { get => (double)GetValue(LarghezzaRigaProperty); set => SetValue(LarghezzaRigaProperty, value); }

    List<Gioco>? giochi;
    string filtro = "all", ordine = "name";
    bool elenco;
    Gioco? aperto;
    // le schede si creano un po' alla volta, mentre si scorre: con centinaia di giochi la pagina si apre subito e usa meno RAM
    readonly ObservableCollection<object> mostrati = new();
    readonly Queue<object> inAttesa = new();

    public PaginaLibreria()
    {
        InitializeComponent();
        Griglia.ItemsSource = mostrati;
        Loaded += Carica;
    }

    async void Carica(object sender, RoutedEventArgs e)
    {
        Loaded -= Carica;
        try
        {
            string dati = Libreria.CartellaDati;
            string? steam = (Registry.GetValue(@"HKEY_CURRENT_USER\Software\Valve\Steam", "SteamPath", null) as string)?.Replace('/', '\\');
            giochi = await Task.Run(() =>
            {
                var l = Libreria.Leggi(Path.Combine(dati, "library.json"));
                Libreria.AggiungiOre(l, dati);
                Copertine.Assegna(l, Copertine.IndiceSteam(steam), Path.Combine(dati, "cache", "img"));
                return l;
            });
            Mostra();
        }
        catch (Exception x) when (x is IOException or UnauthorizedAccessException or ArgumentException or InvalidOperationException or FormatException or OverflowException)
        {
            Avviso("Non riesco a leggere la libreria", x.Message);
        }
    }

    void Mostra()
    {
        if (giochi == null) return;
        // i negozi senza giochi installati non compaiono
        foreach (Button b in Filtri.Children)
        {
            string t = (string)b.Tag;
            bool negozio = t is not ("all" or "todo" or "fav" or "recent");
            b.Visibility = !negozio || giochi.Any(g => g.Installato && g.Negozio == t) ? Visibility.Visible : Visibility.Collapsed;
            Scegli(b, t == filtro);
        }
        foreach (var b in Ordini.Children.Cast<Button>().Where(b => b.Tag != null)) Scegli(b, (string)b.Tag == ordine);
        Scegli(VistaGriglia, !elenco); Scegli(VistaElenco, elenco);
        Grandezza.Visibility = elenco ? Visibility.Collapsed : Visibility.Visible;

        string cerca = Cerca.Text.Trim();
        var tutti = giochi.Where(g => g.Installato == (filtro != "todo")).ToList();
        var scelti = Ordina(tutti.Where(g => filtro switch { "all" or "todo" => true, "fav" => g.Preferito, "recent" => g.Ultima != null, _ => g.Negozio == filtro })
            .Where(g => CultureInfo.CurrentCulture.CompareInfo.IndexOf(g.Nome, cerca, CompareOptions.IgnoreCase | CompareOptions.IgnoreNonSpace) >= 0)).ToList();

        mostrati.Clear(); inAttesa.Clear();
        Griglia.ItemTemplateSelector = new Scelta((DataTemplate)FindResource(elenco ? "Riga" : "Copertina"));
        // vista principale: prima i recenti e i preferiti, poi tutti
        if (filtro == "all" && cerca.Length == 0 && ordine == "name" && scelti.Count >= 5)
        {
            int prima = Sezione("Recenti", scelti.Where(g => g.Ultima != null).OrderByDescending(g => g.Ultima).Take(6)) + Sezione("Preferiti", scelti.Where(g => g.Preferito));
            Sezione(prima > 0 ? "Tutti i giochi" : "", scelti);
        }
        else Sezione("", scelti);
        Aggiungi(40);
        Scorri.ScrollToTop();

        string cosa = filtro == "todo" ? "da installare" : tutti.Count == 1 ? "gioco installato" : "giochi installati";
        Conteggio.Text = scelti.Count == tutti.Count ? $"{tutti.Count} {cosa}" : $"{scelti.Count} di {tutti.Count} {cosa}";
        Vuoto.Visibility = Visibility.Collapsed;
        if (scelti.Count > 0) return;
        if (cerca.Length > 0) Avviso($"Nessun gioco si chiama \"{cerca}\"", "Prova con una parte del nome.");
        else if (filtro == "fav") Avviso("Nessun preferito", "I giochi che segni come preferiti compaiono qui.");
        else if (filtro == "recent") Avviso("Nessuna partita ancora", "I giochi installati che avvii compaiono qui.");
        else if (filtro == "todo") Avviso("Niente da installare", "Qui compaiono i giochi del tuo account Steam non ancora installati.");
        else Avviso("Nessun gioco installato", "Guarda tra quelli da installare.");
    }

    IEnumerable<Gioco> Ordina(IEnumerable<Gioco> l)
    {
        string o = filtro == "recent" && ordine == "name" ? "recent" : ordine;
        var per = o switch
        {
            "hours" => l.OrderByDescending(g => g.Secondi),
            "recent" => l.OrderByDescending(g => g.Ultima ?? DateTime.MinValue),
            _ => l.OrderBy(_ => 0)
        };
        return per.ThenBy(g => g.Nome, StringComparer.CurrentCultureIgnoreCase);
    }

    int Sezione(string titolo, IEnumerable<Gioco> l)
    {
        var giochi = l.ToList();
        if (giochi.Count == 0) return 0;
        if (titolo.Length > 0) inAttesa.Enqueue(new TitoloSezione(titolo));
        foreach (var g in giochi) inAttesa.Enqueue(g);
        return giochi.Count;
    }

    void Aggiungi(int n) { while (n-- > 0 && inAttesa.Count > 0) mostrati.Add(inAttesa.Dequeue()); }

    void Avviso(string titolo, string testo)
    {
        VuotoTitolo.Text = titolo; VuotoTesto.Text = testo; Vuoto.Visibility = Visibility.Visible;
    }

    void Scegli(Button b, bool si)
    {
        b.Background = si ? (Brush)FindResource("Acc") : (Brush)new BrushConverter().ConvertFromString("#0C0A14")!;
        b.BorderBrush = (Brush)new BrushConverter().ConvertFromString(si ? "#FF8AC8" : "#807A00FF")!;
        b.Foreground = si ? Brushes.White : (Brush)new BrushConverter().ConvertFromString("#E9DDFF")!;
    }

    // almeno la larghezza scelta con il cursore, poi quanto basta per riempire la riga (18 = distanza tra le schede)
    void Misura()
    {
        double spazio = Scorri.ActualWidth - 24, minima = Math.Round(Grandezza.Value);
        if (spazio <= 0) return;
        Larghezza = spazio < minima + 18 ? minima : Math.Floor(spazio / Math.Floor(spazio / (minima + 18))) - 18;
        Altezza = Larghezza * 1.5;
        LarghezzaRiga = Math.Max(680, spazio - 6);
    }

    void Filtro_Click(object sender, RoutedEventArgs e) { filtro = (string)((Button)sender).Tag; Mostra(); }
    void Ordine_Click(object sender, RoutedEventArgs e) { ordine = (string)((Button)sender).Tag; Mostra(); }
    void Vista_Click(object sender, RoutedEventArgs e) { elenco = sender == VistaElenco; Mostra(); }
    void Grandezza_ValueChanged(object sender, RoutedPropertyChangedEventArgs<double> e) { if (IsLoaded) Misura(); }
    void Scorri_SizeChanged(object sender, SizeChangedEventArgs e) => Misura();
    void Scorri_ScrollChanged(object sender, ScrollChangedEventArgs e)
    {
        if (inAttesa.Count > 0 && e.VerticalOffset + e.ViewportHeight > e.ExtentHeight - 600) Aggiungi(20);
    }
    void Cerca_TextChanged(object sender, TextChangedEventArgs e)
    {
        Suggerimento.Visibility = Cerca.Text.Length == 0 ? Visibility.Visible : Visibility.Collapsed;
        Mostra();
    }

    // ------------------------------------------------ scheda del gioco
    void Gioco_Click(object sender, RoutedEventArgs e)
    {
        var g = (Gioco)((Button)sender).DataContext;
        aperto = g;
        SImmagine.Background = ImmagineConverter.Pennello(g, 800);
        SNome.Text = g.Nome; SNegozio.Text = g.Negozio;
        SStato.Text = g.Installato ? "installato" : "da installare";
        SStato.Foreground = (Brush)new BrushConverter().ConvertFromString(g.Installato ? "#00D26A" : "#FFB547")!;
        SOre.Text = Testi.Ore(g.Secondi); SUltima.Text = Testi.QuantoFa(g.Ultima, DateTime.Now); SSessioni.Text = g.Sessioni.ToString(CultureInfo.CurrentCulture);
        SAvvia.Content = g.Installato ? "AVVIA" : "Installa con Steam";
        SAvvia.Visibility = g.Installato || g.SteamId != null ? Visibility.Visible : Visibility.Collapsed;
        SCartella.Visibility = g.Cartella.Length > 0 ? Visibility.Visible : Visibility.Collapsed;
        SVerifica.Visibility = g.SteamId != null && g.Installato ? Visibility.Visible : Visibility.Collapsed;
        SNegozioApri.Visibility = g.SteamId != null ? Visibility.Visible : Visibility.Collapsed;
        SPercorso.Text = g.Cartella; SMessaggio.Text = "";
        Scheda.IsHitTestVisible = true;
        if (Scheda.Visibility == Visibility.Visible) return;
        Scheda.Visibility = Visibility.Visible;
        Velo.BeginAnimation(OpacityProperty, new DoubleAnimation(0, 1, TimeSpan.FromMilliseconds(300)));
        SchedaX.BeginAnimation(TranslateTransform.XProperty, new DoubleAnimation(420, 0, TimeSpan.FromMilliseconds(300)) { EasingFunction = new CubicEase() });
    }

    void ChiudiScheda()
    {
        if (!Scheda.IsHitTestVisible) return;
        Scheda.IsHitTestVisible = false;
        Velo.BeginAnimation(OpacityProperty, new DoubleAnimation(0, TimeSpan.FromMilliseconds(200)));
        var via = new DoubleAnimation(420, TimeSpan.FromMilliseconds(200));
        via.Completed += (_, _) => { if (!Scheda.IsHitTestVisible) Scheda.Visibility = Visibility.Collapsed; };   // riaperta nel frattempo: resta
        SchedaX.BeginAnimation(TranslateTransform.XProperty, via);
    }

    void Gioco_DoppioClic(object sender, MouseButtonEventArgs e)
    {
        if (e.ChangedButton != MouseButton.Left || (Gioco)((Button)sender).DataContext is not { Installato: true } g) return;
        e.Handled = true;
        SMessaggio.Text = Collegamenti.Apri(g.Avvio) ?? "Avvio richiesto.";
    }

    void Avvia_Click(object sender, RoutedEventArgs e)
    {
        if (aperto is { } g) SMessaggio.Text = Collegamenti.Apri(g.Installato ? g.Avvio : "steam://install/" + g.SteamId) ?? (g.Installato ? "Avvio richiesto." : "Richiesta inviata a Steam.");
    }
    void Verifica_Click(object sender, RoutedEventArgs e) => SMessaggio.Text = Collegamenti.Apri("steam://validate/" + aperto?.SteamId) ?? "Richiesta inviata a Steam.";
    void Negozio_Click(object sender, RoutedEventArgs e) => SMessaggio.Text = Collegamenti.Apri("steam://store/" + aperto?.SteamId) ?? "";
    void Cartella_Click(object sender, RoutedEventArgs e) => SMessaggio.Text = Collegamenti.ApriCartella(aperto?.Cartella ?? "") ?? "";
    void ChiudiScheda_Click(object sender, RoutedEventArgs e) => ChiudiScheda();
    void Velo_Click(object sender, MouseButtonEventArgs e) => ChiudiScheda();

    // titoli delle sezioni con il loro modello, giochi con quello della vista scelta
    sealed class Scelta : DataTemplateSelector
    {
        readonly DataTemplate gioco;
        public Scelta(DataTemplate gioco) => this.gioco = gioco;
        public override DataTemplate? SelectTemplate(object item, DependencyObject container) => item is Gioco ? gioco : null;
    }
}

public sealed class TitoloSezione
{
    public TitoloSezione(string testo) => Testo = testo;
    public string Testo { get; }
}

// Immagine del gioco, letta già rimpicciolita per usare meno RAM
public sealed class ImmagineConverter : IValueConverter
{
    public object? Convert(object value, Type targetType, object parameter, CultureInfo culture) => value is Gioco g ? Pennello(g, g.Verticale ? 300 : 460) : null;
    public object ConvertBack(object value, Type targetType, object parameter, CultureInfo culture) => throw new NotSupportedException();

    public static ImageBrush? Pennello(Gioco g, int larghezza)
    {
        if (g.Copertina == null) return null;
        try
        {
            var b = new BitmapImage();
            b.BeginInit();
            b.UriSource = new Uri(g.Copertina);
            b.DecodePixelWidth = larghezza;
            b.CacheOption = BitmapCacheOption.OnLoad;
            b.CreateOptions = BitmapCreateOptions.IgnoreColorProfile;
            b.EndInit();
            b.Freeze();
            return new ImageBrush(b) { Stretch = Stretch.UniformToFill };
        }
        catch (Exception e) when (e is IOException or NotSupportedException or UnauthorizedAccessException or ArgumentException) { return null; }   // immagine rovinata: resta il nome
    }
}
