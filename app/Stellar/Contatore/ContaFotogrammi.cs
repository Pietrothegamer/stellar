using System;
using System.Collections.Generic;
using System.Linq;

namespace Stellar;

// Dai momenti in cui un gioco mostra un'immagine ricava gli FPS dell'ultimo secondo. I tempi sono in decimi di microsecondo (FILETIME).
public sealed class ContaFotogrammi
{
    const long Secondo = 10_000_000;
    public const ulong DalSistema = ulong.MaxValue;   // giochi Vulkan e OpenGL: si contano dal driver video di Windows

    readonly object blocco = new();
    readonly Dictionary<ulong, Queue<long>> tempi = new();

    public void Azzera() { lock (blocco) tempi.Clear(); }

    // superficie: un gioco può averne più di una, conta la più veloce
    public void Segna(ulong superficie, long quando)
    {
        lock (blocco)
        {
            if (!tempi.TryGetValue(superficie, out var t)) tempi[superficie] = t = new Queue<long>();
            t.Enqueue(quando);
            while (quando - t.Peek() > Secondo) t.Dequeue();
        }
    }

    // null se il gioco non mostra immagini da 2,5 secondi: Windows consegna i segnali con al massimo un secondo di ritardo
    public double? Leggi(long adesso)
    {
        lock (blocco)
        {
            foreach (var vecchia in tempi.Where(t => adesso - t.Value.Last() > 2.5 * Secondo).Select(t => t.Key).ToList()) tempi.Remove(vecchia);
            double? dalGioco = Massimo(tempi.Where(t => t.Key != DalSistema));
            return dalGioco ?? Massimo(tempi.Where(t => t.Key == DalSistema));
        }
    }

    static double? Massimo(IEnumerable<KeyValuePair<ulong, Queue<long>>> l)
    {
        var fps = l.Select(t => t.Value).Where(q => q.Count > 1 && q.Last() > q.Peek()).Select(q => (q.Count - 1) * (double)Secondo / (q.Last() - q.Peek())).ToList();
        return fps.Count > 0 ? fps.Max() : null;
    }
}
