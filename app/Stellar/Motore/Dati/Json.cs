using System;
using System.Collections;
using System.Collections.Generic;
using System.Globalization;
using System.Linq;
using System.Web.Script.Serialization;

namespace Stellar;

// Oggetti JSON come dizionari che non distinguono maiuscole e minuscole (come PowerShell), elenchi come List.
// Le letture non falliscono mai: un valore assente o di tipo sbagliato dà il predefinito.
internal static class Json
{
    static JavaScriptSerializer Nuovo() => new JavaScriptSerializer { MaxJsonLength = 64 * 1024 * 1024 };

    public static Dictionary<string, object?> Dizionario() => new Dictionary<string, object?>(StringComparer.OrdinalIgnoreCase);

    // ArgumentException o InvalidOperationException se il testo non è JSON
    public static object? Leggi(string testo) => Normale(Nuovo().DeserializeObject(testo));

    public static string Scrivi(object? valore) => Nuovo().Serialize(valore);

    static object? Normale(object? v)
    {
        if (v is IDictionary<string, object> d)
        {
            var o = Dizionario();
            foreach (var c in d) o[c.Key] = Normale(c.Value);
            return o;
        }
        if (v is IList l) return l.Cast<object?>().Select(Normale).ToList();
        return v;
    }

    public static string Testo(Dictionary<string, object?> o, string nome, string predefinito = "") =>
        o.TryGetValue(nome, out var v) && v != null ? Convert.ToString(v, CultureInfo.InvariantCulture) ?? predefinito : predefinito;

    public static double Numero(object? v, double predefinito = 0)
    {
        if (v is string s) return double.TryParse(s, NumberStyles.Float, CultureInfo.InvariantCulture, out var n) ? n : predefinito;
        return v is int or long or decimal or double or bool ? Convert.ToDouble(v, CultureInfo.InvariantCulture) : predefinito;
    }

    public static double Numero(Dictionary<string, object?> o, string nome, double predefinito = 0) =>
        o.TryGetValue(nome, out var v) ? Numero(v, predefinito) : predefinito;

    public static bool Booleano(Dictionary<string, object?> o, string nome, bool predefinito = false)
    {
        if (!o.TryGetValue(nome, out var v)) return predefinito;
        if (v is bool b) return b;
        return v == null ? predefinito : Numero(v, predefinito ? 1 : 0) != 0;
    }

    public static Dictionary<string, object?> Oggetto(Dictionary<string, object?> o, string nome)
    {
        if (o.TryGetValue(nome, out var v) && v is Dictionary<string, object?> d) return d;
        var nuovo = Dizionario();
        o[nome] = nuovo;
        return nuovo;
    }

    // un elemento solo, scritto senza parentesi quadre, vale come elenco di uno
    public static List<object?> Elenco(object? v) => v switch
    {
        null => new List<object?>(),
        List<object?> l => l,
        _ => new List<object?> { v },
    };

    public static List<object?> Elenco(Dictionary<string, object?> o, string nome) =>
        Elenco(o.TryGetValue(nome, out var v) ? v : null);
}
