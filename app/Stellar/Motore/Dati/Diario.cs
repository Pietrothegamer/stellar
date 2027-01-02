using System;
using System.IO;
using System.Text;

namespace Stellar;

public enum Livello { Info, Ok, Azione, Attenzione, Errore }

public sealed class Avviso
{
    public Avviso(string testo, Livello livello) { Testo = testo; Livello = livello; Ora = DateTime.Now; }
    public string Testo { get; }
    public Livello Livello { get; }
    public DateTime Ora { get; }
}

// Registro (stellar.log) e avvisi per la finestra. L'evento può arrivare da un thread in secondo piano.
public sealed class Diario
{
    readonly Percorsi percorsi;
    readonly object blocco = new object();

    public Diario(Percorsi percorsi) { this.percorsi = percorsi; }

    public event Action<Avviso>? Messaggio;

    // solo nel file
    public void Registra(string testo, Livello livello = Livello.Info)
    {
        try
        {
            lock (blocco)
            {
                Directory.CreateDirectory(percorsi.Dati);
                var f = new FileInfo(percorsi.Registro);
                if (f.Exists && f.Length > 1024 * 1024)
                {
                    File.Delete(percorsi.Registro + ".old");
                    File.Move(percorsi.Registro, percorsi.Registro + ".old");
                }
                File.AppendAllText(percorsi.Registro, $"{DateTime.Now:yyyy-MM-dd HH:mm:ss} [{Sigla(livello)}] {testo}\r\n", Encoding.UTF8);
            }
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException) { }   // un registro non scrivibile non ferma il programma
    }

    // nel file e alla finestra
    public void Evento(string testo, Livello livello = Livello.Info)
    {
        Registra(testo, livello);
        Messaggio?.Invoke(new Avviso(testo, livello));
    }

    static string Sigla(Livello l) => l switch
    {
        Livello.Ok => "OK",
        Livello.Azione => "ACT",
        Livello.Attenzione => "WARN",
        Livello.Errore => "ERR",
        _ => "INFO",
    };
}
