using System;
using System.Collections.Generic;
using System.Linq;
using D = System.Collections.Generic.Dictionary<string, object?>;

namespace Stellar;

public sealed class Sessione
{
    readonly D d;
    internal Sessione(D dati) { d = dati; }
    public string Id => Json.Testo(d, "id");
    public string Nome => Json.Testo(d, "name");
    public DateTime? Inizio => Date.Leggi(Json.Testo(d, "start"));
    public double Secondi => Json.Numero(d, "sec");
    public bool Ottimizzata => Json.Booleano(d, "opt");
    public string Profilo => Json.Testo(d, "profile");
    public double? Fps => Forse("fps");
    public double? FpsBassi => Forse("low");
    double? Forse(string nome) => d.TryGetValue(nome, out var v) && v != null ? Json.Numero(v) : (double?)null;
}

// Partite registrate (sessions.json): restano le ultime 500
public sealed class Sessioni
{
    const int Massimo = 500;
    readonly FileJson json;
    readonly string file;
    readonly List<D> voci;

    Sessioni(FileJson json, string file, List<D> voci) { this.json = json; this.file = file; this.voci = voci; }

    public static Sessioni Carica(FileJson json, Percorsi percorsi) =>
        new Sessioni(json, percorsi.Sessioni, Json.Elenco(json.Leggi(percorsi.Sessioni)).OfType<D>().ToList());

    public IReadOnlyList<Sessione> Elenco => voci.Select(v => new Sessione(v)).ToList();

    // aggiunge e salva subito
    public void Aggiungi(string id, string nome, DateTime inizio, double secondi, bool ottimizzata, string profilo, double? fps = null, double? fpsBassi = null)
    {
        bool misurati = fps > 0;
        var v = Json.Dizionario();
        v["id"] = id; v["name"] = nome; v["start"] = Date.Scrivi(inizio); v["sec"] = Math.Round(secondi);
        v["opt"] = ottimizzata; v["profile"] = profilo;
        v["fps"] = misurati ? Math.Round(fps!.Value, 1) : (object?)null;
        v["low"] = misurati ? Math.Round(fpsBassi ?? 0, 1) : (object?)null;
        voci.Add(v);
        if (voci.Count > Massimo) voci.RemoveRange(0, voci.Count - Massimo);
        json.Scrivi(file, voci);
    }
}
