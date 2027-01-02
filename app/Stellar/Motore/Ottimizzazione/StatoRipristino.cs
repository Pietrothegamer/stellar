using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using D = System.Collections.Generic.Dictionary<string, object?>;

namespace Stellar;

internal enum Segno { Fallito, Nuovo, GiaPresente }

// state.json: com'era il PC prima. Stesso formato della 3.6: {"restore":{...},"session":{...}}.
// Ogni valore si scrive qui PRIMA di cambiarlo, e il primo segnato vince: così anche dopo due ottimizzazioni
// di fila, o dopo una chiusura improvvisa, si torna ai valori di partenza.
public sealed class StatoRipristino
{
    readonly FileJson json;
    readonly Diario diario;
    readonly string file;

    public StatoRipristino(FileJson json, Percorsi percorsi, Diario diario) { this.json = json; this.diario = diario; file = percorsi.Stato; }

    // c'è qualcosa del PC ancora da rimettere a posto (anche se il file è rovinato)
    public bool Pendente
    {
        get
        {
            if (!Esiste) return false;
            var doc = json.Leggi(file) as D;
            return doc == null || (doc.TryGetValue("restore", out var r) && r is D o && HaModifiche(o));
        }
    }

    internal bool Esiste => File.Exists(file) || File.Exists(file + ".bak");

    // null se il file c'è ma non si legge nemmeno dalla copia
    internal D? Leggi() => !Esiste ? Json.Dizionario() : json.Leggi(file) as D;

    internal void MettiDaParte()
    {
        try
        {
            if (File.Exists(file)) { File.Delete(file + ".rovinato"); File.Move(file, file + ".rovinato"); }
            File.Delete(file + ".bak");
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException) { diario.Registra($"state.json rovinato non spostato ({e.Message})", Livello.Errore); }
    }

    // scrive il documento, o cancella il file se non c'è più niente da ricordare
    internal bool Salva(D doc)
    {
        if (doc.TryGetValue("restore", out var r) && (r is not D o || !HaModifiche(o))) doc.Remove("restore");
        if (doc.Count > 0) return json.Scrivi(file, doc);
        try
        {
            File.Delete(file + ".bak");   // prima la copia: non deve restare indietro da sola
            File.Delete(file);
            return true;
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException)
        {
            diario.Registra($"state.json non cancellato ({e.Message})", Livello.Errore);
            return false;
        }
    }

    static bool HaModifiche(D r) =>
        Json.Testo(r, "plan").Length > 0 || (Json.Testo(r, "gamemode") is var g && g.Length > 0 && g != "skip")
        || r.TryGetValue("dvr", out var dvr) && dvr is D
        || new[] { "lowered", "smart", "closed" }.Any(n => Json.Elenco(r, n).Any(x => x is D));

    Segno Segna(Func<D, bool> aggiungi)
    {
        var doc = Leggi();
        if (doc == null) { MettiDaParte(); doc = Json.Dizionario(); }
        var r = Json.Oggetto(doc, "restore");
        if (!aggiungi(r)) return Segno.GiaPresente;
        return json.Scrivi(file, doc) ? Segno.Nuovo : Segno.Fallito;
    }

    void Togli(Action<D> togli)
    {
        var doc = Leggi();
        if (doc == null) return;
        togli(Json.Oggetto(doc, "restore"));
        Salva(doc);
    }

    static bool AggiungiSeManca(D r, string nome, object valore)
    {
        if (Json.Testo(r, nome) is { Length: > 0 } gia && gia != "skip") return false;
        r[nome] = valore;
        return true;
    }

    internal Segno SegnaPiano(string prima) => Segna(r => AggiungiSeManca(r, "plan", prima));
    internal void TogliPiano() => Togli(r => r.Remove("plan"));
    internal Segno SegnaModalitaGioco(string prima) => Segna(r => AggiungiSeManca(r, "gamemode", prima));
    internal void TogliModalitaGioco() => Togli(r => r.Remove("gamemode"));

    internal Segno SegnaGameBar(string dvr, string cattura) => Segna(r =>
    {
        if (r.TryGetValue("dvr", out var v) && v is D) return false;
        var o = Json.Dizionario();
        o["g"] = dvr; o["a"] = cattura;
        r["dvr"] = o;
        return true;
    });
    internal void TogliGameBar() => Togli(r => r.Remove("dvr"));

    internal Segno SegnaRallentato(int id, string nome, string priorita, long avvio) => Segna(r =>
    {
        var l = Json.Elenco(r, "lowered");
        if (l.OfType<D>().Any(x => (int)Json.Numero(x, "id") == id && Json.Testo(x, "start") == avvio.ToString())) return false;
        var o = Json.Dizionario();
        o["id"] = id; o["name"] = nome; o["prio"] = priorita; o["start"] = avvio.ToString();
        l.Add(o);
        r["lowered"] = l;
        return true;
    });
    internal void TogliRallentato(int id) => Togli(r => r["lowered"] = Json.Elenco(r, "lowered").Where(x => x is D o && (int)Json.Numero(o, "id") != id).ToList());

    internal Segno SegnaChiuso(string nome, string? percorso) => Segna(r =>
    {
        var l = Json.Elenco(r, "closed");
        if (l.OfType<D>().Any(x => Json.Testo(x, "name").Equals(nome, StringComparison.OrdinalIgnoreCase))) return false;
        var o = Json.Dizionario();
        o["name"] = nome; o["path"] = percorso;
        l.Add(o);
        r["closed"] = l;
        return true;
    });
    internal void TogliChiuso(string nome) => Togli(r => r["closed"] = Json.Elenco(r, "closed")
        .Where(x => x is D o && !Json.Testo(o, "name").Equals(nome, StringComparison.OrdinalIgnoreCase)).ToList());
}
