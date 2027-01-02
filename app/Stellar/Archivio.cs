using System;
using System.Collections.Generic;
using System.IO;
using System.Threading.Tasks;
using Microsoft.Win32;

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
            string? steam = (Registry.GetValue(@"HKEY_CURRENT_USER\Software\Valve\Steam", "SteamPath", null) as string)?.Replace('/', '\\');
            var giochi = Libreria.Leggi(Path.Combine(dati, "library.json"), g => ControlloInstallato.Installato(g, saltaRete: true));
            Libreria.AggiungiOre(giochi, dati);
            Copertine.Assegna(giochi, Copertine.IndiceSteam(steam), Path.Combine(dati, "cache", "img"));
            (a.SecondiTotali, a.Partite) = Libreria.Totali(dati);
            a.Giochi = giochi;
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException or ArgumentException or InvalidOperationException or FormatException or OverflowException) { a.Errore = e.Message; }
        return a;
    });
}
