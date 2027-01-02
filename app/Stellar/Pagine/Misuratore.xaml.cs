using System;
using System.Collections.Generic;
using System.Globalization;
using System.Linq;
using System.Windows;
using System.Windows.Automation;
using System.Windows.Controls;
using System.Windows.Media;
using System.Windows.Media.Animation;
using System.Windows.Shapes;

namespace Stellar.Pagine;

// Una misura in tempo reale: anello, numero che scorre e grafico continuo degli ultimi 50 secondi
public partial class Misuratore : UserControl
{
    public const int Intervallo = 2000;
    const int Punti = 26;
    const double Giro = Math.PI * 48 / 4;   // circonferenza dell'anello divisa per lo spessore
    static readonly DependencyProperty NumeroProperty = DependencyProperty.Register("Numero", typeof(double), typeof(Misuratore), new PropertyMetadata(0.0, (d, e) =>
        {
            string t = ((double)e.NewValue).ToString("N0", CultureInfo.CurrentCulture) + "%";
            if (((Misuratore)d).Valore.Text != t) ((Misuratore)d).Valore.Text = t;
        }));
    readonly Queue<double> storia = new();

    public Misuratore()
    {
        InitializeComponent();
        Grafico.SizeChanged += (_, _) => Disegna(false);
    }

    public bool Mosso { get; set; } = true;

    public string Etichetta
    {
        get => Nome.Text;
        set { Nome.Text = value; AutomationProperties.SetAutomationId(Valore, "Valore" + value); }
    }

    public void Mostra(double? valore, string sotto)
    {
        Sotto.Text = sotto;
        if (valore is not { } x) { BeginAnimation(NumeroProperty, null); Valore.Text = "--"; return; }
        bool prima = storia.Count == 0;
        bool uguale = !prima && Math.Round(x) == Math.Round(storia.Last());   // niente animazioni se il numero resta lo stesso
        if (uguale) { }
        else if (Mosso)
        {
            Movimento.Anima(this, NumeroProperty, x, 700, new CubicEase { EasingMode = EasingMode.EaseOut }, fotogrammi: 20);
            Movimento.Anima(Anello, Shape.StrokeDashOffsetProperty, Giro * (1 - x / 100), 900, Movimento.Rimbalzo, fotogrammi: 20);
        }
        else
        {
            BeginAnimation(NumeroProperty, null); SetValue(NumeroProperty, x);
            Anello.BeginAnimation(Shape.StrokeDashOffsetProperty, null); Anello.StrokeDashOffset = Giro * (1 - x / 100);
        }
        if (prima) Valore.Text = x.ToString("N0", CultureInfo.CurrentCulture) + "%";
        storia.Enqueue(x);
        while (storia.Count > Punti) storia.Dequeue();
        Disegna(Mosso && Movimento.Si);
    }

    double Altezza(double v) => Grafico.ActualHeight - 4 - v / 100 * (Grafico.ActualHeight - 10);

    // la linea avanza di un passo per tutta la durata dell'intervallo: il movimento non si ferma mai
    void Disegna(bool scorri)
    {
        double l = Grafico.ActualWidth - 9, a = Grafico.ActualHeight, passo = l / (Punti - 2);
        if (l <= 0 || storia.Count == 0) return;
        var linea = new PointCollection(storia.Select((y, i) => new Point(l - (storia.Count - 1 - i) * passo, Altezza(y))));
        Linea.Points = linea;
        Area.Points = new PointCollection(linea.Concat(new[] { new Point(l, a), new Point(linea[0].X, a) }));
        Punto.Visibility = Visibility.Visible;
        double y1 = Altezza(storia.Last());
        if (!scorri || storia.Count < 2) { Scorre.BeginAnimation(TranslateTransform.XProperty, null); PuntoY.BeginAnimation(TranslateTransform.YProperty, null); PuntoY.Y = y1; return; }
        Muovi(Scorre, TranslateTransform.XProperty, passo, 0);
        Muovi(PuntoY, TranslateTransform.YProperty, null, y1);
    }

    static void Muovi(Animatable cosa, DependencyProperty p, double? da, double a)
    {
        var n = new DoubleAnimation(a, TimeSpan.FromMilliseconds(Intervallo)) { From = da };
        Timeline.SetDesiredFrameRate(n, 12);
        cosa.BeginAnimation(p, n);
    }
}
