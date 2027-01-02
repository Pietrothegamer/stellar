using System;
using System.Collections.Generic;
using D = System.Collections.Generic.Dictionary<string, object?>;

namespace Stellar;

// steam_names.json: nome, tipo, descrizione e date dei tentativi per ogni numero di gioco
public sealed class NomiSteam
{
    readonly FileJson json;
    readonly string file;
    readonly D voci;

    NomiSteam(FileJson json, string file, D voci) { this.json = json; this.file = file; this.voci = voci; }

    public static NomiSteam Carica(FileJson json, Percorsi percorsi) =>
        new NomiSteam(json, percorsi.NomiSteam, json.Leggi(percorsi.NomiSteam) as D ?? Json.Dizionario());

    public string Nome(string id) => Campo(id, "name");
    public string Descrizione(string id) => Campo(id, "desc");

    internal D? Voce(string id) => voci.TryGetValue(id, out var v) ? v as D : null;
    internal void Imposta(string id, D voce) => voci[id] = voce;
    internal bool Salva() => json.Scrivi(file, voci);
    string Campo(string id, string nome) => Voce(id) is { } v ? Json.Testo(v, nome) : "";
}
