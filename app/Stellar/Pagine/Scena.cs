using System;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using System.Windows.Media.Animation;
using System.Windows.Shapes;

namespace Stellar.Pagine;

// L'immagine grande: passa da un gioco all'altro senza vuoti, si avvicina piano piano e segue di poco il cursore
public sealed class Scena : Grid
{
    // si muove l'immagine dentro il rettangolo, non il rettangolo: così non serve ritagliare gli angoli a ogni fotogramma
    readonly ScaleTransform zoom = new(1, 1, 0.5, 0.5);
    readonly TranslateTransform spostamento = new();
    readonly AnimationClock lento;
    ImageSource? mostrata;

    public Scena()
    {
        var a = new DoubleAnimation(1, 1.06, TimeSpan.FromSeconds(20)) { AutoReverse = true, RepeatBehavior = RepeatBehavior.Forever, EasingFunction = new SineEase { EasingMode = EasingMode.EaseInOut } };
        Timeline.SetDesiredFrameRate(a, 12);   // è lentissimo: di più non si vede e costa
        lento = a.CreateClock();
        zoom.ApplyAnimationClock(ScaleTransform.ScaleXProperty, lento); zoom.ApplyAnimationClock(ScaleTransform.ScaleYProperty, lento);
        lento.Controller!.Pause();
    }

    public void Vivi(bool si) { if (si && Movimento.Si) lento.Controller!.Resume(); else lento.Controller!.Pause(); }

    public void Mostra(ImageSource? immagine)
    {
        if (ReferenceEquals(immagine, mostrata) && Children.Count > 0) return;
        mostrata = immagine;
        while (Children.Count > 1) Children.RemoveAt(0);   // cambi veloci: resta solo l'ultima
        var s = new ScaleTransform(1, 1, 0.5, 0.5);
        var nuovo = new Rectangle { RadiusX = 20, RadiusY = 20, Fill = (Brush)FindResource("Acd") };
        if (immagine != null) nuovo.Fill = new ImageBrush(immagine) { Stretch = Stretch.UniformToFill, RelativeTransform = new TransformGroup { Children = { s, zoom, new ScaleTransform(1.04, 1.04, 0.5, 0.5) } }, Transform = spostamento };
        var vecchio = Children.Count > 0 ? (Rectangle)Children[0] : null;
        Children.Add(nuovo);
        Movimento.Anima(s, ScaleTransform.ScaleXProperty, 1, 520, Movimento.Morbido, 1.08);
        Movimento.Anima(s, ScaleTransform.ScaleYProperty, 1, 520, Movimento.Morbido, 1.08);
        // quella di prima resta sotto finché la nuova non la copre: nessun istante vuoto
        Movimento.Anima(nuovo, OpacityProperty, 1, 520, null, 0, 0, () => { if (vecchio != null) Children.Remove(vecchio); });
    }

    // da -1 a 1 rispetto al centro
    public void Guarda(double x, double y)
    {
        if (!Movimento.Si) return;
        Movimento.Anima(spostamento, TranslateTransform.XProperty, -10 * x, 600, Movimento.Morbido);
        Movimento.Anima(spostamento, TranslateTransform.YProperty, -8 * y, 600, Movimento.Morbido);
    }

    // la parte di immagine che sta dietro un vetro
    public Brush? Dietro(FrameworkElement vetro, System.Windows.Media.Imaging.BitmapSource? sfocata)
    {
        if (sfocata == null || ActualWidth <= 0 || vetro.ActualWidth <= 0) return null;
        var p = vetro.TranslatePoint(new Point(), this);
        double k = Math.Max(ActualWidth / sfocata.PixelWidth, ActualHeight / sfocata.PixelHeight), l = sfocata.PixelWidth * k, a = sfocata.PixelHeight * k;
        return new ImageBrush(sfocata) { Stretch = Stretch.Fill, Viewbox = new Rect((p.X + (l - ActualWidth) / 2) / l, (p.Y + (a - ActualHeight) / 2) / a, vetro.ActualWidth / l, vetro.ActualHeight / a) };
    }
}
