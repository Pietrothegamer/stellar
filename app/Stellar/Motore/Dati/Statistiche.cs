using System;
using System.Collections.Generic;
using System.Linq;

namespace Stellar;

// Ore di gioco (stats.json). Le modifiche si scrivono con Salva().
public sealed class Statistiche
{
    readonly FileJson json;
    readonly string file;
    readonly Dictionary<string, double> secondi = new Dictionary<string, double>(StringComparer.OrdinalIgnoreCase);
    readonly Dictionary<string, string> ultime = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase);

    Statistiche(FileJson json, string file) { this.json = json; this.file = file; }

    public static Statistiche Carica(FileJson json, Percorsi percorsi)
    {
        var s = new Statistiche(json, percorsi.Statistiche);
        if (json.Leggi(s.file) is Dictionary<string, object?> d)
        {
            s.Totale = Json.Numero(d, "total");
            foreach (var c in Json.Oggetto(d, "games")) s.secondi[c.Key] = Json.Numero(c.Value);
            foreach (var c in Json.Oggetto(d, "last")) s.ultime[c.Key] = c.Value as string ?? "";
        }
        return s;
    }

    // secondi di gioco registrati da Stellar, in tutto
    public double Totale { get; private set; }
    // secondi per ogni gioco (chiave: l'Id del gioco)
    public IReadOnlyDictionary<string, double> Giochi => secondi;
    public double Secondi(string id) => secondi.TryGetValue(id, out var v) ? v : 0;
    public DateTime? UltimaVolta(string id) => ultime.TryGetValue(id, out var v) ? Date.Leggi(v) : null;
    public void SegnaGiocato(string id, DateTime quando) => ultime[id] = Date.Scrivi(quando);
    public void AggiungiTempo(string id, double durata)
    {
        Totale += durata;
        secondi[id] = Secondi(id) + durata;
    }

    public bool Salva() => json.Scrivi(file, new Dictionary<string, object?>
    {
        ["total"] = Totale,
        ["games"] = secondi.ToDictionary(c => c.Key, c => (object?)c.Value),
        ["last"] = ultime.ToDictionary(c => c.Key, c => (object?)c.Value),
    });
}
