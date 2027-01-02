using System;
using System.Collections.Generic;
using System.Text;

namespace Stellar;

// Lettore dei file .vdf di Steam (testo con "chiave" "valore" e blocchi { })
public static class Vdf
{
    // i valori sono testi oppure altri dizionari; le chiavi non distinguono maiuscole e minuscole
    public static Dictionary<string, object> Leggi(string testo) { int i = 0; return Blocco(testo, ref i, 0); }

    static Dictionary<string, object> Blocco(string s, ref int i, int livello)
    {
        var d = new Dictionary<string, object>(StringComparer.OrdinalIgnoreCase);
        string? chiave = null;
        while (i < s.Length)
        {
            char c = s[i];
            if (c == '"') { string t = Testo(s, ref i); if (chiave == null) chiave = t; else { d[chiave] = t; chiave = null; } }
            // il limite di livelli evita che un file rovinato chiuda il programma
            else if (c == '{' && livello < 64) { i++; var o = Blocco(s, ref i, livello + 1); if (chiave != null) { d[chiave] = o; chiave = null; } }
            else if (c == '}') { i++; return d; }
            else if (c == '/' && i + 1 < s.Length && s[i + 1] == '/') { while (i < s.Length && s[i] != '\n') i++; }
            else i++;
        }
        return d;
    }

    static string Testo(string s, ref int i)
    {
        i++;
        var t = new StringBuilder();
        while (i < s.Length && s[i] != '"') { if (s[i] == '\\' && i + 1 < s.Length) i++; t.Append(s[i]); i++; }
        i++;
        return t.ToString();
    }
}
