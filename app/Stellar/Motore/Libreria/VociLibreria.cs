using D = System.Collections.Generic.Dictionary<string, object?>;

namespace Stellar;

// Un gioco di library.json, con gli stessi nomi dei campi della 3.6
internal static class VociLibreria
{
    public static Gioco Leggi(D d, bool installato) =>
        new Gioco(Json.Testo(d, "Id"), Json.Testo(d, "Name"), Json.Testo(d, "Source"), installato)
        {
            Avvio = Json.Testo(d, "Launch"), Cartella = Json.Testo(d, "Dir"), Processo = Json.Testo(d, "Process"),
            Eseguibile = Json.Testo(d, "Exe"), Prova = Json.Testo(d, "Proof"), Extra = d.ContainsKey("Extra"),
        };

    public static D Scrivi(Gioco g)
    {
        var d = Json.Dizionario();
        d["Id"] = g.Id; d["Name"] = g.Nome; d["Source"] = g.Negozio; d["Launch"] = g.Avvio; d["Process"] = g.Processo; d["Dir"] = g.Cartella;
        if (g.Eseguibile.Length > 0) d["Exe"] = g.Eseguibile;
        if (g.Prova.Length > 0) d["Proof"] = g.Prova;
        if (g.Extra) d["Extra"] = true;
        return d;
    }
}
