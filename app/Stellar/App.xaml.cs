using System.Windows;
using System.Windows.Controls;

namespace Stellar;

public partial class App : Application
{
    static App()
    {
        // da .NET 4.8.1 i suggerimenti durano 2147483647 ms e mandano in errore i timer di WPF: bastano 30 secondi
        ToolTipService.ShowDurationProperty.OverrideMetadata(typeof(DependencyObject), new FrameworkPropertyMetadata(30000));
    }
}
