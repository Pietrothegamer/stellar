using System;
using System.Collections.Generic;
using System.ComponentModel;
using System.Globalization;
using System.IO;
using System.Linq;
using System.Threading.Tasks;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Data;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using Microsoft.Win32;

namespace Stellar;

public partial class Finestra : Window
{
    ICollectionView? vista;
    Button filtro;

    public Finestra()
    {
        InitializeComponent();
        filtro = FTutti;
        Loaded += async (_, _) => await Carica();
        StateChanged += (_, _) =>
        {
            bool grande = WindowState == WindowState.Maximized;
            Tutto.Margin = grande ? new Thickness(8) : new Thickness(0);   // Windows taglia i bordi delle finestre ingrandite
            Ingrandisci.Content = grande ? "\uE923" : "\uE922";
            Ingrandisci.ToolTip = grande ? "Ripristina" : "Ingrandisci";
        };
    }

    async Task Carica()
    {
        try
        {
            string dati = Libreria.CartellaDati;
            string? steam = Registry.GetValue(@"HKEY_CURRENT_USER\Software\Valve\Steam", "SteamPath", null) as string;
            List<Gioco> giochi = await Task.Run(() =>
            {
                var l = Libreria.Leggi(Path.Combine(dati, "library.json"));
                Copertine.Assegna(l, Copertine.IndiceSteam(steam?.Replace('/', '\\')), Path.Combine(dati, "cache", "img"));
                return l.OrderBy(g => g.Nome, StringComparer.CurrentCultureIgnoreCase).ToList();
            });
            vista = CollectionViewSource.GetDefaultView(giochi);
            vista.Filter = Visibile;
            Griglia.ItemsSource = vista;
            Aggiorna();
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException or ArgumentException or InvalidOperationException)
        {
            Vuoto.Text = "Non riesco a leggere la libreria.\n" + e.Message;
            Vuoto.Visibility = Visibility.Visible;
        }
    }

    bool Visibile(object o)
    {
        var g = (Gioco)o;
        if (filtro == FInstallati && !g.Installato || filtro == FDaInstallare && g.Installato) return false;
        return CultureInfo.CurrentCulture.CompareInfo.IndexOf(g.Nome, Cerca.Text.Trim(), CompareOptions.IgnoreCase | CompareOptions.IgnoreNonSpace) >= 0;
    }

    void Aggiorna()
    {
        if (vista == null) return;
        vista.Refresh();
        int n = vista.Cast<object>().Count();
        Conteggio.Text = n == 1 ? "1 gioco" : n + " giochi";
        Vuoto.Text = Cerca.Text.Trim().Length > 0 ? "Nessun gioco con questo nome" : "Nessun gioco qui";
        Vuoto.Visibility = n == 0 ? Visibility.Visible : Visibility.Collapsed;
    }

    void Filtro_Click(object sender, RoutedEventArgs e)
    {
        filtro = (Button)sender;
        foreach (var b in new[] { FTutti, FInstallati, FDaInstallare }) b.Style = (Style)FindResource(b == filtro ? "LibMain" : "LibChip");
        Aggiorna();
    }

    void Cerca_TextChanged(object sender, TextChangedEventArgs e)
    {
        Suggerimento.Visibility = Cerca.Text.Length == 0 ? Visibility.Visible : Visibility.Collapsed;
        Aggiorna();
    }

    void Riduci_Click(object sender, RoutedEventArgs e) => WindowState = WindowState.Minimized;
    void Ingrandisci_Click(object sender, RoutedEventArgs e) => WindowState = WindowState == WindowState.Maximized ? WindowState.Normal : WindowState.Maximized;
    void Chiudi_Click(object sender, RoutedEventArgs e) => Close();
}

// "altezza": proporzione 2:3 della copertina. "copertina": immagine del gioco, letta già rimpicciolita per usare meno RAM.
public sealed class ImmagineConverter : IValueConverter
{
    public object? Convert(object value, Type targetType, object parameter, CultureInfo culture)
    {
        if ((string)parameter == "altezza") return (double)value * 1.5;
        if (value is not Gioco { Copertina: { } file } g) return null;
        try
        {
            var b = new BitmapImage();
            b.BeginInit();
            b.UriSource = new Uri(file);
            b.DecodePixelWidth = g.Verticale ? 300 : 460;
            b.CacheOption = BitmapCacheOption.OnLoad;
            b.CreateOptions = BitmapCreateOptions.IgnoreColorProfile;
            b.EndInit();
            b.Freeze();
            return new ImageBrush(b) { Stretch = Stretch.UniformToFill };
        }
        catch (Exception e) when (e is IOException or NotSupportedException or UnauthorizedAccessException or ArgumentException) { return null; }   // immagine rovinata: resta l'iniziale
    }
    public object ConvertBack(object value, Type targetType, object parameter, CultureInfo culture) => throw new NotSupportedException();
}
