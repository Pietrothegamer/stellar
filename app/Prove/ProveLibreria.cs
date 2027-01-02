using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using Stellar;

// Prove del pezzo 2 (Libreria e negozi). Registro di Windows e menu Start sono finti, i file stanno in una cartella temporanea.
static partial class Prove
{
    static void ProveLibreria()
    {
        ProveGiochiSalvati();
        ProveNegozi();
    }

    static void ConCartella(Action<string> prove)
    {
        string d = Path.Combine(Path.GetTempPath(), "stellar libreria " + Guid.NewGuid().ToString("N"));
        Directory.CreateDirectory(d);
        try { prove(d); }
        finally { Directory.Delete(d, true); }
    }

    static string File_(string cartella, string relativo, int lunghezza = 50)
    {
        string f = Path.Combine(cartella, relativo);
        Scrivi(f, new string('x', lunghezza));
        return f;
    }

    static Gioco G(string id, string negozio, string nome, string cartella = "", string avvio = "") =>
        new Gioco(id, nome, negozio, true) { Cartella = cartella, Avvio = avvio };

    static void ProveGiochiSalvati()
    {
        Console.WriteLine("Libreria salvata, doppioni, copertine");
        ConCartella(d =>
        {
            Verifica("cerca l'eseguibile: salta installatori, preferisce il nome del gioco", () =>
            {
                File_(d, @"Completo\UnityCrashHandler64.exe", 900); File_(d, @"Completo\altro.exe", 500); File_(d, @"Completo\Completo.exe", 10);
                File_(d, @"Profondo\Game\Binaries\Win64\gioco.exe");
                return CercaEseguibile.Trova(Path.Combine(d, "Completo"), "Completo").EndsWith(@"\Completo.exe")
                    && CercaEseguibile.Trova(Path.Combine(d, "Profondo"), "Altro nome").EndsWith(@"\gioco.exe")
                    && CercaEseguibile.Trova(Path.Combine(d, "non c'è"), "x") == "";
            });
            Verifica("installato davvero: cartella, programma e scheda del negozio", () =>
            {
                string cartella = Path.Combine(d, "Completo"), exe = Path.Combine(cartella, "Completo.exe");
                var g = G("steam:1", "Steam", "Completo", cartella); g.Eseguibile = exe;
                bool si = ControlloInstallato.Installato(g);
                g.Prova = Path.Combine(d, "manca.acf");
                return si && !ControlloInstallato.Installato(g) && !ControlloInstallato.Installato(G("manual:x", "Manuale", "x", avvio: Path.Combine(d, "no.exe")))
                    && ControlloInstallato.Installato(G("manual:y", "Manuale", "y", avvio: exe));
            });
            Verifica("server spento: la finestra non aspetta", () =>
            {
                var t = System.Diagnostics.Stopwatch.StartNew();
                return ControlloInstallato.Installato(G("manual:z", "Manuale", "z", avvio: @"\\192.0.2.1\g\x.exe"), true) && t.ElapsedMilliseconds < 1000;
            });
        });
        Verifica("stessa cartella in due negozi: un gioco solo; manuale dentro un gioco trovato: saltato", () =>
        {
            var l = UnioneLibreria.Unisci(
                new[] { G("ea:bf", "EA", "Battlefield 6", @"D:\Steam\BF6"), G("steam:1", "Steam", "Battlefield 6", @"d:\steam\bf6\"), G("steam:2", "Steam", "Uno", @"D:\S\HL"),
                        G("steam:3", "Steam", "Due", @"D:\S\HL"), G("epic:u", "Epic", "UNO!", @"E:\Uno") },
                new[] { G("manual:a", "Manuale", "copia", avvio: "E:/Uno/bin/uno.exe"), G("manual:b", "Manuale", "mio", avvio: @"F:\mio.exe") });
            return string.Join("|", l.Select(g => g.Id)) == "steam:1|steam:2|steam:3|epic:u|manual:b"
                && l.Single(g => g.Id == "steam:2").AltriNegozi.Single() == "Epic" && l.Single(g => g.Id == "steam:1").AltriNegozi.Count == 0;
        });
        ConCartella(d =>
        {
            string file = Path.Combine(d, "library.json");
            Scrivi(file, "{\"scanned\":[{\"Id\":\"steam:1\",\"Name\":\"Uno\",\"Source\":\"Steam\",\"Dir\":\"D:\\\\x\",\"Launch\":\"steam://rungameid/1\",\"Process\":\"uno\",\"Exe\":\"D:\\\\x\\\\uno.exe\",\"Proof\":\"D:\\\\p.acf\"},"
                + "{\"Id\":\"steam:2\",\"Name\":\"Sparito\",\"Source\":\"Steam\"}],\"owned\":[{\"Id\":\"steam:2\",\"Name\":\"Sparito\",\"Source\":\"Steam\"}]}");
            Verifica("legge tutti i campi", () =>
            {
                var g = Libreria.Leggi(file).First(x => x.Id == "steam:1");
                return g.Processo == "uno" && g.Eseguibile == @"D:\x\uno.exe" && g.Prova == @"D:\p.acf" && g.Avvio == "steam://rungameid/1" && !g.Extra;
            });
            Verifica("un gioco sparito dal disco resta solo tra quelli da installare", () =>
            {
                var l = Libreria.Leggi(file, g => g.Id != "steam:2");
                return l.Count == 2 && l.Single(g => g.Id == "steam:2").Installato == false;
            });
            Verifica("library.json rovinato: usa il .bak", () =>
            {
                File.Copy(file, file + ".bak", true); File.WriteAllText(file, "{rotto");
                return Libreria.Leggi(file).Count == 2;
            });
        });
        ConCartella(d =>
        {
            Scrivi(Path.Combine(d, "settings.json"), "{\"opt\":{},\"covers\":{\"steam:1\":\"abc_v.jpg\",\"epic:x\":\"def_o.jpg\",\"steam:3\":\"manca_v.jpg\"}}");
            File_(d, @"copertine\abc_v.jpg"); File_(d, @"copertine\def_o.jpg"); File_(d, @"cache\img\1_portrait.jpg"); File_(d, @"cache\img\3_portrait.jpg");
            Verifica("la copertina scelta a mano vince, per qualsiasi negozio", () =>
            {
                var l = new List<Gioco> { G("steam:1", "Steam", "a"), G("epic:x", "Epic", "b"), G("steam:3", "Steam", "c") };
                Libreria.AggiungiOre(l, d);
                Copertine.Assegna(l, new Dictionary<string, string>(), Path.Combine(d, "cache", "img"));
                return l[0].Copertina!.EndsWith("abc_v.jpg") && l[0].Verticale && l[0].Sfondo == l[0].Copertina
                    && l[1].Copertina!.EndsWith("def_o.jpg") && !l[1].Verticale && l[2].Copertina!.EndsWith("3_portrait.jpg");
            });
        });
    }

    sealed class RegistroFinto : IRegistro
    {
        public Dictionary<string, string> Valori = new(StringComparer.OrdinalIgnoreCase);   // "Macchina|chiave|nome"
        public Dictionary<string, List<string>> Chiavi = new(StringComparer.OrdinalIgnoreCase);
        public string Rotto = "";
        public string? Valore(Radice radice, string chiave, string nome) => Valori.TryGetValue($"{radice}|{chiave}|{nome}", out var v) ? v : null;
        public IReadOnlyList<string> Sottochiavi(Radice radice, string chiave)
        {
            if (Rotto.Length > 0 && chiave.Contains(Rotto)) throw new UnauthorizedAccessException("negozio illeggibile");
            return Chiavi.TryGetValue($"{radice}|{chiave}", out var l) ? l : new List<string>();
        }
        public void Voce(Radice radice, string elenco, string nome, params (string Campo, string Valore)[] valori)
        {
            if (!Chiavi.TryGetValue($"{radice}|{elenco}", out var l)) Chiavi[$"{radice}|{elenco}"] = l = new List<string>();
            l.Add(nome);
            foreach (var v in valori) Valori[$"{radice}|{elenco}\\{nome}|{v.Campo}"] = v.Valore;
        }
    }

    sealed class MenuFinto : IMenuStart
    {
        public List<AppMenu> App = new();
        public IReadOnlyList<AppMenu> Elenco() => App;
    }

    static void ProveNegozi()
    {
        Console.WriteLine("Negozi e scansione");
        ConCartella(d =>
        {
            var reg = new RegistroFinto();
            var menu = new MenuFinto();
            var pc = new Ambiente(reg, menu, Path.Combine(d, "pd"), Path.Combine(d, "programmi"), Path.Combine(d, "programmi x86"));

            // Steam: due cartelle di libreria e sei giochi in stati diversi
            string sr = Path.Combine(d, "steam"), sa = Path.Combine(sr, "steamapps"), sa2 = Path.Combine(d, "steam2", "steamapps");
            reg.Valori[@"Utente|Software\Valve\Steam|SteamPath"] = sr.Replace('\\', '/');
            Scrivi(Path.Combine(sa, "libraryfolders.vdf"), "\"libraryfolders\" { \"0\" { \"path\" \"" + sr.Replace(@"\", @"\\") + "\" } \"1\" { \"path\" \"" + Path.Combine(d, "steam2").Replace(@"\", @"\\") + "\" } }");
            void Steam(string libreria, int id, string nome, int stato, int build, params string[] file)
            {
                Scrivi(Path.Combine(libreria, $"appmanifest_{id}.acf"), $"\"AppState\" {{ \"appid\" \"{id}\" \"name\" \"{nome}\" \"StateFlags\" \"{stato}\" \"installdir\" \"{nome}\" \"buildid\" \"{build}\" }}");
                Directory.CreateDirectory(Path.Combine(libreria, "common"));
                foreach (string f in file) File_(libreria, Path.Combine("common", nome, f));
            }
            Steam(sa, 1, "Completo", 4, 10, "UnityCrashHandler64.exe", "Completo.exe");
            Steam(sa2, 2, "In aggiornamento", 1026, 10, @"Game\gioco.exe");
            Steam(sa, 3, "Mai finito", 1026, 0, "gioco.exe");
            Steam(sa, 4, "Senza cartella", 4, 10);
            Steam(sa, 5, "Solo salvataggi", 1026, 10, @"salvataggi\uno.sav");
            Steam(sa, 6, "Senza exe", 4, 10, "avvia.bat");
            Steam(sa, 228980, "Steamworks Common Redistributables", 4, 10, "x.exe");

            // Epic
            string em = Path.Combine(d, "pd", "Epic", "EpicGamesLauncher", "Data", "Manifests"), ed = Path.Combine(d, "epic");
            void Epic(string app, string nome, string cartella, string exe, bool aMeta, string principale, string categoria) =>
                Scrivi(Path.Combine(em, app + ".item"), $"{{\"DisplayName\":\"{nome}\",\"AppName\":\"{app}\",\"MainGameAppName\":\"{principale}\",\"InstallLocation\":\"{Path.Combine(ed, cartella).Replace(@"\", @"\\")}\",\"LaunchExecutable\":\"{exe}\",\"bIsIncompleteInstall\":{(aMeta ? "true" : "false")},\"AppCategories\":[\"{categoria}\"]}}");
            File_(ed, @"A\a.exe"); File_(ed, @"C\c.exe"); File_(ed, @"E\e.exe"); Directory.CreateDirectory(Path.Combine(ed, "B"));
            Epic("ea", "Epic installato", "A", "a.exe", false, "ea", "games");
            Epic("eb", "Epic cancellato a mano", "B", "b.exe", false, "eb", "games");
            Epic("ec", "Epic a meta", "C", "c.exe", true, "ec", "games");
            Epic("dlc", "Aggiunta", "C", "c.exe", false, "ea", "games");
            Epic("ee", "Senza avvio", "E", "", false, "ee", "games");
            Epic("mod", "Componente", "E", "", false, "mod", "plugins");
            Scrivi(Path.Combine(em, "rotto.item"), "{rotto");

            // GOG, EA, Ubisoft
            string gog = File_(d, @"gog\Avventura\avv.exe");
            reg.Voce(Radice.Macchina, @"SOFTWARE\WOW6432Node\GOG.com\Games", "111", ("gameName", "Avventura"), ("exe", gog), ("path", Path.GetDirectoryName(gog)!));
            reg.Voce(Radice.Macchina, @"SOFTWARE\WOW6432Node\GOG.com\Games", "112", ("gameName", "Voce vecchia"), ("exe", Path.Combine(d, "no.exe")), ("path", d));
            File_(d, @"ea\Calcio\calcio.exe");
            reg.Voce(Radice.Macchina, @"SOFTWARE\WOW6432Node\EA Games", "Calcio", ("Install Dir", Path.Combine(d, @"ea\Calcio") + "\\"), ("DisplayName", "Calcio 27"));
            File_(d, @"ubi\Pirati\pirati.exe");
            reg.Voce(Radice.Macchina, @"SOFTWARE\WOW6432Node\Ubisoft\Launcher\Installs", "42", ("InstallDir", Path.Combine(d, @"ubi\Pirati").Replace('\\', '/') + "/"));

            // Xbox: un gioco, un'app normale, un'app di Microsoft con il file dei giochi
            const string pacchetti = @"Software\Classes\Local Settings\Software\Microsoft\Windows\CurrentVersion\AppModel\Repository\Packages";
            void Pacchetto(string nome, bool gioco)
            {
                string c = Path.Combine(d, "xbox", nome);
                File_(c, "gioco.exe");
                if (gioco) Scrivi(Path.Combine(c, "MicrosoftGame.config"), "<Game/>");
                reg.Voce(Radice.Utente, pacchetti, nome + "_1.0.0.0_x64__abc", ("PackageRootFolder", c));
                menu.App.Add(new AppMenu("Nome di " + nome, nome + "_abc!Game"));
            }
            Pacchetto("Studio.Corsa", true); Pacchetto("Studio.Foto", false); Pacchetto("Microsoft.GamingApp", true);

            // Cartelle extra
            string xd = Path.Combine(d, "miei");
            File_(xd, @"Indie\bin\indie.exe"); Directory.CreateDirectory(Path.Combine(xd, "Vuota"));

            var negozi = Negozi.Tutti(pc, new[] { xd });
            var passi = new List<string>();
            var r = Scansione.Esegui(negozi, new Gioco[0], new Dictionary<string, string>(), true, (n, fatti, totale) => passi.Add(n));
            Func<string, List<string>> di = negozio => r.Giochi.Where(g => g.Negozio == negozio).Select(g => g.Nome).OrderBy(x => x).ToList();

            Verifica("Steam: solo i giochi installati, di tutte le librerie", () => string.Join("|", di("Steam")) == "Completo|In aggiornamento|Senza exe");
            Verifica("Steam: programma del gioco riconosciuto", () =>
            {
                var g = r.Giochi.Single(x => x.Id == "steam:1");
                return g.Eseguibile.EndsWith("Completo.exe") && g.Avvio == "steam://rungameid/1" && g.Prova.EndsWith("appmanifest_1.acf");
            });
            Verifica("Epic: solo giochi completi e presenti", () => string.Join("|", di("Epic")) == "Epic installato|Senza avvio");
            Verifica("GOG, EA e Ubisoft dal registro", () =>
            {
                var u = r.Giochi.Single(g => g.Negozio == "Ubisoft");
                return di("GOG").Single() == "Avventura" && di("EA").Single() == "Calcio 27" && u.Nome == "Pirati" && u.Avvio == "uplay://launch/42/0" && u.Processo == "pirati";
            });
            Verifica("Xbox: solo i giochi, con il nome del menu Start", () =>
            {
                var g = r.Giochi.Single(x => x.Negozio == "Xbox");
                return g.Nome == "Nome di Studio.Corsa" && g.Id == "xbox:Studio.Corsa_abc" && g.Avvio == @"shell:AppsFolder\Studio.Corsa_abc!Game";
            });
            Verifica("cartelle extra: una sottocartella con un programma è un gioco", () => r.Giochi.Single(g => g.Extra).Nome == "Indie" && r.Giochi.Single(g => g.Extra).Negozio == "Manuale");
            Verifica("avanzamento: un passo per negozio", () => string.Join("|", passi) == "Steam|Epic|GOG|Xbox|EA|Ubisoft|Extra");

            var r2 = Scansione.Esegui(negozi, r.Giochi, r.Impronte, false);
            Verifica("niente riletture se non cambia niente", () => r2.Letti.Count == 0 && r2.Giochi.Count == r.Giochi.Count && r2.Spariti.Count == 0);
            File.Delete(Path.Combine(sa, "appmanifest_1.acf"));
            var r3 = Scansione.Esegui(negozi, r.Giochi, r.Impronte, false);
            Verifica("gioco disinstallato: rilegge solo Steam e lo toglie", () => r3.Letti.Single() == "Steam" && r3.Spariti.Single() == "Completo");
            Directory.Delete(Path.Combine(ed, "A"), true);
            var r4 = Scansione.Esegui(negozi, r3.Giochi, r3.Impronte, false);
            Verifica("cartella cancellata a mano: il gioco sparisce", () => r4.Spariti.Single() == "Epic installato");
            reg.Rotto = "GOG.com";
            var r5 = Scansione.Esegui(negozi, r4.Giochi, r4.Impronte, true);
            Verifica("un negozio illeggibile non blocca gli altri e tiene i suoi giochi", () => r5.Errori.Single() == "GOG" && r5.Giochi.Count(g => g.Negozio == "GOG") == 1 && r5.Letti.Contains("EA"));
            reg.Rotto = "";

            Verifica("scansione salvata in library.json, i giochi a mano restano", () =>
            {
                var percorsi = new Percorsi(Path.Combine(d, "dati"));
                var json = new FileJson(percorsi, new Diario(percorsi));
                Scrivi(percorsi.LibrerieSalvate, "{\"manual\":[{\"Id\":\"manual:mio\",\"Name\":\"Mio\",\"Source\":\"Manuale\",\"Launch\":\"" + gog.Replace(@"\", @"\\") + "\",\"domani\":1}]}");
                var a = ArchivioLibreria.Carica(json, percorsi);
                var e = Scansione.Aggiorna(a, negozi, false);
                var k = ArchivioLibreria.Carica(json, percorsi);
                return e.Errori.Count == 0 && k.Manuali.Count == 2 && k.Manuali.Any(m => (string)m["Id"]! == "manual:mio" && m.ContainsKey("domani"))
                    && !k.Trovati.Any(t => t.ContainsKey("Extra")) && k.Impronte.Count == 7 && k.LettaIl.Length > 0
                    && Libreria.Leggi(percorsi.LibrerieSalvate, g => ControlloInstallato.Installato(g, true)).Count == e.Giochi.Count;
            });

            Verifica("programmi dei negozi: presente solo se si può aprire davvero", () =>
            {
                File_(sr, "steam.exe");
                string epic = File_(d, @"negozi\epic\EpicGamesLauncher.exe");
                reg.Valori[@"Classi|com.epicgames.launcher\shell\open\command|"] = "\"" + epic + "\" %1";
                reg.Valori[@"Classi|goggalaxy\shell\open\command|"] = "\"" + Path.Combine(d, "disinstallato.exe") + "\" %1";
                reg.Voce(Radice.Utente, pacchetti, "Microsoft.GamingApp_2_x64__8wekyb");
                var l = ProgrammiNegozi.Elenco(pc);
                ProgrammaNegozio P(string n) => l.Single(x => x.Nome == n);
                return l.Count == 6 && l.All(x => x.Sito.StartsWith("https://")) && P("Steam").Installato && P("Epic").Installato && P("Epic").Programma == epic
                    && !P("GOG").Installato && !P("EA").Installato && P("Xbox").Installato && P("Xbox").Collegamento == "msgamingapp:";
            });
        });
        Verifica("Windows vero: registro e menu Start si leggono", () =>
        {
            var pc = Ambiente.Questo();
            return pc.Registro.Valore(Radice.Macchina, @"SOFTWARE\Microsoft\Windows NT\CurrentVersion", "ProductName") != null
                && pc.Registro.Sottochiavi(Radice.Macchina, @"SOFTWARE\Non esiste davvero").Count == 0 && pc.Menu.Elenco() != null;
        });
    }
}
