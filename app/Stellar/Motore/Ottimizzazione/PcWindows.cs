using System;
using System.Collections.Generic;
using System.ComponentModel;
using System.Diagnostics;
using System.IO;
using System.Linq;
using System.Runtime.InteropServices;
using System.Security;
using System.Threading;
using Microsoft.Win32;

namespace Stellar;

public sealed partial class Pc
{
    public static Pc Questo() => new Pc(new PianoEnergeticoWindows(), new RegistroUtenteWindows(), new ProcessiWindows(), new ParametriDiWindows());
}

// powrprof.dll al posto di powercfg: niente finestre né testo da interpretare
internal sealed class PianoEnergeticoWindows : IPianoEnergetico
{
    public string? Attivo()
    {
        if (PowerGetActiveScheme(IntPtr.Zero, out var p) != 0) return null;
        try { return Marshal.PtrToStructure<Guid>(p).ToString(); }
        finally { LocalFree(p); }
    }

    public IReadOnlyList<string> Elenco()
    {
        var l = new List<string>();
        var spazio = new byte[16];
        uint lunghezza = 16;
        for (uint i = 0; PowerEnumerate(IntPtr.Zero, IntPtr.Zero, IntPtr.Zero, 16 /* i piani */, i, spazio, ref lunghezza) == 0; i++, lunghezza = 16)
            l.Add(new Guid(spazio).ToString());
        return l;
    }

    public string? Duplica(string modello)
    {
        if (!Guid.TryParse(modello, out var origine)) return null;
        IntPtr p = IntPtr.Zero;
        if (PowerDuplicateScheme(IntPtr.Zero, ref origine, ref p) != 0 || p == IntPtr.Zero) return null;
        try { return Marshal.PtrToStructure<Guid>(p).ToString(); }
        finally { LocalFree(p); }
    }

    public bool Attiva(string id) => Guid.TryParse(id, out var g) && PowerSetActiveScheme(IntPtr.Zero, ref g) == 0;

    [DllImport("powrprof.dll")] static extern uint PowerGetActiveScheme(IntPtr radice, out IntPtr piano);
    [DllImport("powrprof.dll")] static extern uint PowerSetActiveScheme(IntPtr radice, ref Guid piano);
    [DllImport("powrprof.dll")] static extern uint PowerEnumerate(IntPtr radice, IntPtr piano, IntPtr gruppo, uint cosa, uint indice, byte[] spazio, ref uint lunghezza);
    [DllImport("powrprof.dll")] static extern uint PowerDuplicateScheme(IntPtr radice, ref Guid origine, ref IntPtr nuovo);
    [DllImport("kernel32.dll")] static extern IntPtr LocalFree(IntPtr memoria);
}

internal sealed class RegistroUtenteWindows : IRegistroUtente
{
    public bool Leggi(string chiave, string nome, out int? valore)
    {
        int? letto = null;
        bool ok = Prova(() =>
        {
            using var k = Registry.CurrentUser.OpenSubKey(chiave);
            if (k?.GetValue(nome) is not { } v) return true;
            if (k.GetValueKind(nome) != RegistryValueKind.DWord) return false;   // non si saprebbe rimetterlo com'era
            letto = (int)v;
            return true;
        });
        valore = letto;
        return ok;
    }

    public bool Scrivi(string chiave, string nome, int valore) => Prova(() =>
    {
        using var k = Registry.CurrentUser.CreateSubKey(chiave);
        k.SetValue(nome, valore, RegistryValueKind.DWord);
        return true;
    });

    public bool Cancella(string chiave, string nome) => Prova(() =>
    {
        using var k = Registry.CurrentUser.OpenSubKey(chiave, true);
        k?.DeleteValue(nome, false);
        return true;
    });

    static bool Prova(Func<bool> cosa)
    {
        try { return cosa(); }
        catch (Exception e) when (e is SecurityException or UnauthorizedAccessException or IOException) { return false; }
    }
}

internal sealed class ProcessiWindows : IProcessi
{
    // quello che può succedere con un processo chiuso nel frattempo o protetto da Windows
    static bool Prevista(Exception e) => e is ArgumentException or InvalidOperationException or Win32Exception or NotSupportedException or FileNotFoundException;

    static T Su<T>(int id, Func<Process, T> cosa, T altrimenti)
    {
        try
        {
            using var p = Process.GetProcessById(id);
            return cosa(p);
        }
        catch (Exception e) when (Prevista(e)) { return altrimenti; }
    }

    static ProcessoAperto Completo(Process p)
    {
        string? percorso = null;
        long avvio = 0;
        try { avvio = p.StartTime.ToUniversalTime().Ticks; } catch (Exception e) when (Prevista(e)) { }
        try { percorso = p.MainModule?.FileName; } catch (Exception e) when (Prevista(e)) { }
        return new ProcessoAperto(p.Id, p.ProcessName, percorso, avvio);
    }

    static List<T> Tutti<T>(Process[] processi, Func<Process, T> cosa)
    {
        var l = new List<T>();
        foreach (var p in processi)
        {
            try { l.Add(cosa(p)); }
            catch (Exception e) when (Prevista(e)) { }
            finally { p.Dispose(); }
        }
        return l;
    }

    // solo numero e nome: serve per la RAM, il resto sarebbe lento
    public IReadOnlyList<ProcessoAperto> Tutti() => Tutti(Process.GetProcesses(), p => new ProcessoAperto(p.Id, p.ProcessName, null, 0));
    public IReadOnlyList<ProcessoAperto> PerNome(string nome) => Tutti(Process.GetProcessesByName(nome), Completo);
    public ProcessoAperto? Trova(int id) => Su<ProcessoAperto?>(id, p => p.HasExited ? null : Completo(p), null);
    public void ChiediChiusura(ProcessoAperto x) => Su(x.Id, p => p.ProcessName == x.Nome && p.CloseMainWindow(), false);

    public bool Attendi(string nome, int millisecondi)
    {
        var tempo = Stopwatch.StartNew();
        while (PerNome(nome).Count > 0)
        {
            if (tempo.ElapsedMilliseconds >= millisecondi) return false;
            Thread.Sleep(250);
        }
        return true;
    }

    public bool Termina(ProcessoAperto x) => Su(x.Id, p =>
    {
        if (p.ProcessName != x.Nome) return false;
        p.Kill();
        return true;
    }, false);

    public string? Priorita(int id) => Su<string?>(id, p => p.HasExited ? null : p.PriorityClass.ToString(), null);

    public bool ImpostaPriorita(int id, string priorita) => Enum.TryParse(priorita, out ProcessPriorityClass classe) && Su(id, p =>
    {
        p.PriorityClass = classe;
        return true;
    }, false);

    public bool Esiste(string percorso) => File.Exists(percorso);

    public bool Avvia(string percorso, string argomenti, bool ridotto)
    {
        try
        {
            using var p = Process.Start(new ProcessStartInfo(percorso, argomenti)
            { UseShellExecute = true, WindowStyle = ridotto ? ProcessWindowStyle.Minimized : ProcessWindowStyle.Normal });
            return true;
        }
        catch (Exception e) when (Prevista(e)) { return false; }
    }

    public long MemoriaUsata(int id) => Su(id, p => p.WorkingSet64, 0L);
    public bool SvuotaMemoria(int id) => Su(id, p => EmptyWorkingSet(p.Handle), false);
    public void Pausa(int millisecondi) => Thread.Sleep(millisecondi);

    [DllImport("psapi.dll")] static extern bool EmptyWorkingSet(IntPtr processo);
}

internal sealed class ParametriDiWindows : IParametriWindows
{
    const uint LeggiMouse = 3, ScriviMouse = 4, LeggiAnimazioni = 0x1042, ScriviAnimazioni = 0x1043, SalvaEAvvisa = 3;

    public int[]? Mouse()
    {
        var m = new int[3];
        return SystemParametersInfo(LeggiMouse, 0, m, 0) ? m : null;
    }

    public bool ImpostaMouse(int[] valori) => valori.Length == 3 && SystemParametersInfo(ScriviMouse, 0, valori, SalvaEAvvisa);

    public bool? Animazioni() => SystemParametersInfo(LeggiAnimazioni, 0, out int attive, 0) ? attive != 0 : (bool?)null;

    public bool ImpostaAnimazioni(bool attive) => SystemParametersInfo(ScriviAnimazioni, 0, new IntPtr(attive ? 1 : 0), SalvaEAvvisa);

    [DllImport("user32.dll")] static extern bool SystemParametersInfo(uint azione, uint parametro, [In, Out] int[] valori, uint opzioni);
    [DllImport("user32.dll")] static extern bool SystemParametersInfo(uint azione, uint parametro, out int valore, uint opzioni);
    [DllImport("user32.dll")] static extern bool SystemParametersInfo(uint azione, uint parametro, IntPtr valore, uint opzioni);
}
