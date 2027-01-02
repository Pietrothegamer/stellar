using System.Windows.Controls;

namespace Stellar;

// Il piccolo riquadro con gli FPS: lo stesso sopra il gioco e nell'anteprima della pagina FPS
public partial class Etichetta : UserControl
{
    public Etichetta() => InitializeComponent();
    public double Fps { set => Numero.Text = value.ToString("N0"); }
}
