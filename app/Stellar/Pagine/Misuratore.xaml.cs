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

// Una misura in tempo reale: anello, valore e grafico degli ultimi 80 secondi
public partial class Misuratore : UserControl
{
    const double Giro = Math.PI * 48 / 4;   // circonferenza dell'anello divisa per lo spessore
    readonly Queue<double> storia = new();

    public Misuratore()
    {
        InitializeComponent();
        SizeChanged += (_, _) => Disegna();
    }

    public string Etichetta
    {
        get => Nome.Text;
        set { Nome.Text = value; AutomationProperties.SetAutomationId(Valore, "Valore" + value); }
    }

    public void Mostra(double? valore, string sotto)
    {
        Sotto.Text = sotto;
        Valore.Text = valore is { } v ? v.ToString("N0", CultureInfo.CurrentCulture) + "%" : "--";
        if (valore is not { } x) return;
        Anello.BeginAnimation(Shape.StrokeDashOffsetProperty, new DoubleAnimation(Giro * (1 - x / 100), TimeSpan.FromMilliseconds(400)));
        storia.Enqueue(x);
        while (storia.Count > 40) storia.Dequeue();
        Disegna();
    }

    // la linea occupa sempre tutta la larghezza, anche con poche misure
    void Disegna()
    {
        double l = Grafico.ActualWidth, a = Grafico.ActualHeight;
        if (l <= 0 || storia.Count < 2) return;
        var linea = new PointCollection(storia.Select((y, i) => new Point(i * l / (storia.Count - 1), 2 + (a - 4) * (1 - y / 100))));
        ((Polyline)Grafico.Children[1]).Points = linea;
        ((Polygon)Grafico.Children[0]).Points = new PointCollection(linea.Concat(new[] { new Point(l, a), new Point(0, a) }));
    }
}
