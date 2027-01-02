using System.Collections.Generic;

namespace Stellar;

// Quello che l'ottimizzazione legge e cambia sul PC. Nelle prove si passano versioni finte.
public interface IPianoEnergetico
{
    string? Attivo();                    // null se non si legge
    IReadOnlyList<string> Elenco();
    string? Duplica(string modello);     // null se Windows non lo permette
    bool Attiva(string id);
}

// Valori numerici (DWORD) del registro dell'utente
public interface IRegistroUtente
{
    // false se il valore non si legge o non è un numero; valore null = non c'è
    bool Leggi(string chiave, string nome, out int? valore);
    bool Scrivi(string chiave, string nome, int valore);
    bool Cancella(string chiave, string nome);
}

public sealed class ProcessoAperto
{
    public ProcessoAperto(int id, string nome, string? percorso, long avvio) { Id = id; Nome = nome; Percorso = percorso; Avvio = avvio; }
    public int Id { get; }
    public string Nome { get; }          // senza ".exe"
    public string? Percorso { get; }
    public long Avvio { get; }           // ora di avvio UTC in tick, 0 se non si legge
}

// Le priorità hanno i nomi di ProcessPriorityClass: "Normal", "BelowNormal", "AboveNormal", "Idle"...
public interface IProcessi
{
    IReadOnlyList<ProcessoAperto> Tutti();
    IReadOnlyList<ProcessoAperto> PerNome(string nome);
    ProcessoAperto? Trova(int id);
    void ChiediChiusura(ProcessoAperto p);                   // come premere la X
    bool Attendi(string nome, int millisecondi);             // true se non ne resta nessuno
    bool Termina(ProcessoAperto p);
    string? Priorita(int id);
    bool ImpostaPriorita(int id, string priorita);
    bool Esiste(string percorso);
    bool Avvia(string percorso, string argomenti, bool ridotto);
    long MemoriaUsata(int id);
    bool SvuotaMemoria(int id);
    void Pausa(int millisecondi);
}

public interface IParametriWindows
{
    int[]? Mouse();                      // soglia 1, soglia 2, accelerazione
    bool ImpostaMouse(int[] valori);
    bool? Animazioni();
    bool ImpostaAnimazioni(bool attive);
}

public sealed partial class Pc
{
    public Pc(IPianoEnergetico piano, IRegistroUtente registro, IProcessi processi, IParametriWindows parametri)
    { Piano = piano; Registro = registro; Processi = processi; Parametri = parametri; }

    public IPianoEnergetico Piano { get; }
    public IRegistroUtente Registro { get; }
    public IProcessi Processi { get; }
    public IParametriWindows Parametri { get; }
}
