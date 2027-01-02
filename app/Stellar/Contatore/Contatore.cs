using System;
using System.ComponentModel;
using System.Diagnostics;
using System.Threading;

namespace Stellar;

// Accende e spegne il contatore. Gira in un secondo Stellar.exe con i diritti di amministratore (li chiede Windows):
// così la finestra principale resta senza diritti speciali.
public static class Contatore
{
    public const string Argomento = "--fps";
    public const string NomeFerma = @"Local\StellarFpsFerma";

    // creato qui e non nel processo amministratore, così Stellar può sempre usarlo
    static readonly EventWaitHandle ferma = new(false, EventResetMode.ManualReset, NomeFerma);
    static Process? processo;
    static bool rifiutato;

    public static event Action? Cambiato;
    public static string? Errore { get; private set; }
    public static bool Acceso { get { try { return processo is { HasExited: false }; } catch (Win32Exception) { return processo != null; } } }

    public static void Accendi()
    {
        if (Acceso) return;
        Errore = null; rifiutato = false; ferma.Reset();
        try
        {
            var p = Process.Start(new ProcessStartInfo(typeof(Contatore).Assembly.Location, $"{Argomento} {Process.GetCurrentProcess().Id}") { UseShellExecute = true, Verb = "runas" });
            processo = p;
            if (p != null)
            {
                p.Exited += (_, _) =>
                {
                    if (processo != p) return;
                    processo = null;
                    if (p.ExitCode != 0) Errore = "Il contatore si è fermato: " + (p.ExitCode > 0 ? new Win32Exception(p.ExitCode).Message : "errore " + p.ExitCode);
                    Cambiato?.Invoke();
                };
                p.EnableRaisingEvents = true;
            }
        }
        catch (Win32Exception e)
        {
            rifiutato = true;
            Errore = e.NativeErrorCode == 1223 ? "Senza il permesso di Windows il contatore non può leggere gli FPS." : "Il contatore non parte: " + e.Message;
        }
        Cambiato?.Invoke();
    }

    public static void Spegni() { ferma.Set(); processo = null; Errore = null; Cambiato?.Invoke(); }

    // chiamato quando si avvia un gioco; dopo un no non si chiede di nuovo fino alla prossima apertura
    public static void PrimaDelGioco() { if (App.Impostazioni.FpsAutomatici && !rifiutato) Accendi(); }
}
