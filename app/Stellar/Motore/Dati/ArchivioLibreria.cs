using System;
using System.Collections.Generic;
using System.Linq;
using D = System.Collections.Generic.Dictionary<string, object?>;

namespace Stellar;

// library.json così com'è salvato. I giochi restano dizionari, per non perdere campi: le classi dei negozi arrivano col pezzo 2.
public sealed class ArchivioLibreria
{
    readonly FileJson json;
    readonly string file;

    ArchivioLibreria(FileJson json, string file) { this.json = json; this.file = file; }

    public List<D> Trovati { get; private set; } = new List<D>();
    public List<D> Manuali { get; private set; } = new List<D>();
    public List<D> Posseduti { get; private set; } = new List<D>();
    public Dictionary<string, string> Impronte { get; } = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase);
    public string LettaIl { get; set; } = "";

    public static ArchivioLibreria Carica(FileJson json, Percorsi percorsi)
    {
        var a = new ArchivioLibreria(json, percorsi.LibrerieSalvate);
        if (json.Leggi(a.file) is D d)
        {
            a.Trovati = Voci(d, "scanned", "Id");
            a.Manuali = Voci(d, "manual", "Id");
            a.Posseduti = Voci(d, "owned", "Id", "Name");
            foreach (var c in Json.Oggetto(d, "sigs")) a.Impronte[c.Key] = c.Value as string ?? "";
            a.LettaIl = Json.Testo(d, "scannedAt");
        }
        return a;
    }

    public bool Salva() => json.Scrivi(file, new Dictionary<string, object?>
    {
        ["scanned"] = Trovati,
        ["manual"] = Manuali,
        ["owned"] = Posseduti,
        ["sigs"] = Impronte.ToDictionary(c => c.Key, c => (object?)c.Value),
        ["scannedAt"] = LettaIl,
    });

    static List<D> Voci(D d, string elenco, params string[] obbligatori) =>
        Json.Elenco(d, elenco).OfType<D>().Where(g => obbligatori.All(c => Json.Testo(g, c).Length > 0)).ToList();
}
