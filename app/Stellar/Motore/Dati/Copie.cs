using System;
using System.IO;
using System.Linq;
using System.Net.Sockets;
using System.Text;
using System.Text.RegularExpressions;

namespace Stellar;

public sealed class EsitoCopia
{
    internal EsitoCopia(bool riuscito, bool serverSpento, string errore, string cartella, int file)
    { Riuscito = riuscito; ServerSpento = serverSpento; Errore = errore; Cartella = cartella; File = file; }
    public bool Riuscito { get; }
    public bool ServerSpento { get; }
    public string Errore { get; }
    public string Cartella { get; }
    public int File { get; }
}

// Copie dei dati: una al giorno sul PC, e il backup in una cartella scelta (anche di rete)
public sealed class Copie
{
    readonly Percorsi percorsi;
    readonly Diario diario;

    public Copie(Percorsi percorsi, Diario diario) { this.percorsi = percorsi; this.diario = diario; }

    public static string NomePc()
    {
        string n = Regex.Replace(Environment.MachineName, @"[^A-Za-z0-9_\-]", "_");
        return n.Length > 0 ? n : "PC";
    }

    // Solo i file che si rileggono bene; restano le ultime 5. false se non c'è niente da fare.
    public bool Giornaliera(DateTime? oggi = null)
    {
        string giorno = Path.Combine(percorsi.Recupero, (oggi ?? DateTime.Now).ToString("yyyy-MM-dd"));
        if (Directory.Exists(giorno)) return false;
        string provvisoria = giorno + ".tmp";
        try
        {
            if (Directory.Exists(provvisoria)) Directory.Delete(provvisoria, true);
            Directory.CreateDirectory(provvisoria);
            int n = 0;
            foreach (string f in FileDati())
            {
                try
                {
                    string testo = File.ReadAllText(f, Encoding.UTF8);
                    if (testo.Trim().Length == 0) continue;
                    Json.Leggi(testo);
                    File.Copy(f, Path.Combine(provvisoria, Path.GetFileName(f)), true);
                    n++;
                }
                catch (Exception e) when (Prevista(e)) { diario.Registra($"Copia giornaliera: salto {Path.GetFileName(f)} ({e.Message})", Livello.Attenzione); }
            }
            if (n == 0) { Directory.Delete(provvisoria, true); return false; }
            Directory.Move(provvisoria, giorno);
            Sfoltisci(percorsi.Recupero, @"^\d{4}-\d{2}-\d{2}$", 5);
            return true;
        }
        catch (Exception e) when (Prevista(e))
        {
            diario.Registra("Copia giornaliera non riuscita: " + e.Message, Livello.Attenzione);
            return false;
        }
    }

    // <cartella>\<nome del PC>\Stellar_<data>. Il nome definitivo arriva solo quando la copia è completa e riletta.
    public EsitoCopia Automatica(string cartella, string versione, int tieni)
    {
        if (!ServerRisponde(cartella, 1500)) return new EsitoCopia(false, true, "il server non risponde", "", 0);
        string provvisoria = "";
        try
        {
            string radice = Path.Combine(cartella, NomePc());
            string nome = "Stellar_" + DateTime.Now.ToString("yyyyMMdd_HHmmss");
            provvisoria = Path.Combine(radice, "in_corso_" + nome);
            Directory.CreateDirectory(provvisoria);
            int n = 0;
            foreach (string f in FileDati())
            {
                string copia = Path.Combine(provvisoria, Path.GetFileName(f));
                File.Copy(f, copia, true);
                Json.Leggi(File.ReadAllText(copia, Encoding.UTF8));
                n++;
            }
            if (!File.Exists(Path.Combine(provvisoria, "settings.json"))) throw new IOException("manca settings.json");
            File.WriteAllText(Path.Combine(provvisoria, "versione.txt"), versione);
            string finale = Path.Combine(radice, nome);
            Directory.Move(provvisoria, finale);
            Sfoltisci(radice, @"^Stellar_\d{8}_\d{6}$", tieni);
            return new EsitoCopia(true, false, "", finale, n);
        }
        catch (Exception e) when (Prevista(e))
        {
            try { if (Directory.Exists(provvisoria)) Directory.Delete(provvisoria, true); }
            catch (Exception x) when (Prevista(x)) { }
            return new EsitoCopia(false, false, e.Message, "", 0);
        }
    }

    // i file dei dati: state.json e regolazioni.json no, descrivono solo questo PC
    string[] FileDati() => Directory.Exists(percorsi.Dati)
        ? Directory.GetFiles(percorsi.Dati, "*.json").Where(f => Path.GetExtension(f).Equals(".json", StringComparison.OrdinalIgnoreCase)
            && !Path.GetFileName(f).Equals("state.json", StringComparison.OrdinalIgnoreCase)
            && !Path.GetFileName(f).Equals("regolazioni.json", StringComparison.OrdinalIgnoreCase)).ToArray()
        : new string[0];

    static void Sfoltisci(string radice, string modello, int tieni)
    {
        foreach (string vecchia in Directory.GetDirectories(radice).Where(d => Regex.IsMatch(Path.GetFileName(d), modello)).OrderByDescending(Path.GetFileName).Skip(tieni))
        {
            try { Directory.Delete(vecchia, true); }
            catch (Exception e) when (Prevista(e)) { }
        }
    }

    // Su un server spento Windows può restare bloccato 20 secondi: prima si controlla se risponde
    static bool ServerRisponde(string percorso, int millisecondi)
    {
        var m = Regex.Match(percorso, @"^\\\\([^\\]+)\\");
        if (!m.Success) return true;
        using var c = new TcpClient();
        try
        {
            var attesa = c.BeginConnect(m.Groups[1].Value, 445, null, null);
            if (!attesa.AsyncWaitHandle.WaitOne(millisecondi)) return false;
            c.EndConnect(attesa);
            return true;
        }
        catch (SocketException) { return false; }
    }

    static bool Prevista(Exception e) => e is IOException or UnauthorizedAccessException or ArgumentException or InvalidOperationException or NotSupportedException;
}
