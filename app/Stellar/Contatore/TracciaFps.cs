using System;
using System.ComponentModel;
using System.Runtime.InteropServices;
using System.Threading;

namespace Stellar;

// Ascolta i segnali che Windows emette quando un programma mostra un'immagine (ETW). Non entra nel gioco e non legge la sua memoria.
// Windows lo permette solo con i diritti di amministratore.
public sealed class TracciaFps : IDisposable
{
    const string Nome = "StellarFps";
    static readonly Guid Dxgi = new("CA11C036-0102-4A2D-A6AD-F03CFED5D3C9"), D3d9 = new("783ACA0A-790E-4D7F-8451-AA850511C6B9"), DxgKrnl = new("802EC45A-1E99-4B83-9920-87C98277BA9D");

    readonly ContaFotogrammi conta;
    readonly Evento alSegnale;   // tenuto qui: lo usa Windows
    readonly ulong sessione, lettura;
    readonly Thread ascolto;
    volatile int processo;

    public TracciaFps(ContaFotogrammi conta)
    {
        if (IntPtr.Size != 8) throw new PlatformNotSupportedException("Il contatore FPS funziona solo con Windows a 64 bit.");
        this.conta = conta;
        alSegnale = Segnale;
        Ferma();   // rimasta aperta se l'ultima volta il programma si è chiuso male
        var p = NuoveProprieta();
        Controlla(StartTrace(out sessione, Nome, ref p));
        try
        {
            Attiva(Dxgi, 2, 42, 55);
            Attiva(D3d9, 2, 1);
            Attiva(DxgKrnl, 0x8000000, 184);
            lettura = Apri();
        }
        catch { Ferma(); throw; }
        ascolto = new Thread(() => { ulong l = lettura; ProcessTrace(ref l, 1, IntPtr.Zero, IntPtr.Zero); }) { IsBackground = true, Name = "FPS" };
        ascolto.Start();
    }

    // il processo da contare, 0 = nessuno
    public int Processo
    {
        get => processo;
        set { if (processo == value) return; processo = 0; conta.Azzera(); processo = value; }
    }

    public void Dispose()
    {
        processo = 0;
        Ferma();
        ascolto.Join(3000);
        CloseTrace(lettura);
    }

    void Segnale(IntPtr r)
    {
        // EVENT_RECORD a 64 bit: processo a 12, ora a 16, provider a 24, codice a 40, lunghezza dei dati a 86, dati a 96
        int p = processo;
        if (p == 0 || Marshal.ReadInt32(r, 12) != p) return;
        long quando = Marshal.ReadInt64(r, 16);
        int codice = (ushort)Marshal.ReadInt16(r, 40);
        if (codice == 184) { conta.Segna(ContaFotogrammi.DalSistema, quando); return; }
        int puntatore = (Marshal.ReadInt16(r, 4) & 0x20) != 0 ? 4 : 8;   // gioco a 32 bit
        if ((ushort)Marshal.ReadInt16(r, 86) < puntatore + 4) return;
        IntPtr dati = Marshal.ReadIntPtr(r, 96);
        if (codice != 1 && (Marshal.ReadInt32(dati, puntatore) & 1) != 0) return;   // DXGI_PRESENT_TEST: il gioco controlla soltanto, non mostra niente
        conta.Segna(puntatore == 4 ? (uint)Marshal.ReadInt32(dati) : (ulong)Marshal.ReadInt64(dati), quando);
    }

    void Attiva(Guid fonte, ulong gruppo, params short[] codici)
    {
        // solo i codici che servono, così Windows non manda tutto il resto
        IntPtr filtro = Marshal.AllocHGlobal(4 + 2 * codici.Length), descrizione = Marshal.AllocHGlobal(16);
        try
        {
            Marshal.WriteInt16(filtro, 0, 1); Marshal.WriteInt16(filtro, 2, (short)codici.Length);
            Marshal.Copy(codici, 0, filtro + 4, codici.Length);
            Marshal.WriteInt64(descrizione, 0, filtro.ToInt64()); Marshal.WriteInt32(descrizione, 8, 4 + 2 * codici.Length); Marshal.WriteInt32(descrizione, 12, unchecked((int)0x80000200));
            var p = new ParametriFonte { Versione = 2, Filtri = descrizione, QuantiFiltri = 1 };
            Controlla(EnableTraceEx2(sessione, ref fonte, 1, 5, gruppo, 0, 0, ref p));
        }
        finally { Marshal.FreeHGlobal(filtro); Marshal.FreeHGlobal(descrizione); }
    }

    ulong Apri()
    {
        const int Lunghezza = 448;   // EVENT_TRACE_LOGFILEW a 64 bit
        IntPtr f = Marshal.AllocHGlobal(Lunghezza), nome = Marshal.StringToHGlobalUni(Nome);
        try
        {
            Marshal.Copy(new byte[Lunghezza], 0, f, Lunghezza);
            Marshal.WriteIntPtr(f, 8, nome);
            Marshal.WriteInt32(f, 28, 0x10000100);   // in tempo reale, un segnale alla volta
            Marshal.WriteIntPtr(f, 424, Marshal.GetFunctionPointerForDelegate(alSegnale));
            ulong l = OpenTrace(f);
            if (l == ulong.MaxValue) throw new Win32Exception();
            return l;
        }
        finally { Marshal.FreeHGlobal(f); Marshal.FreeHGlobal(nome); }
    }

    static void Ferma() { var p = NuoveProprieta(); ControlTrace(0, Nome, ref p, 1); }
    static void Controlla(int errore) { if (errore != 0) throw new Win32Exception(errore); }
    static Proprieta NuoveProprieta() => new()
    {
        Dimensione = (uint)Marshal.SizeOf(typeof(Proprieta)), Orologio = 1, Opzioni = 0x20000, KbBlocco = 64, MinimoBlocchi = 4, MassimoBlocchi = 32,
        Modo = 0x100, Consegna = 1, PosNomeFile = 0, PosNome = (uint)Marshal.OffsetOf(typeof(Proprieta), nameof(Proprieta.Testo))
    };

    delegate void Evento(IntPtr record);

    // EVENT_TRACE_PROPERTIES, con in fondo lo spazio per il nome
    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    struct Proprieta
    {
        public uint Dimensione, Fornitore; public ulong Contesto; public long Ora; public Guid Id; public uint Orologio, Opzioni;
        public uint KbBlocco, MinimoBlocchi, MassimoBlocchi, MassimoFile, Modo, Consegna, Gruppi; public int Eta;
        public uint Blocchi, Liberi, Persi, Scritti, PersiFile, PersiTempoReale; public IntPtr Filo; public uint PosNomeFile, PosNome;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 256)] public string? Testo;
    }

    [StructLayout(LayoutKind.Sequential)]
    struct ParametriFonte { public uint Versione, Proprieta, Opzioni; public Guid Origine; public IntPtr Filtri; public uint QuantiFiltri; }

    [DllImport("advapi32.dll", CharSet = CharSet.Unicode, EntryPoint = "StartTraceW")] static extern int StartTrace(out ulong sessione, string nome, ref Proprieta p);
    [DllImport("advapi32.dll", CharSet = CharSet.Unicode, EntryPoint = "ControlTraceW")] static extern int ControlTrace(ulong sessione, string nome, ref Proprieta p, uint comando);
    [DllImport("advapi32.dll")] static extern int EnableTraceEx2(ulong sessione, ref Guid fonte, uint comando, byte livello, ulong gruppi, ulong tutti, uint attesa, ref ParametriFonte p);
    [DllImport("advapi32.dll", EntryPoint = "OpenTraceW", SetLastError = true)] static extern ulong OpenTrace(IntPtr file);
    [DllImport("advapi32.dll")] static extern int ProcessTrace(ref ulong lettura, uint quante, IntPtr da, IntPtr a);
    [DllImport("advapi32.dll")] static extern int CloseTrace(ulong lettura);
}
