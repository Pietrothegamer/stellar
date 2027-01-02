using System;
using System.Linq;
using D = System.Collections.Generic.Dictionary<string, object?>;

namespace Stellar;

// Accelerazione del mouse, animazioni e trasparenze: restano finché non si spegne l'interruttore.
// Il valore di prima si salva in regolazioni.json prima di cambiarlo; senza (spente dalla 3.6) torna quello di Windows.
public sealed class RegolazioniWindows
{
    readonly Pc pc;
    readonly FileJson json;
    readonly Diario diario;
    readonly string file;

    public RegolazioniWindows(Pc pc, FileJson json, Percorsi percorsi, Diario diario)
    { this.pc = pc; this.json = json; this.diario = diario; file = percorsi.Regolazioni; }

    public bool AccelerazioneSpenta => pc.Parametri.Mouse() is { } m && m[2] == 0;
    public bool AnimazioniRidotte => pc.Parametri.Animazioni() == false;
    public bool TrasparenzeSpente => pc.Registro.Leggi(Chiavi.Temi, Chiavi.Trasparenza, out var v) && v == 0;

    public bool Accelerazione(bool spenta)
    {
        bool ok;
        if (spenta)
        {
            var ora = pc.Parametri.Mouse();
            ok = ora != null && (ora[2] == 0 || Ricorda("mouse", ora.Cast<object?>().ToList()))
                && pc.Parametri.ImpostaMouse(new[] { 0, 0, 0 }) && AccelerazioneSpenta;
        }
        else
        {
            var prima = Json.Elenco(Salvate(), "mouse").Select(x => (int)Json.Numero(x)).ToArray();
            if (prima.Length != 3) prima = new[] { 6, 10, 1 };
            ok = pc.Parametri.ImpostaMouse(prima) && pc.Parametri.Mouse() is { } m && m.SequenceEqual(prima);
            if (ok) Dimentica("mouse");
        }
        return Esito(ok, spenta ? "Accelerazione del mouse disattivata" : "Accelerazione del mouse ripristinata", "Accelerazione del mouse: modifica non riuscita");
    }

    public bool Animazioni(bool ridotte)
    {
        bool ok;
        if (ridotte)
        {
            var ora = pc.Parametri.Animazioni();
            ok = ora != null && (ora == false || Ricorda("anim", true)) && pc.Parametri.ImpostaAnimazioni(false) && AnimazioniRidotte;
        }
        else
        {
            bool prima = Json.Booleano(Salvate(), "anim", true);
            ok = pc.Parametri.ImpostaAnimazioni(prima) && pc.Parametri.Animazioni() == prima;
            if (ok) Dimentica("anim");
        }
        return Esito(ok, ridotte ? "Animazioni di Windows ridotte" : "Animazioni di Windows ripristinate", "Animazioni di Windows: modifica non riuscita");
    }

    public bool Trasparenze(bool spente)
    {
        bool ok;
        if (spente)
        {
            ok = pc.Registro.Leggi(Chiavi.Temi, Chiavi.Trasparenza, out var ora) && (ora == 0 || Ricorda("transparency", Chiavi.Testo(ora)))
                && Chiavi.Imposta(pc.Registro, Chiavi.Temi, Chiavi.Trasparenza, 0);
        }
        else
        {
            ok = Chiavi.Rimetti(pc.Registro, Chiavi.Temi, Chiavi.Trasparenza, Json.Testo(Salvate(), "transparency", "1"));
            if (ok) Dimentica("transparency");
        }
        return Esito(ok, spente ? "Trasparenze di Windows disattivate" : "Trasparenze di Windows ripristinate", "Trasparenze non modificabili");
    }

    D Salvate() => json.Leggi(file) as D ?? Json.Dizionario();

    bool Ricorda(string nome, object valore)
    {
        var d = Salvate();
        d[nome] = valore;
        return json.Scrivi(file, d);
    }

    void Dimentica(string nome)
    {
        var d = Salvate();
        if (d.Remove(nome)) json.Scrivi(file, d);
    }

    bool Esito(bool ok, string fatto, string fallito)
    {
        diario.Evento(ok ? fatto : fallito, ok ? Livello.Ok : Livello.Errore);
        return ok;
    }
}
