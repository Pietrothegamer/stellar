using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using Stellar;

// Prove del motore in C#. Uso: dotnet run --project app/Prove
static partial class Prove
{
    static int errori;
    static void Prova(string nome, bool ok)
    {
        Console.WriteLine((ok ? "  ok   " : "  ERRORE   ") + nome);
        if (!ok) { errori++; Console.WriteLine("::error::C#: " + nome); }
    }

    static int Main(string[] args)
    {
        if (args.Length == 1 && args[0] == "--finto-gioco") { FintoGioco(); return 0; }
        if (args.Length == 1 && args[0] == "--dorme") { System.Threading.Thread.Sleep(120000); return 0; }
        if (args.Length == 3 && args[0] == "--ottimizza-e-resta") { OttimizzaEResta(args[1], args[2]); return 0; }
        if (args.Length == 1 && args[0] == "--ottimizzazione-vera") { ProvaOttimizzazioneVera(); return errori == 0 ? 0 : 1; }
        if (args.Length == 2 && args[0] == "--contatore") { ProvaContatore(args[1]); return errori == 0 ? 0 : 1; }
        string d = Path.Combine(Path.GetTempPath(), "stellar prove " + Guid.NewGuid().ToString("N"));
        Directory.CreateDirectory(d);
        try
        {
            const string stile = "x:Key=\"On\" Color=\"#FFFFFF\" a #557A00FF b #B66AFF c #080611 d #00D26A";
            byte[] Quadro(params (byte R, byte G, byte B, int Quanti)[] c) => c.SelectMany(x => Enumerable.Repeat(new byte[] { x.B, x.G, x.R, 255 }, x.Quanti)).SelectMany(x => x).ToArray();
            var rosso = Tinta.Da(Quadro((20, 20, 25, 600), (200, 30, 40, 200), (40, 90, 200, 60)));
            Prova("colore del gioco: vince quello vivo più esteso", rosso is { } r1 && r1.R > 200 && r1.G < 110 && r1.B < 110 && !Tinta.ScritteScure(r1));
            Prova("colore del gioco: scritte scure sul giallo", Tinta.Da(Quadro((240, 210, 60, 100))) is { } gi && gi.R > 200 && gi.B < 130 && Tinta.ScritteScure(gi));
            Prova("colore del gioco: copertina grigia o vuota", Tinta.Da(Quadro((90, 90, 92, 500))) == null && Tinta.Da(new byte[0]) == null);
            Prova("tema viola: lo stile resta uguale", Tema.Converti(stile, "viola") == stile && Tema.Converti(stile, "inventato") == stile);
            Prova("tema verde: colori e trasparenza", Tema.Converti(stile, "Verde") == "x:Key=\"On\" Color=\"#04190E\" a #5500B85C b #5CF0A0 c #080611 d #00D26A");
            Prova("tema ciano: cambiano anche i fondi", Tema.Converti(stile, "ciano").Contains("c #05090C"));
            string f = Path.Combine(d, "library.json");
            Prova("senza file: libreria vuota", Libreria.Leggi(f).Count == 0);
            File.WriteAllText(f, "[]");
            Prova("formato inatteso: libreria vuota", Libreria.Leggi(f).Count == 0);
            File.WriteAllText(f, @"{""scanned"":[{""Id"":""steam:10"",""Name"":""Perché No"",""Source"":""Steam""},null,{""Name"":""senza id""}],
                ""manual"":null,""owned"":[{""Id"":""steam:10"",""Name"":""doppio"",""Source"":""Steam""},{""Id"":""steam:20"",""Name"":""Due"",""Source"":""Steam""},{""Id"":""epic:x"",""Name"":""Tre"",""Source"":""Epic""}]}");
            string prima = File.ReadAllText(f);
            List<Gioco> g = Libreria.Leggi(f);
            Prova("tre giochi, senza doppioni né voci rotte", g.Count == 3 && g[0].Nome == "Perché No" && g[0].Installato && !g[1].Installato);
            Prova("il file non viene modificato", File.ReadAllText(f) == prima);

            string lc = Path.Combine(d, "steam", "appcache", "librarycache"), img = Path.Combine(d, "img");
            Directory.CreateDirectory(Path.Combine(lc, "10", "abc")); Directory.CreateDirectory(img);
            File.WriteAllText(Path.Combine(lc, "10", "header.jpg"), ""); File.WriteAllText(Path.Combine(lc, "10", "abc", "library_capsule.jpg"), "");
            File.WriteAllText(Path.Combine(img, "20_header.jpg"), "");
            var i = Copertine.IndiceSteam(Path.Combine(d, "steam"));
            Copertine.Assegna(g, i, img);
            Prova("copertina verticale con il nome nuovo di Steam", g[0].Verticale && g[0].Copertina!.EndsWith("library_capsule.jpg"));
            Prova("senza verticale usa quella larga", !g[1].Verticale && g[1].Copertina!.EndsWith("20_header.jpg"));
            Prova("gioco non di Steam: nessuna copertina", g[2].Copertina == null);
            File.WriteAllText(Path.Combine(lc, "20_library_600x900.jpg"), "");
            Copertine.Assegna(g, Copertine.IndiceSteam(Path.Combine(d, "steam")), img);
            Prova("copertina con il nome vecchio di Steam", g[1].Verticale);
            Prova("Steam assente", Copertine.IndiceSteam(null).Count == 0 && Copertine.IndiceSteam(Path.Combine(d, "no")).Count == 0);

            File.WriteAllText(Path.Combine(d, "stats.json"), @"{""games"":{""STEAM:10"":7200.5},""last"":{""steam:10"":""2027-01-01T15:52:37.6244542Z"",""steam:20"":""boh""}}");
            File.WriteAllText(Path.Combine(d, "sessions.json"), @"{""id"":""steam:10"",""sec"":5}");
            File.WriteAllText(Path.Combine(d, "settings.json"), @"{""favs"":""steam:20""}");
            Libreria.AggiungiOre(g, d);
            Prova("ore e ultima partita, maiuscole ignorate", g[0].Secondi == 7200.5 && g[0].Ultima == new DateTime(2027, 1, 1, 15, 52, 37, DateTimeKind.Utc).AddTicks(6244542).ToLocalTime() && g[1].Ultima == null);
            Prova("una sola sessione e un solo preferito salvati senza elenco", g[0].Sessioni == 1 && !g[0].Preferito && g[1].Preferito);
            Libreria.AggiungiOre(Libreria.Leggi(f), Path.Combine(d, "no"));
            Prova("senza ore salvate non si ferma", true);

            var ora = new DateTime(2027, 1, 10, 1, 0, 0);
            Prova("tempo di gioco", Testi.Ore(30) == "0 h" && Testi.Ore(308) == "5 min" && Testi.Ore(5400) == "1,5 h");
            Prova("quanto fa", Testi.QuantoFa(null, ora) == "mai" && Testi.QuantoFa(ora.AddHours(-2), ora) == "ieri" && Testi.QuantoFa(ora, ora) == "oggi" && Testi.QuantoFa(ora.AddDays(-6), ora) == "6 giorni fa" && Testi.QuantoFa(ora.AddDays(-9), ora) == "1 gen 2027");

            string exe = Path.Combine(d, "gioco.exe"); File.WriteAllText(exe, "");
            Prova("collegamenti ammessi", Collegamenti.Consentito("steam://rungameid/10") && Collegamenti.Consentito(exe) && Collegamenti.Consentito("com.epicgames.launcher://apps/x?action=launch"));
            Prova("collegamenti rifiutati", new[] { "", "file:///C:/a.bat", "C:\\a.bat", "powershell", Path.Combine(d, "manca.exe"), @"\\pc\x\a.exe", "ms-msdt:/id", "gioco.exe" }.All(x => !Collegamenti.Consentito(x)));
        }
        finally { Directory.Delete(d, true); }
        ProveFps();
        ProveDati();
        ProveLibreria();
        ProveSteam();
        ProveOttimizzazione();
        ProvePcVero();
        Console.WriteLine(errori == 0 ? "Tutte le prove superate" : errori + " prove non superate");
        return errori == 0 ? 0 : 1;
    }
}
