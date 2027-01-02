using System;
using System.Collections.Generic;
using System.Linq;
using System.Text.RegularExpressions;

namespace Stellar;

// I cinque colori di Stellar 3.6. Stile.xaml è scritto in viola: per gli altri temi si cambiano i colori nel testo, prima di leggerlo.
public static class Tema
{
    const string Predefinito = "viola";

    // principale, chiaro, scuro, scritte sopra il principale
    static readonly Dictionary<string, string[]> Colori = new()
    {
        ["viola"] = new[] { "7A00FF", "B66AFF", "2A173F", "FFFFFF" },
        ["ciano"] = new[] { "00BFAF", "00E5D4", "0E3A3D", "03211F" },
        ["blu"] = new[] { "0A6CFF", "6AB0FF", "152A45", "FFFFFF" },
        ["rosso"] = new[] { "E0002B", "FF6A86", "3F1720", "FFFFFF" },
        ["verde"] = new[] { "00B85C", "5CF0A0", "143A28", "04190E" }
    };

    // il ciano cambia anche i fondi e i testi
    static readonly Dictionary<string, string> Ciano = Coppie(
        "080611 05090C 05030A 030608 0B0716 07171B 050309 020506 12101B 0A1C21 14111F 0A1D22 0F0D18 07171B 100D19 07171B 0E0C17 07171B 0E0B18 081A1F " +
        "0E0B17 07171B 0D0B15 07151A 0C0A14 061317 0B0814 061317 08060F 05090C 09060F 05090C 120F1D 0A1C21 120A20 07171B 130E20 07171B 15111F 0D2329 1A1526 0F282E " +
        "1D1828 10292F 1F1A2C 12303A 2A2238 17363D 4A4260 37606A AFA3C7 9DBDC1 8C80AB 7599A0 7F739A 7599A0 6E6290 648990 C9BEDF BBD5D7 D6CDEB CDE4E5 D9D2EA D3E7E8 " +
        "E6DEF7 DDF2F2 E9DDFF D8F7F4 F2ECFF EAFBFA F3EEFF EAFBFA");

    // le altre tinte viola dei fondi restano quasi nere: negli altri temi vanno bene così, come nella 3.6
    public static string Converti(string stile, string nome)
    {
        nome = nome.ToLowerInvariant();
        if (!Colori.TryGetValue(nome, out var c)) c = Colori[nome = Predefinito];
        stile = stile.Replace("x:Key=\"On\" Color=\"#FFFFFF\"", "x:Key=\"On\" Color=\"#" + c[3] + "\"");
        var cambi = nome == "ciano" ? new Dictionary<string, string>(Ciano) : new Dictionary<string, string>();
        for (int i = 0; i < 3; i++) cambi[Colori[Predefinito][i]] = c[i];
        return Regex.Replace(stile, "#([0-9A-Fa-f]{2})?([0-9A-Fa-f]{6})(?![0-9A-Fa-f])", m =>
            cambi.TryGetValue(m.Groups[2].Value.ToUpperInvariant(), out var nuovo) ? "#" + m.Groups[1].Value + nuovo : m.Value);
    }

    static Dictionary<string, string> Coppie(string testo)
    {
        var p = testo.Split(' ');
        return Enumerable.Range(0, p.Length / 2).ToDictionary(i => p[2 * i], i => p[2 * i + 1]);
    }
}
