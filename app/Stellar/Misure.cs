using System;
using System.Collections.Generic;
using System.ComponentModel;
using System.Diagnostics;
using System.Runtime.InteropServices;

namespace Stellar;

// Uso di processore, RAM e scheda video letto da Windows. Solo lettura.
public sealed class Misure
{
    public double? Cpu { get; private set; }
    public double Ram { get; private set; }
    public double RamUsata { get; private set; }
    public double RamTotale { get; private set; }
    public double? Gpu { get; private set; }

    long fermo, totale;
    bool gpuAssente;
    Dictionary<string, CounterSample> primaGpu = new();

    public void Aggiorna()
    {
        if (GetSystemTimes(out long f, out long k, out long u))
        {
            long t = k + u;   // il tempo del sistema comprende quello fermo
            if (totale > 0 && t > totale) Cpu = Math.Max(0, Math.Min(100, 100.0 * (1 - (double)(f - fermo) / (t - totale))));
            fermo = f; totale = t;
        }
        var m = new StatoMemoria { Lunghezza = (uint)Marshal.SizeOf(typeof(StatoMemoria)) };
        if (GlobalMemoryStatusEx(ref m))
        {
            Ram = m.Carico; RamTotale = m.Totale / 1073741824.0; RamUsata = (m.Totale - m.Libera) / 1073741824.0;
        }
        if (!gpuAssente) LeggiGpu();
    }

    void LeggiGpu()
    {
        try
        {
            var dati = new PerformanceCounterCategory("GPU Engine").ReadCategory()["Utilization Percentage"];
            if (dati == null) { gpuAssente = true; return; }
            var ora = new Dictionary<string, CounterSample>();
            double somma = 0;
            foreach (InstanceData d in dati.Values)
            {
                if (!d.InstanceName.EndsWith("engtype_3d", StringComparison.OrdinalIgnoreCase)) continue;
                ora[d.InstanceName] = d.Sample;
                if (primaGpu.TryGetValue(d.InstanceName, out var p)) somma += CounterSample.Calculate(p, d.Sample);
            }
            if (primaGpu.Count > 0) Gpu = Math.Max(0, Math.Min(100, somma));
            primaGpu = ora;
        }
        catch (Exception e) when (e is InvalidOperationException or Win32Exception or UnauthorizedAccessException) { gpuAssente = true; Gpu = null; }
    }

    [StructLayout(LayoutKind.Sequential)]
    struct StatoMemoria { public uint Lunghezza, Carico; public ulong Totale, Libera, PaginaTotale, PaginaLibera, VirtualeTotale, VirtualeLibera, Estesa; }
    [DllImport("kernel32.dll")] static extern bool GlobalMemoryStatusEx(ref StatoMemoria m);
    [DllImport("kernel32.dll")] static extern bool GetSystemTimes(out long fermo, out long sistema, out long utente);
}
