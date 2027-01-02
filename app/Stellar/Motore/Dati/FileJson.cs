using System;
using System.IO;
using System.Linq;
using System.Text;

namespace Stellar;

// JSON sicuro: si scrive in un file provvisorio e si tiene la copia .bak. In lettura: file, .bak, copie giornaliere.
public sealed class FileJson
{
    readonly Percorsi percorsi;
    readonly Diario diario;

    public FileJson(Percorsi percorsi, Diario diario) { this.percorsi = percorsi; this.diario = diario; }

    public object? Leggi(string file)
    {
        bool rovinato = false;
        foreach (string p in new[] { file, file + ".bak" })
        {
            if (!File.Exists(p)) continue;
            rovinato = true;
            if (!Prova(p, out var valore)) continue;
            if (p != file) diario.Evento("File danneggiato, recuperato dalla copia: " + Path.GetFileName(file), Livello.Attenzione);
            return valore;
        }
        // ultima possibilità: le copie giornaliere (solo per i file dei dati, e solo se il file c'era ma è rovinato)
        if (!rovinato || !string.Equals(Path.GetDirectoryName(file), percorsi.Dati, StringComparison.OrdinalIgnoreCase) || !Directory.Exists(percorsi.Recupero)) return null;
        foreach (string giorno in Directory.GetDirectories(percorsi.Recupero).OrderByDescending(Path.GetFileName))
        {
            string f = Path.Combine(giorno, Path.GetFileName(file));
            if (!File.Exists(f) || !Prova(f, out var valore) || valore == null) continue;
            diario.Evento($"File danneggiato, recuperato dalla copia del {Path.GetFileName(giorno)}: {Path.GetFileName(file)}", Livello.Attenzione);
            return valore;
        }
        return null;
    }

    public bool Scrivi(string file, object? valore)
    {
        try
        {
            Directory.CreateDirectory(Path.GetDirectoryName(file)!);
            string provvisorio = file + ".tmp";
            // fino sul disco, non solo nella memoria di Windows: serve se il PC si spegne di colpo
            var byteDaScrivere = new UTF8Encoding(false).GetBytes(Json.Scrivi(valore));
            using (var f = new FileStream(provvisorio, FileMode.Create, FileAccess.Write))
            {
                f.Write(byteDaScrivere, 0, byteDaScrivere.Length);
                f.Flush(true);
            }
            Json.Leggi(File.ReadAllText(provvisorio, Encoding.UTF8));   // controllo che si rilegga
            if (File.Exists(file))
            {
                File.Copy(file, file + ".bak", true);
                File.Replace(provvisorio, file, null);
            }
            else File.Move(provvisorio, file);
            return true;
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException or ArgumentException or InvalidOperationException)
        {
            diario.Registra($"Salvataggio non riuscito: {file} ({e.Message})", Livello.Errore);
            return false;
        }
    }

    // false se il file è vuoto o non si legge
    bool Prova(string file, out object? valore)
    {
        valore = null;
        try
        {
            string testo = File.ReadAllText(file, Encoding.UTF8);
            if (testo.Trim().Length == 0) return false;
            valore = Json.Leggi(testo);
            return true;
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException or ArgumentException or InvalidOperationException)
        {
            diario.Registra($"File non leggibile: {file} ({e.Message})", Livello.Attenzione);
            return false;
        }
    }
}
