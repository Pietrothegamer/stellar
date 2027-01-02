using System;
using System.Collections.Generic;
using System.Linq;
using Stellar;

// Un PC tutto in memoria: le prove dell'ottimizzazione non toccano niente di vero.
sealed class Crollo : Exception { }

sealed class Finto : IProcessi
{
    public int AMorte = int.MaxValue;        // a quale modifica il programma "si chiude di colpo"
    public bool PrimaDiCambiare;             // crollo prima o dopo la modifica
    public int Modifiche;
    public Action<string>? PrimaDi;          // chiamata con il nome della modifica, prima di farla
    public void Cambia(string cosa, Action fai)
    {
        PrimaDi?.Invoke(cosa);
        bool ora = ++Modifiche == AMorte;
        if (ora && PrimaDiCambiare) throw new Crollo();
        fai();
        if (ora) throw new Crollo();
    }

    public readonly PianoFinto Piano;
    public readonly RegistroUtenteFinto Registro;
    public readonly ParametriFinti Parametri;
    public Finto() { Piano = new PianoFinto(this); Registro = new RegistroUtenteFinto(this); Parametri = new ParametriFinti(this); }
    public Pc Pc => new Pc(Piano, Registro, this, Parametri);

    public sealed class P { public int Id; public string Nome = ""; public string? Percorso; public long Avvio; public string Priorita = "Normal"; public long Memoria = 100L << 20; }
    public readonly List<P> Aperti = new List<P>();
    public readonly List<string> Avviati = new List<string>(), Chiesti = new List<string>(), Svuotati = new List<string>();
    public readonly HashSet<string> Ostinati = new HashSet<string>(StringComparer.OrdinalIgnoreCase);   // non si chiudono con la X
    public readonly HashSet<string> Blindati = new HashSet<string>(StringComparer.OrdinalIgnoreCase);   // Windows nega tutto
    int prossimo = 100;
    public P Apri(string nome, string priorita = "Normal")
    {
        var p = new P { Id = ++prossimo, Nome = nome, Percorso = $@"C:\finto\{nome}.exe", Avvio = prossimo * 1000L, Priorita = priorita };
        Aperti.Add(p);
        return p;
    }

    static ProcessoAperto Copia(P p) => new ProcessoAperto(p.Id, p.Nome, p.Percorso, p.Avvio);
    public IReadOnlyList<ProcessoAperto> Tutti() => Aperti.Select(Copia).ToList();
    public IReadOnlyList<ProcessoAperto> PerNome(string nome) => Aperti.Where(p => p.Nome.Equals(nome, StringComparison.OrdinalIgnoreCase)).Select(Copia).ToList();
    public ProcessoAperto? Trova(int id) => Aperti.Where(p => p.Id == id).Select(Copia).FirstOrDefault();
    public void ChiediChiusura(ProcessoAperto x)
    {
        Chiesti.Add(x.Nome);
        if (!Ostinati.Contains(x.Nome) && !Blindati.Contains(x.Nome)) Cambia("chiudi", () => Aperti.RemoveAll(p => p.Id == x.Id));
    }
    public bool Attendi(string nome, int millisecondi) => PerNome(nome).Count == 0;
    public bool Termina(ProcessoAperto x)
    {
        if (Blindati.Contains(x.Nome)) return false;
        Cambia("termina", () => Aperti.RemoveAll(p => p.Id == x.Id));
        return true;
    }
    public string? Priorita(int id) => Aperti.FirstOrDefault(p => p.Id == id)?.Priorita;
    public bool ImpostaPriorita(int id, string priorita)
    {
        var p = Aperti.FirstOrDefault(a => a.Id == id);
        if (p == null || Blindati.Contains(p.Nome)) return false;
        Cambia("priorità", () => p.Priorita = priorita);
        return true;
    }
    public bool Esiste(string percorso) => true;
    public bool Avvia(string percorso, string argomenti, bool ridotto)
    {
        Avviati.Add((percorso + " " + argomenti).Trim());
        Apri(System.IO.Path.GetFileNameWithoutExtension(percorso));
        return true;
    }
    public long MemoriaUsata(int id) => Aperti.FirstOrDefault(p => p.Id == id)?.Memoria ?? 0;
    public bool SvuotaMemoria(int id) { Svuotati.Add(Aperti.First(p => p.Id == id).Nome); return true; }
    public void Pausa(int millisecondi) { }
}

sealed class PianoFinto : IPianoEnergetico
{
    public const string Bilanciato = "381b4222-f694-41f0-9685-ff5bb260df2e";
    readonly Finto pc;
    public PianoFinto(Finto pc) { this.pc = pc; }
    public string? Corrente = Bilanciato;
    public List<string> Piani = new List<string> { Bilanciato, Ottimizzatore.PianoElevate };
    public bool Negato, SenzaDuplicati;
    public string? Attivo() => Corrente;
    public IReadOnlyList<string> Elenco() => Piani.ToList();
    public string? Duplica(string modello)
    {
        if (SenzaDuplicati) return null;
        string id = "11111111-2222-3333-4444-555555555555";
        Piani.Add(id);
        return id;
    }
    public bool Attiva(string id)
    {
        if (Negato || !Piani.Contains(id)) return false;
        pc.Cambia("piano", () => Corrente = id);
        return true;
    }
}

sealed class RegistroUtenteFinto : IRegistroUtente
{
    readonly Finto pc;
    public RegistroUtenteFinto(Finto pc) { this.pc = pc; }
    public readonly Dictionary<string, int> Valori = new Dictionary<string, int>(StringComparer.OrdinalIgnoreCase);
    public readonly HashSet<string> Negati = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
    public bool Leggi(string chiave, string nome, out int? valore)
    {
        valore = Valori.TryGetValue(nome, out int v) ? v : (int?)null;
        return true;
    }
    public bool Scrivi(string chiave, string nome, int valore)
    {
        if (Negati.Contains(nome)) return false;
        pc.Cambia("registro " + nome, () => Valori[nome] = valore);
        return true;
    }
    public bool Cancella(string chiave, string nome)
    {
        if (Negati.Contains(nome)) return false;
        pc.Cambia("cancella " + nome, () => Valori.Remove(nome));
        return true;
    }
}

sealed class ParametriFinti : IParametriWindows
{
    readonly Finto pc;
    public ParametriFinti(Finto pc) { this.pc = pc; }
    public int[] ValoriMouse = { 4, 12, 1 };
    public bool Animate = true;
    public int[]? Mouse() => (int[])ValoriMouse.Clone();
    public bool ImpostaMouse(int[] v) { pc.Cambia("mouse", () => ValoriMouse = (int[])v.Clone()); return true; }
    public bool? Animazioni() => Animate;
    public bool ImpostaAnimazioni(bool attive) { pc.Cambia("animazioni", () => Animate = attive); return true; }
}
