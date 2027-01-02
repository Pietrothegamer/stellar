using System;
using System.Threading;

namespace Stellar;

// Un solo Stellar alla volta sui dati. Il nome è lo stesso della 3.6, così vecchio e nuovo non girano insieme.
public static class IstanzaUnica
{
    public const string NomeStellar = @"Local\StellarLauncher3";

    // null se un altro programma ha già il blocco. Va rilasciato (Dispose) dallo stesso thread che l'ha preso.
    public static IDisposable? Prendi(string nome = NomeStellar)
    {
        var m = new Mutex(false, nome);
        bool preso;
        try { preso = m.WaitOne(0); }
        catch (AbandonedMutexException) { preso = true; }   // il proprietario precedente si è chiuso male
        if (preso) return new Blocco(m);
        m.Dispose();
        return null;
    }

    sealed class Blocco : IDisposable
    {
        Mutex? mutex;
        public Blocco(Mutex m) { mutex = m; }
        public void Dispose()
        {
            if (mutex == null) return;
            mutex.ReleaseMutex();
            mutex.Dispose();
            mutex = null;
        }
    }
}
