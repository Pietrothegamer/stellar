using System;
using System.IO;
using System.Linq;
using System.Windows;
using System.Windows.Media;
using System.Windows.Media.Imaging;

namespace Stellar.Pagine;

// Le immagini di un gioco pronte per la Home: grande, sfocata per i vetri, logo e colore. Si prepara fuori dalla finestra.
public sealed class Aspetto
{
    public ImageSource? Grande { get; private set; }
    public BitmapSource? Sfocata { get; private set; }
    public ImageSource? Logo { get; private set; }
    public Color? Colore { get; private set; }
    public bool ScritteScure { get; private set; }

    public static Aspetto Prepara(Gioco g)
    {
        var a = new Aspetto();
        string? grande = g.Sfondo ?? g.Copertina;
        a.Grande = ImmagineConverter.Leggi(grande, 1400)?.ImageSource;
        if (ImmagineConverter.Leggi(grande, 96)?.ImageSource is BitmapSource piccola) a.Sfocata = Sfoca(piccola);
        if (ImmagineConverter.Leggi(g.Copertina ?? grande, 64)?.ImageSource is BitmapSource copertina && Tinta.Da(Pixel(copertina)) is { } c)
        {
            a.Colore = Color.FromRgb(c.R, c.G, c.B);
            a.ScritteScure = Tinta.ScritteScure(c);
        }
        if (TrovaLogo(g) is { } logo && ImmagineConverter.Leggi(logo, 640)?.ImageSource is BitmapSource l) a.Logo = Rifila(l);
        return a;
    }

    // Steam lo tiene accanto all'immagine grande, a volte in una sottocartella del gioco
    static string? TrovaLogo(Gioco g)
    {
        if (g.SteamId is not { } id || (g.Sfondo ?? g.Copertina) is not { } f) return null;
        try
        {
            for (var d = new DirectoryInfo(Path.GetDirectoryName(f)!); d != null; d = d.Parent)
            {
                if (d.Name == id) return d.GetFiles("logo.png", SearchOption.AllDirectories).FirstOrDefault()?.FullName;
                if (d.Name.Equals("librarycache", StringComparison.OrdinalIgnoreCase)) { string vecchio = Path.Combine(d.FullName, id + "_logo.png"); return File.Exists(vecchio) ? vecchio : null; }
            }
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException or ArgumentException) { }   // senza logo resta il nome scritto
        return null;
    }

    static byte[] Pixel(BitmapSource b)
    {
        var p = new byte[b.PixelWidth * b.PixelHeight * 4];
        new FormatConvertedBitmap(b, PixelFormats.Bgra32, null, 0).CopyPixels(p, b.PixelWidth * 4, 0);
        return p;
    }

    // toglie i margini trasparenti, così il logo è allineato al testo
    static ImageSource? Rifila(BitmapSource b)
    {
        var p = Pixel(b);
        int l = b.PixelWidth, x1 = l, y1 = b.PixelHeight, x2 = -1, y2 = -1;
        for (int i = 3; i < p.Length; i += 4)
        {
            if (p[i] < 16) continue;
            int x = i / 4 % l, y = i / 4 / l;
            x1 = Math.Min(x1, x); x2 = Math.Max(x2, x); y1 = Math.Min(y1, y); y2 = Math.Max(y2, y);
        }
        if (x2 < 0) return null;
        var r = new CroppedBitmap(b, new Int32Rect(x1, y1, x2 - x1 + 1, y2 - y1 + 1));
        r.Freeze();
        return r;
    }

    // tre medie una dopo l'altra somigliano a una sfocatura vera; i colori diventano un po' più vivi, come dietro un vetro
    static BitmapSource Sfoca(BitmapSource b)
    {
        int l = b.PixelWidth, a = b.PixelHeight;
        var p = Pixel(b);
        for (int giro = 0; giro < 3; giro++) { p = Media(p, l, a, 4, l * 4); p = Media(p, a, l, l * 4, 4); }
        for (int i = 0; i < p.Length; i += 4)
        {
            double grigio = 0.114 * p[i] + 0.587 * p[i + 1] + 0.299 * p[i + 2];
            for (int c = 0; c < 3; c++) p[i + c] = (byte)Math.Max(0, Math.Min(255, grigio + (p[i + c] - grigio) * 1.5));
        }
        var s = BitmapSource.Create(l, a, 96, 96, PixelFormats.Bgra32, null, p, l * 4);
        s.Freeze();
        return s;
    }

    static byte[] Media(byte[] p, int lunghezza, int righe, int passo, int riga)
    {
        const int R = 2;
        var q = new byte[p.Length];
        for (int y = 0; y < righe; y++)
            for (int x = 0; x < lunghezza; x++)
                for (int c = 0; c < 4; c++)
                {
                    int s = 0;
                    for (int k = -R; k <= R; k++) s += p[y * riga + Math.Max(0, Math.Min(lunghezza - 1, x + k)) * passo + c];
                    q[y * riga + x * passo + c] = (byte)(s / (2 * R + 1));
                }
        return q;
    }
}
