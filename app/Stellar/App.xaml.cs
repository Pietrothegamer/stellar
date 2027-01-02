using System.IO;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Markup;

namespace Stellar;

public partial class App : Application
{
    static App()
    {
        // da .NET 4.8.1 i suggerimenti durano 2147483647 ms e mandano in errore i timer di WPF: bastano 30 secondi
        ToolTipService.ShowDurationProperty.OverrideMetadata(typeof(DependencyObject), new FrameworkPropertyMetadata(30000));
    }

    protected override void OnStartup(StartupEventArgs e)
    {
        base.OnStartup(e);
        var percorsi = Percorsi.Predefiniti();
        var diario = new Diario(percorsi);
        string tema = Impostazioni.Carica(new FileJson(percorsi, diario), percorsi, diario).Tema;
        // lo stile si legge con i colori del tema già al loro posto, prima di creare la finestra
        using (var lettore = new StreamReader(typeof(App).Assembly.GetManifestResourceStream("Stellar.Stile.xaml")!))
            Resources = (ResourceDictionary)XamlReader.Parse(Tema.Converti(lettore.ReadToEnd(), tema));
        MainWindow = new Finestra();
        MainWindow.Show();
    }
}
