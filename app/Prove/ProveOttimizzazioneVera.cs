using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Linq;
using System.Threading;
using Stellar;

static partial class Prove
{
    // Sul PC vero si legge soltanto; si modifica solo un processo avviato dalla prova.
    static void ProvePcVero()
    {
        Console.WriteLine("Windows vero (solo lettura, più un processo della prova)");
        var pc = Pc.Questo();
        string? attivo = pc.Piano.Attivo();
        var piani = pc.Piano.Elenco();
        Prova("piani energetici letti", attivo != null && attivo.Length == 36 && piani.Contains(attivo, StringComparer.OrdinalIgnoreCase));
        Prova("registro letto: valore assente", pc.Registro.Leggi(@"Software\Microsoft\GameBar", "ValoreCheNonEsiste", out var v) && v == null);
        Prova("mouse e animazioni letti", pc.Parametri.Mouse() is { Length: 3 } && pc.Parametri.Animazioni() != null);

        using var finto = Dormiente("");
        try
        {
            var p = pc.Processi;
            var mio = p.Trova(finto.Id);
            Prova("il processo si riconosce (nome, ora di avvio, percorso)", mio != null && mio.Avvio > 0 && mio.Percorso != null
                && p.PerNome(mio.Nome).Any(x => x.Id == finto.Id) && p.Tutti().Any(x => x.Id == finto.Id) && p.Esiste(mio.Percorso));
            Prova("priorità abbassata e riletta", p.Priorita(finto.Id) == "Normal" && p.ImpostaPriorita(finto.Id, "BelowNormal") && p.Priorita(finto.Id) == "BelowNormal");
            Prova("memoria usata e alleggerita", p.MemoriaUsata(finto.Id) > 0 && p.SvuotaMemoria(finto.Id));
            Prova("chiusura forzata e attesa", mio != null && p.Termina(mio) && p.Attendi(mio.Nome + "-che-non-c'è", 100) && finto.WaitForExit(5000));
            Prova("processo che non c'è più", p.Trova(finto.Id) == null && p.Priorita(finto.Id) == null);
        }
        finally { if (!finto.HasExited) finto.Kill(); }
    }

    static Process Dormiente(string argomenti)
    {
        var p = Process.Start(new ProcessStartInfo(Process.GetCurrentProcess().MainModule!.FileName, argomenti.Length > 0 ? argomenti : "--dorme")
        { UseShellExecute = false, CreateNoWindow = true })!;
        Thread.Sleep(500);
        return p;
    }

    static StatoRipristino StatoIn(string cartella, out FileJson json, out Percorsi percorsi, out Diario diario)
    {
        percorsi = new Percorsi(cartella);
        diario = new Diario(percorsi);
        diario.Messaggio += a => Console.WriteLine("       " + a.Testo);
        json = new FileJson(percorsi, diario);
        return new StatoRipristino(json, percorsi, diario);
    }

    // processo figlio: ottimizza davvero e resta aperto finché non viene chiuso di colpo
    static void OttimizzaEResta(string cartella, string programma)
    {
        var stato = StatoIn(cartella, out var json, out var percorsi, out var diario);
        var pc = Pc.Questo();
        var o = new OpzioniProfilo { Power = true, Lower = true, Ram = true, GameMode = true, Dvr = true };
        new Ottimizzatore(pc, stato, diario).Applica(o, new[] { new ProgrammaSfondo(programma, "Altro", "lower") });
        var r = new RegolazioniWindows(pc, json, percorsi, diario);
        r.Accelerazione(true); r.Animazioni(true); r.Trasparenze(true);
        File.WriteAllText(Path.Combine(cartella, "fatto"), "");
        Thread.Sleep(120000);
    }

    // SOLO sulla macchina usa e getta di GitHub: cambia le impostazioni vere di Windows
    static void ProvaOttimizzazioneVera()
    {
        if (Environment.GetEnvironmentVariable("GITHUB_ACTIONS") != "true")
        {
            Prova("questa prova cambia le impostazioni di Windows: gira solo su GitHub", false);
            return;
        }
        var pc = Pc.Questo();
        const string bilanciato = "381b4222-f694-41f0-9685-ff5bb260df2e";
        if (pc.Piano.Elenco().Contains(bilanciato, StringComparer.OrdinalIgnoreCase)) pc.Piano.Attiva(bilanciato);
        pc.Registro.Cancella(@"Software\Microsoft\GameBar", "AutoGameModeEnabled");
        pc.Registro.Scrivi(@"System\GameConfigStore", "GameDVR_Enabled", 1);
        pc.Registro.Cancella(@"Software\Microsoft\Windows\CurrentVersion\GameDVR", "AppCaptureEnabled");
        pc.Parametri.ImpostaMouse(new[] { 6, 10, 1 });
        pc.Parametri.ImpostaAnimazioni(true);

        int? Reg(string chiave, string nome) => pc.Registro.Leggi(chiave, nome, out var x) ? x : -999;
        string Foto() => string.Join(" | ", pc.Piano.Attivo(),
            "gamemode " + Reg(@"Software\Microsoft\GameBar", "AutoGameModeEnabled"),
            "dvr " + Reg(@"System\GameConfigStore", "GameDVR_Enabled"),
            "cattura " + Reg(@"Software\Microsoft\Windows\CurrentVersion\GameDVR", "AppCaptureEnabled"),
            "trasparenze " + Reg(@"Software\Microsoft\Windows\CurrentVersion\Themes\Personalize", "EnableTransparency"),
            "mouse " + string.Join(",", pc.Parametri.Mouse() ?? new int[0]), "animazioni " + pc.Parametri.Animazioni());

        string cartella = Path.Combine(Path.GetTempPath(), "stellar ottimizza " + Guid.NewGuid().ToString("N"));
        Directory.CreateDirectory(cartella);
        string exe = Path.Combine(cartella, "disturbo.exe");
        File.Copy(Process.GetCurrentProcess().MainModule!.FileName, exe);
        using var disturbo = Process.Start(new ProcessStartInfo(exe, "--dorme") { UseShellExecute = false, CreateNoWindow = true })!;
        try
        {
            string prima = Foto();
            Console.WriteLine("  prima:  " + prima);
            using (var figlio = Dormiente($"--ottimizza-e-resta \"{cartella}\" disturbo"))
            {
                var attesa = Stopwatch.StartNew();
                while (!File.Exists(Path.Combine(cartella, "fatto")) && attesa.Elapsed.TotalSeconds < 60) Thread.Sleep(200);
                Prova("ottimizzazione vera terminata", File.Exists(Path.Combine(cartella, "fatto")));
                figlio.Kill();   // chiusura improvvisa
                figlio.WaitForExit(5000);
            }
            string durante = Foto();
            Console.WriteLine("  durante: " + durante);
            disturbo.Refresh();
            Prova("Windows è cambiato davvero", durante.Contains("gamemode 1 ") && durante.Contains("dvr 0 ") && durante.Contains("cattura 0 ")
                && durante.Contains("trasparenze 0 ") && durante.Contains("mouse 0,0,0") && durante.Contains("animazioni False")
                && disturbo.PriorityClass == ProcessPriorityClass.BelowNormal);

            var stato = StatoIn(cartella, out var json, out var percorsi, out var diario);
            Prova("dopo la chiusura improvvisa lo stato è sul disco", stato.Pendente);
            Prova("ripristino riuscito", new Ripristino(Pc.Questo(), stato, diario).Annulla(riapri: false));
            var r = new RegolazioniWindows(Pc.Questo(), json, percorsi, diario);
            r.Accelerazione(false); r.Animazioni(false); r.Trasparenze(false);
            string dopo = Foto();
            Console.WriteLine("  dopo:   " + dopo);
            disturbo.Refresh();
            // le trasparenze: se il valore non c'era, torna a non esserci
            Prova("tutto come prima", dopo == prima && disturbo.PriorityClass == ProcessPriorityClass.Normal && !stato.Pendente);
        }
        finally
        {
            if (!disturbo.HasExited) { disturbo.Kill(); disturbo.WaitForExit(5000); }
            Directory.Delete(cartella, true);
        }
    }
}
