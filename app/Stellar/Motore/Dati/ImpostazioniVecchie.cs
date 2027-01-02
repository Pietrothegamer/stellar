using System;
using System.Collections.Generic;
using System.Linq;
using System.Text.RegularExpressions;
using D = System.Collections.Generic.Dictionary<string, object?>;

namespace Stellar;

// Impostazioni delle versioni 2.4 e 2.5 nel formato nuovo
internal static class ImpostazioniVecchie
{
    public static D Converti(D s)
    {
        var n = Json.Dizionario();
        var opt = Json.Oggetto(n, "opt");
        foreach (var (vecchio, nuovo) in new[] { ("chkPower", "power"), ("chkClose", "close"), ("chkLower", "lower"), ("chkRam", "ram"), ("chkGameMode", "gamemode"), ("chkDvr", "dvr") })
            if (s.ContainsKey(vecchio)) opt[nuovo] = Json.Booleano(s, vecchio);

        var programmi = new List<object?>();
        var visti = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
        foreach (var (elenco, azione) in new[] { ("closeApps", "close"), ("lowerApps", "lower") })
            foreach (string voce in Json.Testo(s, elenco).Split(',', ';'))
            {
                string nome = Regex.Replace(voce.Trim(), @"\.exe$", "", RegexOptions.IgnoreCase);
                if (nome.Length > 0 && visti.Add(nome)) programmi.Add(Impostazioni.Programma(nome, Impostazioni.CategoriaProgramma(nome), azione));
            }
        if (programmi.Count > 0) n["programs"] = programmi;

        if (s.ContainsKey("sort"))
        {
            string ordine = Json.Testo(s, "sort");
            n["sort"] = ordine.Equals("Recenti", StringComparison.OrdinalIgnoreCase) ? "recent" : ordine.Equals("Ore", StringComparison.OrdinalIgnoreCase) ? "hours" : "name";
        }
        foreach (string nome in new[] { "view", "selectedId", "updateUrl", "autoUpdate", "perfPlan", "steamLinked", "steamName", "favs" })
            if (s.TryGetValue(nome, out var v)) n[nome] = v;
        if (s.ContainsKey("chkLed")) n["led"] = Json.Booleano(s, "chkLed");
        return n;
    }
}
