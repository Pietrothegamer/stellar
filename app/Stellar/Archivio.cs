using System;
using System.Collections.Generic;
using System.IO;
using System.Threading.Tasks;

namespace Stellar;

// Dati letti una volta sola e usati da tutte le pagine
public sealed class Archivio
{
    public List<Gioco> Giochi { get; private set; } = new();
    public double SecondiTotali { get; private set; }
    public int Partite { get; private set; }
    public string? Errore { get; private set; }

    public static Task<Archivio> Leggi() => Task.Run(() =>
    {
        var a = new Archivio();
        try
        {
            string dati = Libreria.CartellaDati;
            var pc = Ambiente.Questo();
            string steam = SteamLocale.Cartella(pc);
            var oreSteam = SteamLocale.Giochi(pc);
            var giochi = Libreria.Leggi(Path.Combine(dati, "library.json"), g => ControlloInstallato.Installato(g, saltaRete: true));
            Libreria.AggiungiOre(giochi, dati, oreSteam);
            Copertine.Assegna(giochi, Copertine.IndiceSteam(steam), Path.Combine(dati, "cache", "img"));
            (a.SecondiTotali, a.Partite) = Libreria.Totali(dati, oreSteam);
            a.Giochi = giochi;
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException or ArgumentException or InvalidOperationException or FormatException or OverflowException) { a.Errore = e.Message; }
        return a;
    });
}
