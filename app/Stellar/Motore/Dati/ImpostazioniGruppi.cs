using D = System.Collections.Generic.Dictionary<string, object?>;

namespace Stellar;

public sealed class ProgrammaSfondo
{
    public ProgrammaSfondo(string nome, string categoria, string azione) { Nome = nome; Categoria = categoria; Azione = azione; }
    public string Nome { get; }
    public string Categoria { get; }
    public string Azione { get; }   // "close", "kill" o "lower"
}

public sealed class Opzioni
{
    readonly D d;
    internal Opzioni(D dati) { d = dati; }
    public bool Power { get => Json.Booleano(d, "power"); set => d["power"] = value; }
    public bool Close { get => Json.Booleano(d, "close"); set => d["close"] = value; }
    public bool Lower { get => Json.Booleano(d, "lower"); set => d["lower"] = value; }
    public bool Ram { get => Json.Booleano(d, "ram"); set => d["ram"] = value; }
    public bool GameMode { get => Json.Booleano(d, "gamemode"); set => d["gamemode"] = value; }
    public bool Dvr { get => Json.Booleano(d, "dvr"); set => d["dvr"] = value; }
    public bool PrioritaGioco { get => Json.Booleano(d, "gameprio"); set => d["gameprio"] = value; }
    public bool Smart { get => Json.Booleano(d, "smart"); set => d["smart"] = value; }
    public bool Riapri { get => Json.Booleano(d, "reopen"); set => d["reopen"] = value; }
}

public sealed class ImpostazioniDiscord
{
    readonly D d;
    internal ImpostazioniDiscord(D dati) { d = dati; }
    public bool Presenza { get => Json.Booleano(d, "presence"); set => d["presence"] = value; }
    public bool MostraGioco { get => Json.Booleano(d, "showGame"); set => d["showGame"] = value; }
    public string Id { get => Json.Testo(d, "id"); set => d["id"] = value; }
    public string Nome { get => Json.Testo(d, "name"); set => d["name"] = value; }
    public string Avatar { get => Json.Testo(d, "avatar"); set => d["avatar"] = value; }
}

public sealed class ImpostazioniBackup
{
    readonly D d;
    internal ImpostazioniBackup(D dati) { d = dati; }
    public bool Attivo { get => Json.Booleano(d, "on"); set => d["on"] = value; }
    public string Cartella { get => Json.Testo(d, "dir"); set => d["dir"] = value; }
    public string Ultimo { get => Json.Testo(d, "last"); set => d["last"] = value; }
}

public sealed class ImpostazioniAvvisi
{
    readonly D d;
    internal ImpostazioniAvvisi(D dati) { d = dati; }
    public bool Riusciti { get => Json.Booleano(d, "ok"); set => d["ok"] = value; }
    public bool Errori { get => Json.Booleano(d, "err"); set => d["err"] = value; }
    public bool Aggiornamenti { get => Json.Booleano(d, "update"); set => d["update"] = value; }
    public bool Giochi { get => Json.Booleano(d, "game"); set => d["game"] = value; }
}

public sealed class Utilizzo
{
    readonly D d;
    internal Utilizzo(D dati) { d = dati; }
    public int Aperture { get => (int)Json.Numero(d, "opens"); set => d["opens"] = value; }
    public int Avvii { get => (int)Json.Numero(d, "launches"); set => d["launches"] = value; }
    public int UltimaAperturaMs { get => (int)Json.Numero(d, "lastOpenMs"); set => d["lastOpenMs"] = value; }
    public int MediaAperturaMs { get => (int)Json.Numero(d, "avgOpenMs"); set => d["avgOpenMs"] = value; }
}
