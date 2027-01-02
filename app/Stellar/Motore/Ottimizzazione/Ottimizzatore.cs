using System;
using System.Collections.Generic;
using System.Linq;

namespace Stellar;

public sealed class EsitoOttimizzazione
{
    public int Riuscite { get; internal set; }
    public int Fallite { get; internal set; }
    public string? PianoPrestazioni { get; internal set; }   // da ricordare in Impostazioni.PianoPrestazioni
}

// Applica le ottimizzazioni scelte. Regola: prima si scrive in state.json com'era, poi si cambia;
// se non si riesce a scrivere, non si cambia. Si conta solo quello che è successo davvero.
// Va chiamato in secondo piano e mai insieme a Ripristino.
public sealed class Ottimizzatore
{
    public const string PianoElevate = "8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c";    // Prestazioni elevate
    public const string PianoOttimali = "e9a42b02-d5df-448d-aa00-03f14749eb61";   // Prestazioni ottimali
    const long MinimoRam = 50L << 20;

    readonly Pc pc;
    readonly StatoRipristino stato;
    readonly Diario diario;

    public Ottimizzatore(Pc pc, StatoRipristino stato, Diario diario) { this.pc = pc; this.stato = stato; this.diario = diario; }

    public EsitoOttimizzazione Applica(OpzioniProfilo opzioni, IReadOnlyList<ProgrammaSfondo> programmi,
        string processoGioco = "", string pianoPreferito = "", Action<int, int, string>? avanzamento = null)
    {
        var esito = new EsitoOttimizzazione();
        bool Intoccabile(string nome) => Protetti.Contiene(nome) || Protetti.AntiCheat(nome) || nome.Equals(processoGioco, StringComparison.OrdinalIgnoreCase);
        int conProgrammi = opzioni.Close || opzioni.Lower ? programmi.Count : 0;
        int totale = new[] { opzioni.Power, opzioni.GameMode, opzioni.Dvr, opzioni.Ram }.Count(x => x) + conProgrammi;
        int fatti = 0;
        void Passo(string testo) => avanzamento?.Invoke(fatti++, totale, testo);

        if (opzioni.Power) { Passo("Piano energetico"); Piano(esito, pianoPreferito); }
        if (opzioni.GameMode) { Passo("Modalità Gioco di Windows"); ModalitaGioco(esito); }
        if (opzioni.Dvr) { Passo("Registrazione della Game Bar"); GameBar(esito); }
        for (int i = 0; i < conProgrammi; i++)
        {
            var p = programmi[i];
            string nome = p.Nome.EndsWith(".exe", StringComparison.OrdinalIgnoreCase) ? p.Nome.Substring(0, p.Nome.Length - 4) : p.Nome;
            Passo("Programmi in background: " + nome);
            if (nome.Length == 0) continue;
            if (Intoccabile(nome)) { diario.Evento($"{nome} è protetto: non lo tocco", Livello.Attenzione); continue; }
            var aperti = pc.Processi.PerNome(nome);
            if (aperti.Count == 0) continue;
            if (p.Azione == "close" && opzioni.Close) Chiudi(esito, nome, aperti);
            else if (p.Azione == "kill" && opzioni.Close) Termina(esito, nome, aperti);
            else if (p.Azione == "lower" && opzioni.Lower) Rallenta(esito, nome, aperti);
        }
        if (opzioni.Ram)
        {
            Passo("Memoria RAM");
            pc.Processi.Pausa(800);
            int n = pc.Processi.Tutti().Count(x => !Intoccabile(x.Nome) && pc.Processi.MemoriaUsata(x.Id) >= MinimoRam && pc.Processi.SvuotaMemoria(x.Id));
            Riuscita(esito, $"RAM alleggerita su {n} programmi");
        }
        avanzamento?.Invoke(totale, totale, "");
        return esito;
    }

    void Riuscita(EsitoOttimizzazione e, string testo) { diario.Evento(testo, Livello.Ok); e.Riuscite++; }
    void Fallita(EsitoOttimizzazione e, string testo, Livello livello = Livello.Errore) { diario.Evento(testo, livello); e.Fallite++; }
    void NonSalvato(EsitoOttimizzazione e, string cosa) => Fallita(e, cosa + ": non riesco a salvare com'era prima, quindi non cambio niente");

    // un piano "prestazioni" che esiste davvero (molti portatili hanno solo "Bilanciato"); se manca lo crea una volta
    string? TrovaPiano(string preferito)
    {
        var elenco = pc.Piano.Elenco();
        foreach (string id in new[] { preferito, PianoOttimali, PianoElevate })
            if (id.Length > 0 && elenco.Contains(id, StringComparer.OrdinalIgnoreCase)) return id;
        foreach (string modello in new[] { PianoElevate, PianoOttimali })
            if (pc.Piano.Duplica(modello) is { } nuovo && pc.Piano.Elenco().Contains(nuovo, StringComparer.OrdinalIgnoreCase)) return nuovo;
        return null;
    }

    void Piano(EsitoOttimizzazione e, string preferito)
    {
        diario.Evento("Piano energetico: cerco Prestazioni elevate", Livello.Azione);
        string? prima = pc.Piano.Attivo(), nuovo = TrovaPiano(preferito);
        if (nuovo == null) { Fallita(e, "Piano energetico: questo PC non ha un piano Prestazioni elevate, resta quello attuale", Livello.Attenzione); return; }
        e.PianoPrestazioni = nuovo;
        if (string.Equals(prima, nuovo, StringComparison.OrdinalIgnoreCase)) { Riuscita(e, "Piano energetico: già su Prestazioni elevate"); return; }
        if (prima == null) { Fallita(e, "Piano energetico: non leggo quello attuale, non lo cambio"); return; }
        var segno = stato.SegnaPiano(prima);
        if (segno == Segno.Fallito) { NonSalvato(e, "Piano energetico"); return; }
        if (pc.Piano.Attiva(nuovo) && string.Equals(pc.Piano.Attivo(), nuovo, StringComparison.OrdinalIgnoreCase)) { Riuscita(e, "Piano energetico: Prestazioni elevate attivo"); return; }
        if (segno == Segno.Nuovo && pc.Piano.Attivo() == prima) stato.TogliPiano();
        Fallita(e, "Piano energetico: Windows non ha permesso il cambio");
    }

    void ModalitaGioco(EsitoOttimizzazione e)
    {
        const string no = "Modalità Gioco: impostazione non modificabile";
        if (!pc.Registro.Leggi(Chiavi.GameBar, Chiavi.ModalitaGioco, out var prima)) { Fallita(e, no); return; }
        var segno = stato.SegnaModalitaGioco(Chiavi.Testo(prima));
        if (segno == Segno.Fallito) { NonSalvato(e, "Modalità Gioco"); return; }
        if (Chiavi.Imposta(pc.Registro, Chiavi.GameBar, Chiavi.ModalitaGioco, 1)) { Riuscita(e, "Modalità Gioco di Windows attivata"); return; }
        if (segno == Segno.Nuovo && Invariato(Chiavi.GameBar, Chiavi.ModalitaGioco, prima)) stato.TogliModalitaGioco();
        Fallita(e, no);
    }

    bool Invariato(string chiave, string nome, int? prima) => pc.Registro.Leggi(chiave, nome, out var ora) && ora == prima;

    void GameBar(EsitoOttimizzazione e)
    {
        const string no = "Game Bar: impostazione non modificabile";
        if (!pc.Registro.Leggi(Chiavi.GameConfig, Chiavi.Registrazione, out var dvr) || !pc.Registro.Leggi(Chiavi.GameDvr, Chiavi.Cattura, out var cattura)) { Fallita(e, no); return; }
        var segno = stato.SegnaGameBar(Chiavi.Testo(dvr), Chiavi.Testo(cattura));
        if (segno == Segno.Fallito) { NonSalvato(e, "Game Bar"); return; }
        bool a = Chiavi.Imposta(pc.Registro, Chiavi.GameConfig, Chiavi.Registrazione, 0);
        bool b = Chiavi.Imposta(pc.Registro, Chiavi.GameDvr, Chiavi.Cattura, 0);
        if (a && b) { Riuscita(e, "Registrazione Game Bar sospesa durante il gioco"); return; }
        if (segno == Segno.Nuovo && Invariato(Chiavi.GameConfig, Chiavi.Registrazione, dvr) && Invariato(Chiavi.GameDvr, Chiavi.Cattura, cattura)) stato.TogliGameBar();
        Fallita(e, no);
    }

    // chiude come con la X: se non si chiude da solo non lo forza
    void Chiudi(EsitoOttimizzazione e, string nome, IReadOnlyList<ProcessoAperto> aperti)
    {
        string? percorso = aperti.Select(x => x.Percorso).FirstOrDefault(x => x != null);
        if (stato.SegnaChiuso(nome, percorso) == Segno.Fallito) { NonSalvato(e, nome); return; }
        bool chiuso;
        if (nome.Equals("OneDrive", StringComparison.OrdinalIgnoreCase) && percorso != null)
        {
            pc.Processi.Avvia(percorso, "/shutdown", true);
            chiuso = pc.Processi.Attendi(nome, 6000);   // OneDrive finisce prima la sincronizzazione
        }
        else
        {
            foreach (var p in aperti) pc.Processi.ChiediChiusura(p);
            chiuso = pc.Processi.Attendi(nome, 3000);
        }
        if (chiuso) Riuscita(e, nome + " chiuso");
        // può chiudersi più tardi: resta segnato, a fine partita si riapre solo se non è in esecuzione
        else Fallita(e, nome + " non si è ancora chiuso: non lo forzo (nessun dato perso)", Livello.Attenzione);
    }

    void Termina(EsitoOttimizzazione e, string nome, IReadOnlyList<ProcessoAperto> aperti)
    {
        var segno = stato.SegnaChiuso(nome, aperti.Select(x => x.Percorso).FirstOrDefault(x => x != null));
        if (segno == Segno.Fallito) { NonSalvato(e, nome); return; }
        int terminati = aperti.Count(pc.Processi.Termina);
        pc.Processi.Pausa(400);
        if (pc.Processi.PerNome(nome).Count == 0) { Riuscita(e, nome + " chiuso (forzato)"); return; }
        if (segno == Segno.Nuovo && terminati == 0) stato.TogliChiuso(nome);
        Fallita(e, nome + ": chiusura non permessa");
    }

    void Rallenta(EsitoOttimizzazione e, string nome, IReadOnlyList<ProcessoAperto> aperti)
    {
        int fatti = 0;
        foreach (var p in aperti)
        {
            string? prima = pc.Processi.Priorita(p.Id);
            if (prima is "BelowNormal" or "Idle") { fatti++; continue; }
            // senza l'ora di avvio dopo non si saprebbe riconoscerlo: non si tocca
            if (prima is not ("Normal" or "AboveNormal") || p.Avvio == 0) continue;
            var segno = stato.SegnaRallentato(p.Id, p.Nome, prima, p.Avvio);
            if (segno == Segno.Fallito) continue;
            if (pc.Processi.ImpostaPriorita(p.Id, "BelowNormal") && pc.Processi.Priorita(p.Id) == "BelowNormal") fatti++;
            else if (segno == Segno.Nuovo && pc.Processi.Priorita(p.Id) == prima) stato.TogliRallentato(p.Id);
        }
        if (fatti > 0) Riuscita(e, nome + " rallentato (priorità bassa)");
        else Fallita(e, nome + ": priorità non modificabile", Livello.Attenzione);
    }
}
