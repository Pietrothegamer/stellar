using System;
using System.Linq;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using System.Windows.Media.Animation;

namespace Stellar;

public partial class Finestra : Window
{
    public Finestra()
    {
        InitializeComponent();
        PgHome.ApriLibreria += () => Mostra("Libreria");
        PgHome.ApriGioco += g => { Mostra("Libreria"); PgLibreria.ApriScheda(g); };
        foreach (Button b in Voci.Children) Movimento.SetTocco(b, true);
        Mostra("Home");
        // mentre giochi, Stellar resta fermo in sottofondo
        Activated += (_, _) => PgHome.Muovi(true);
        Deactivated += (_, _) => PgHome.Muovi(false);
        Loaded += async (_, _) =>
        {
            var a = await Archivio.Leggi();
            PgHome.Imposta(a); PgLibreria.Imposta(a); PgFps.Imposta(a);
        };
        StateChanged += (_, _) =>
        {
            PgHome.Attiva(PgHome.Visibility == Visibility.Visible && WindowState != WindowState.Minimized);
            if (WindowState == WindowState.Minimized) return;
            bool grande = WindowState == WindowState.Maximized;
            Tutto.Margin = grande ? new Thickness(8) : new Thickness(0);   // Windows taglia i bordi delle finestre ingrandite
            Ingrandisci.Content = grande ? "\uE923" : "\uE922";
            Ingrandisci.ToolTip = grande ? "Ripristina" : "Ingrandisci";
        };
    }

    void Mostra(string pagina)
    {
        var voci = Voci.Children.Cast<Button>().ToList();
        int i = voci.FindIndex(b => (string)b.Tag == pagina);
        foreach (var b in voci)
        {
            var testi = ((StackPanel)b.Content).Children.Cast<TextBlock>().ToArray();
            bool scelta = b == voci[i];
            testi[0].Foreground = (Brush)FindResource(scelta ? "Acl" : "Sub");
            testi[1].Foreground = scelta ? Brushes.White : (Brush)FindResource("Sub");
        }
        Movimento.Anima(Indicatore, TranslateTransform.YProperty, i * 48, 380, Movimento.Morbido);
        Titolo.Text = InArrivo.Text = pagina;
        PgLibreria.Visibility = pagina == "Libreria" ? Visibility.Visible : Visibility.Collapsed;
        PgHome.Visibility = pagina == "Home" ? Visibility.Visible : Visibility.Collapsed;
        PgFps.Visibility = pagina == "FPS" ? Visibility.Visible : Visibility.Collapsed;
        PgInArrivo.Visibility = pagina is "Libreria" or "Home" or "FPS" ? Visibility.Collapsed : Visibility.Visible;
        PgHome.Attiva(pagina == "Home");
    }

    void Voce_Click(object sender, RoutedEventArgs e) => Mostra((string)((Button)sender).Tag);
    void Riduci_Click(object sender, RoutedEventArgs e) => WindowState = WindowState.Minimized;
    void Ingrandisci_Click(object sender, RoutedEventArgs e) => WindowState = WindowState == WindowState.Maximized ? WindowState.Normal : WindowState.Maximized;
    void Chiudi_Click(object sender, RoutedEventArgs e) => Close();
}
