using System;
using System.IO;
using System.Net;
using System.Text;

namespace Stellar;

public interface IRete
{
    // null se la richiesta non riesce
    string? Testo(string indirizzo, int secondi);
    // scarica in un file; false se non riesce
    bool Scarica(string indirizzo, string file, int secondi);
}

public sealed class ReteWeb : IRete
{
    public string? Testo(string indirizzo, int secondi)
    {
        using var memoria = new MemoryStream();
        return Leggi(indirizzo, secondi, memoria) ? Encoding.UTF8.GetString(memoria.ToArray()) : null;
    }

    public bool Scarica(string indirizzo, string file, int secondi)
    {
        try
        {
            using var f = File.Create(file);
            return Leggi(indirizzo, secondi, f);
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException) { return false; }
    }

    // solo https
    static bool Leggi(string indirizzo, int secondi, Stream destinazione)
    {
        if (!Uri.TryCreate(indirizzo, UriKind.Absolute, out var u) || u.Scheme != Uri.UriSchemeHttps) return false;
        try
        {
            var richiesta = (HttpWebRequest)WebRequest.Create(u);
            richiesta.Timeout = richiesta.ReadWriteTimeout = secondi * 1000;
            richiesta.UserAgent = "StellarLauncher";
            using var risposta = richiesta.GetResponse();
            using var flusso = risposta.GetResponseStream();
            flusso.CopyTo(destinazione);
            return true;
        }
        catch (Exception e) when (e is WebException or IOException) { return false; }
    }
}
