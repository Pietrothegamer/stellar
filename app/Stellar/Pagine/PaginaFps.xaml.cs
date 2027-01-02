using System.Linq;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;

namespace Stellar.Pagine;

public partial class PaginaFps : UserControl
{
    bool nonSalvato;

    public PaginaFps()
    {
        InitializeComponent();
        Interruttore.IsChecked = App.Impostazioni.FpsAutomatici;
        Contatore.Cambiato += () => Dispatcher.BeginInvoke(Aggiorna);   // può arrivare da un altro thread
        Aggiorna();
    }

    public void Imposta(Archivio a)
    {
        var g = a.Giochi.Where(x => x.Installato && x.Sfondo != null).OrderByDescending(x => x.Ultima).FirstOrDefault();
        if (g != null) Sfondo.Background = ImmagineConverter.Leggi(g.Sfondo, 1100) ?? Sfondo.Background;
    }

    void Interruttore_Click(object sender, RoutedEventArgs e)
    {
        bool si = Interruttore.IsChecked == true;
        App.Impostazioni.FpsAutomatici = si;
        nonSalvato = !App.Salva();
        if (si) Contatore.Accendi(); else Contatore.Spegni();
    }

    void Aggiorna()
    {
        bool si = App.Impostazioni.FpsAutomatici;
        Stato.Text = Contatore.Errore ?? (Contatore.Acceso ? "Acceso: apri un gioco." : si ? "Si accende quando avvii un gioco." : "Spento.");
        if (nonSalvato) Stato.Text += " La scelta vale solo per adesso: un altro Stellar è aperto.";
        Stato.Foreground = Contatore.Errore != null || nonSalvato ? new SolidColorBrush(Color.FromRgb(0xFF, 0xB5, 0x47)) : (Brush)FindResource(si ? "Acl" : "Sub");
    }
}
