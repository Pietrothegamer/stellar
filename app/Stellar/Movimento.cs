using System;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Media;
using System.Windows.Media.Animation;

namespace Stellar;

// Animazioni e risposta al tocco. Si fermano se l'utente le ha spente in Stellar o in Windows.
public static class Movimento
{
    public static bool Si => SystemParameters.ClientAreaAnimation && App.Impostazioni.Animazioni;
    public static readonly IEasingFunction Morbido = new QuinticEase { EasingMode = EasingMode.EaseOut };
    public static readonly IEasingFunction Rimbalzo = new BackEase { EasingMode = EasingMode.EaseOut, Amplitude = 0.55 };

    public static void Anima(IAnimatable cosa, DependencyProperty p, double a, int ms, IEasingFunction? curva = null, double? da = null, int attesa = 0, Action? fine = null, int fotogrammi = 0)
    {
        var n = new DoubleAnimation(a, TimeSpan.FromMilliseconds(Si ? ms : 0)) { From = da, EasingFunction = curva, BeginTime = TimeSpan.FromMilliseconds(Si ? attesa : 0) };
        if (fotogrammi > 0) Timeline.SetDesiredFrameRate(n, fotogrammi);
        if (fine != null) n.Completed += (_, _) => fine();
        cosa.BeginAnimation(p, n);
    }

    public static void Colora(IAnimatable cosa, DependencyProperty p, Color a) =>
        cosa.BeginAnimation(p, new ColorAnimation(a, TimeSpan.FromMilliseconds(Si ? 400 : 0)) { EasingFunction = new SineEase { EasingMode = EasingMode.EaseInOut } });

    // entra dal basso di 12 punti, una riga dopo l'altra
    public static void Sali(FrameworkElement e, int indice)
    {
        if (!Si) return;
        var t = e.RenderTransform as TranslateTransform;
        if (t == null || t.IsFrozen) e.RenderTransform = t = new TranslateTransform();
        int attesa = indice * 60 + 120;
        e.Opacity = 0; t.Y = 12;
        Anima(e, UIElement.OpacityProperty, 1, 520, Morbido, 0, attesa);
        Anima(t, TranslateTransform.YProperty, 0, 520, Morbido, 12, attesa);
    }

    // Si schiaccia sotto il dito e torna indietro con un piccolo rimbalzo. Il modello deve avere una parte "riflesso".
    public static readonly DependencyProperty ToccoProperty = DependencyProperty.RegisterAttached("Tocco", typeof(bool), typeof(Movimento), new PropertyMetadata(false, (d, e) => { if ((bool)e.NewValue) Tocco((Control)d); }));
    public static bool GetTocco(DependencyObject d) => (bool)d.GetValue(ToccoProperty);
    public static void SetTocco(DependencyObject d, bool v) => d.SetValue(ToccoProperty, v);

    static void Tocco(Control c)
    {
        var scala = new ScaleTransform(1, 1);
        c.RenderTransform = scala; c.RenderTransformOrigin = new Point(0.5, 0.5);
        var luce = Luce(Color.FromArgb(0x61, 255, 255, 255), 110);
        bool premuto = false;
        Border? Riflesso()
        {
            if (c.Template?.FindName("riflesso", c) is not Border r) return null;
            r.Background = luce;
            return r;
        }
        void Scala(double a, int ms, IEasingFunction? curva) { if (!Si) return; Anima(scala, ScaleTransform.ScaleXProperty, a, ms, curva); Anima(scala, ScaleTransform.ScaleYProperty, a, ms, curva); }
        void Lascia(bool dentro)
        {
            if (premuto) { premuto = false; Scala(1, 460, Rimbalzo); }
            if (Riflesso() is { } r) Anima(r, UIElement.OpacityProperty, dentro ? 0.55 : 0, 350);
        }
        c.MouseEnter += (_, e) => { Sposta(luce, e.GetPosition(c)); Lascia(true); };
        c.MouseMove += (_, e) => Sposta(luce, e.GetPosition(c));
        c.MouseLeave += (_, _) => Lascia(false);
        c.PreviewMouseLeftButtonUp += (_, _) => Lascia(c.IsMouseOver);
        c.LostMouseCapture += (_, _) => Lascia(c.IsMouseOver);
        c.PreviewMouseLeftButtonDown += (_, e) =>
        {
            premuto = true;
            Sposta(luce, e.GetPosition(c));
            Scala(0.95, 110, null);
            if (Riflesso() is { } r) Anima(r, UIElement.OpacityProperty, 1, 80);
        };
    }

    // Il bordo del riquadro si illumina attorno al cursore. Il modello deve avere una parte "bordo".
    public static readonly DependencyProperty BordoProperty = DependencyProperty.RegisterAttached("Bordo", typeof(bool), typeof(Movimento), new PropertyMetadata(false, (d, e) => { if ((bool)e.NewValue) Bordo((Control)d); }));
    public static bool GetBordo(DependencyObject d) => (bool)d.GetValue(BordoProperty);
    public static void SetBordo(DependencyObject d, bool v) => d.SetValue(BordoProperty, v);

    static void Bordo(Control c)
    {
        RadialGradientBrush? luce = null;
        void Mostra(double quanto) { if (c.Template?.FindName("bordo", c) is Border b) { b.BorderBrush = luce; Anima(b, UIElement.OpacityProperty, quanto, 300); } }
        c.MouseEnter += (_, e) => { luce ??= Luce(((SolidColorBrush)c.FindResource("Acl")).Color, 240); Sposta(luce, e.GetPosition(c)); Mostra(0.85); };
        c.MouseMove += (_, e) => { if (luce != null) Sposta(luce, e.GetPosition(c)); };
        c.MouseLeave += (_, _) => Mostra(0);
    }

    static RadialGradientBrush Luce(Color colore, double raggio) => new(colore, Color.FromArgb(0, colore.R, colore.G, colore.B)) { MappingMode = BrushMappingMode.Absolute, RadiusX = raggio, RadiusY = raggio };
    static void Sposta(RadialGradientBrush b, Point p) { b.Center = p; b.GradientOrigin = p; }
}
