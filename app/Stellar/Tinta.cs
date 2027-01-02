using System;
using System.Linq;

namespace Stellar;

// Il colore di un gioco, ricavato dalla copertina: quello saturo che occupa più spazio, reso adatto ai pulsanti
public static class Tinta
{
    // pixel in formato BGRA. null se l'immagine è quasi tutta grigia
    public static (byte R, byte G, byte B)? Da(byte[] bgra)
    {
        var peso = new double[36]; var somma = new double[36, 3];
        for (int i = 0; i + 3 < bgra.Length; i += 4)
        {
            double b = bgra[i] / 255.0, g = bgra[i + 1] / 255.0, r = bgra[i + 2] / 255.0;
            double max = Math.Max(r, Math.Max(g, b)), min = Math.Min(r, Math.Min(g, b)), d = max - min;
            if (max < 0.25 || d / max < 0.35) continue;
            double h = (max == r ? (g - b) / d + 6 : max == g ? (b - r) / d + 2 : (r - g) / d + 4) % 6;
            int c = (int)(h * 6) % 36;
            double p = d * d;   // contano di più i colori vivi
            peso[c] += p; somma[c, 0] += r * p; somma[c, 1] += g * p; somma[c, 2] += b * p;
        }
        if (peso.Sum() <= bgra.Length / 4 * 0.01) return null;
        // le tonalità vicine si aiutano, così un colore sfumato non perde contro uno piccolo e piatto
        int v = Enumerable.Range(0, 36).OrderByDescending(c => peso[c] + 0.6 * (peso[(c + 1) % 36] + peso[(c + 35) % 36])).First();
        return Regola(somma[v, 0] / peso[v], somma[v, 1] / peso[v], somma[v, 2] / peso[v]);
    }

    // scritte scure quando il bianco non si leggerebbe bene sopra il colore
    public static bool ScritteScure((byte R, byte G, byte B) c) => 1.05 / (Luminosita(c) + 0.05) < 3.5;

    static double Luminosita((byte R, byte G, byte B) c)
    {
        static double L(byte x) { double v = x / 255.0; return v <= 0.04045 ? v / 12.92 : Math.Pow((v + 0.055) / 1.055, 2.4); }
        return 0.2126 * L(c.R) + 0.7152 * L(c.G) + 0.0722 * L(c.B);
    }

    // né troppo scuro sul fondo nero né troppo pallido: luminosità HSL tra 0,52 e 0,68, saturazione almeno 0,65
    static (byte, byte, byte) Regola(double r, double g, double b)
    {
        double max = Math.Max(r, Math.Max(g, b)), min = Math.Min(r, Math.Min(g, b)), l = (max + min) / 2, d = max - min;
        double s = d / (1 - Math.Abs(2 * l - 1)), nl = Math.Min(0.68, Math.Max(0.52, l)), ns = Math.Min(0.95, Math.Max(0.65, s));
        double croma = (1 - Math.Abs(2 * nl - 1)) * ns, basso = nl - croma / 2;
        byte N(double x) => (byte)Math.Round(255 * (basso + (x - min) / d * croma));
        return (N(r), N(g), N(b));
    }
}
