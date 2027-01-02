using System;
using System.Collections.Generic;
using System.Linq;
using D = System.Collections.Generic.Dictionary<string, object?>;

namespace Stellar;

// Rimette tutto come prima: fine partita, chiusura di Stellar o recupero dopo un arresto improvviso.
// Quello che non riesce resta in state.json per il tentativo dopo. La partita segnata nello stato si conserva.
public sealed class Ripristino
{
    readonly Pc pc;
    readonly StatoRipristino stato;
    readonly Diario diario;

    public Ripristino(Pc pc, StatoRipristino stato, Diario diario) { this.pc = pc; this.stato = stato; this.diario = diario; }

    // true se non resta niente da rimettere a posto
    public bool Annulla(bool riapri)
    {
        var doc = stato.Leggi();
        if (doc == null)
        {
            stato.MettiDaParte();
            diario.Evento("I dati per il ripristino sono rovinati: controlla piano energetico, Modalità Gioco e Game Bar", Livello.Errore);
            return false;
        }
        if (!doc.TryGetValue("restore", out var v) || v is not D r) return true;

        Piano(r);
        ModalitaGioco(r);
        GameBar(r);
        if (Priorita(r, "lowered") > 0) diario.Evento("Priorità dei programmi rallentati ripristinata", Livello.Ok);
        int automatici = Priorita(r, "smart");
        if (automatici > 0) diario.Evento($"Priorità normale di nuovo per {automatici} processi rallentati durante il gioco", Livello.Ok);
        if (riapri) Riapri(r);
        r.Remove("closed");

        bool salvato = stato.Salva(doc);
        return salvato && !stato.Pendente;
    }

    void Piano(D r)
    {
        string prima = Json.Testo(r, "plan");
        if (prima.Length == 0) return;
        var elenco = pc.Piano.Elenco();
        if (elenco.Count > 0 && !elenco.Contains(prima, StringComparer.OrdinalIgnoreCase))
        {
            diario.Evento("Il piano energetico di prima non esiste più: resta quello attuale", Livello.Attenzione);
            r.Remove("plan");
        }
        else if (pc.Piano.Attiva(prima) && string.Equals(pc.Piano.Attivo(), prima, StringComparison.OrdinalIgnoreCase))
        {
            diario.Evento("Piano energetico ripristinato", Livello.Ok);
            r.Remove("plan");
        }
        else diario.Evento("Piano energetico: ripristino non riuscito, controlla in Opzioni risparmio energia", Livello.Errore);
    }

    void ModalitaGioco(D r)
    {
        string prima = Json.Testo(r, "gamemode");
        if (prima.Length == 0 || prima == "skip") return;
        if (Chiavi.Rimetti(pc.Registro, Chiavi.GameBar, Chiavi.ModalitaGioco, prima)) r.Remove("gamemode");
        else diario.Evento("Modalità Gioco: ripristino non riuscito", Livello.Errore);
    }

    void GameBar(D r)
    {
        if (!r.TryGetValue("dvr", out var v) || v is not D o) return;
        bool a = Chiavi.Rimetti(pc.Registro, Chiavi.GameConfig, Chiavi.Registrazione, Json.Testo(o, "g", Chiavi.Assente));
        bool b = Chiavi.Rimetti(pc.Registro, Chiavi.GameDvr, Chiavi.Cattura, Json.Testo(o, "a", Chiavi.Assente));
        if (a && b) { r.Remove("dvr"); diario.Evento("Registrazione Game Bar ripristinata", Livello.Ok); }
        else diario.Evento("Game Bar: ripristino non riuscito", Livello.Errore);
    }

    // solo al processo giusto: stesso numero, nome e ora di avvio
    int Priorita(D r, string voce)
    {
        var restano = new List<object?>();
        int fatti = 0;
        foreach (var e in Json.Elenco(r, voce).OfType<D>())
        {
            var p = pc.Processi.Trova((int)Json.Numero(e, "id"));
            if (p == null || !p.Nome.Equals(Json.Testo(e, "name"), StringComparison.OrdinalIgnoreCase) || p.Avvio.ToString() != Json.Testo(e, "start")) continue;
            string prima = Json.Testo(e, "prio");
            if (pc.Processi.Priorita(p.Id) == prima) continue;
            if (pc.Processi.ImpostaPriorita(p.Id, prima) && pc.Processi.Priorita(p.Id) == prima) fatti++;
            else restano.Add(e);
        }
        if (restano.Count > 0) r[voce] = restano; else r.Remove(voce);
        return fatti;
    }

    void Riapri(D r)
    {
        foreach (var c in Json.Elenco(r, "closed").OfType<D>())
        {
            string nome = Json.Testo(c, "name"), percorso = Json.Testo(c, "path");
            if (percorso.Length == 0 || !pc.Processi.Esiste(percorso) || pc.Processi.PerNome(nome).Count > 0) continue;
            bool oneDrive = nome.Equals("OneDrive", StringComparison.OrdinalIgnoreCase);
            if (pc.Processi.Avvia(percorso, oneDrive ? "/background" : "", !oneDrive)) diario.Evento(nome + " riaperto", Livello.Ok);
            else diario.Evento(nome + ": non riesco a riaprirlo", Livello.Attenzione);
        }
    }
}
