using System.IO;

namespace Stellar;

// Cartelle e file dei dati: gli stessi di Stellar 3.6. Nelle prove si passa una cartella temporanea.
public sealed class Percorsi
{
    public Percorsi(string dati) { Dati = dati; }
    public static Percorsi Predefiniti() => new Percorsi(Libreria.CartellaDati);

    public string Dati { get; }
    public string Cache => Path.Combine(Dati, "cache");
    public string Immagini => Path.Combine(Cache, "img");
    public string CopertineScelte => Path.Combine(Dati, "copertine");
    public string Statistiche => Path.Combine(Dati, "stats.json");
    public string Impostazioni => Path.Combine(Dati, "settings.json");
    public string LibrerieSalvate => Path.Combine(Dati, "library.json");
    public string Sessioni => Path.Combine(Dati, "sessions.json");
    public string NomiSteam => Path.Combine(Dati, "steam_names.json");
    public string Stato => Path.Combine(Dati, "state.json");
    public string Regolazioni => Path.Combine(Dati, "regolazioni.json");
    public string Hardware => Path.Combine(Cache, "hwinfo.json");
    public string Online => Path.Combine(Cache, "online.json");
    public string Registro => Path.Combine(Dati, "stellar.log");
    public string Recupero => Path.Combine(Dati, "recupero");
    public string Rapporti => Path.Combine(Dati, "rapporti");
}
