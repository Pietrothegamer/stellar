using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using Stellar;

// Prove del pezzo 1 (Dati). Ogni prova usa una cartella temporanea: i dati veri non vengono toccati.
static partial class Prove
{
    static void Verifica(string nome, Func<bool> prova)
    {
        bool ok;
        try { ok = prova(); }
        catch (Exception e) { ok = false; Console.WriteLine("       " + e.GetType().Name + ": " + e.Message); }
        Prova(nome, ok);
    }

    // cartella dati nuova e vuota
    static void Con(Action<Percorsi, Diario, FileJson> prove)
    {
        string d = Path.Combine(Path.GetTempPath(), "stellar dati " + Guid.NewGuid().ToString("N"));
        var p = new Percorsi(Path.Combine(d, "StellarLauncher"));
        var diario = new Diario(p);
        try { prove(p, diario, new FileJson(p, diario)); }
        finally { if (Directory.Exists(d)) Directory.Delete(d, true); }
    }

    static void Scrivi(string file, string testo)
    {
        Directory.CreateDirectory(Path.GetDirectoryName(file)!);
        File.WriteAllText(file, testo);
    }

    static Dictionary<string, object?> Oggetto(object? o) => (Dictionary<string, object?>)o!;

    static void ProveDati()
    {
        ProveFondamenta();
        ProveImpostazioni();
        ProveOre();
        ProveCopie();
    }

    static void ProveFondamenta()
    {
        Console.WriteLine("Registro e JSON");
        Con((p, diario, json) =>
        {
            var avvisi = new List<Avviso>();
            diario.Messaggio += avvisi.Add;
            Verifica("il registro scrive livello e testo", () =>
            {
                diario.Registra("solo file", Livello.Attenzione);
                diario.Evento("per la finestra", Livello.Ok);
                string t = File.ReadAllText(p.Registro);
                return t.Contains("[WARN] solo file") && t.Contains("[OK] per la finestra") && avvisi.Count == 1 && avvisi[0].Testo == "per la finestra";
            });
            Verifica("registro oltre 1 MB: ne inizia uno nuovo", () =>
            {
                Scrivi(p.Registro, new string('x', 1100000));
                diario.Registra("dopo");
                return new FileInfo(p.Registro).Length < 1000 && File.Exists(p.Registro + ".old");
            });
            Verifica("un file mai esistito resta vuoto", () => { avvisi.Clear(); return json.Leggi(p.Impostazioni) == null && avvisi.Count == 0; });
            Verifica("scrive e rilegge, nomi senza distinguere maiuscole", () =>
            {
                json.Scrivi(p.Impostazioni, new Dictionary<string, object?> { ["Nome"] = "Perché No", ["uno"] = new List<object?> { 1 }, ["vuoto"] = new List<object?>() });
                var o = Oggetto(json.Leggi(p.Impostazioni));
                return (string)o["nome"]! == "Perché No" && ((List<object?>)o["UNO"]!).Count == 1 && ((List<object?>)o["vuoto"]!).Count == 0;
            });
            Verifica("scrittura senza file provvisori, con copia .bak della precedente", () =>
            {
                json.Scrivi(p.Impostazioni, new Dictionary<string, object?> { ["n"] = 2 });
                return !File.Exists(p.Impostazioni + ".tmp") && File.ReadAllText(p.Impostazioni + ".bak").Contains("Perch") && File.ReadAllBytes(p.Impostazioni)[0] == (byte)'{';
            });
            Verifica("file rovinato: recupera dal .bak e avvisa", () =>
            {
                Scrivi(p.Impostazioni, "{rotto");
                avvisi.Clear();
                var o = Oggetto(json.Leggi(p.Impostazioni));
                return (string)o["nome"]! == "Perché No" && avvisi.Count == 1 && avvisi[0].Livello == Livello.Attenzione;
            });
            Verifica("file e .bak rovinati: recupera dalla copia giornaliera più recente", () =>
            {
                Scrivi(Path.Combine(p.Recupero, "2026-12-30", "settings.json"), "{\"n\":30}");
                Scrivi(Path.Combine(p.Recupero, "2026-12-31", "settings.json"), "{\"n\":31}");
                Scrivi(p.Impostazioni, "\0\0\0\0"); Scrivi(p.Impostazioni + ".bak", "");
                return (int)Oggetto(json.Leggi(p.Impostazioni))["n"]! == 31;
            });
            Verifica("scrittura impossibile: dice di no senza errori", () =>
            {
                Directory.CreateDirectory(p.Statistiche);
                return !json.Scrivi(p.Statistiche, new Dictionary<string, object?>());
            });
        });
        Verifica("una sola istanza alla volta, con lo stesso blocco della 3.6", () =>
        {
            string nome = @"Local\StellarProva" + Guid.NewGuid().ToString("N");
            using var primo = IstanzaUnica.Prendi(nome);
            bool secondo = true;
            var t = new System.Threading.Thread(() => { using var s = IstanzaUnica.Prendi(nome); secondo = s != null; });
            t.Start(); t.Join();
            return primo != null && !secondo && IstanzaUnica.NomeStellar == @"Local\StellarLauncher3";
        });
    }

    static void ProveImpostazioni()
    {
        Console.WriteLine("Impostazioni");
        Con((p, diario, json) =>
        {
            Verifica("valori di fabbrica", () =>
            {
                var c = Impostazioni.Carica(json, p, diario);
                return c.Opzioni.Smart && c.Opzioni.Power && !c.Opzioni.Riapri && c.Profilo == "max" && c.Tema == "viola" && c.GrandezzaCopertine == 160
                    && !c.Discord.Presenza && !c.BackupAutomatico.Attivo && c.Programmi.Count == 4 && c.Programmi[3].Azione == "lower"
                    && c.SelezionatoId == "steam:2807960" && c.UrlAggiornamenti == Impostazioni.UrlPredefinito && !c.Preferiti.Any();
            });
            Verifica("salva e rilegge quello che la finestra cambia", () =>
            {
                var c = Impostazioni.Carica(json, p, diario);
                c.ImpostaPreferito("steam:1", true); c.ImpostaPreferito("steam:1", true); c.ImpostaPreferito("epic:x", true); c.ImpostaPreferito("epic:x", false);
                c.ImpostaCopertina("steam:1", "x.jpg"); c.ImpostaProfiloGioco("steam:1", "bal"); c.ImpostaProfiloGioco("steam:2", "max"); c.ImpostaProfiloGioco("steam:2", null);
                c.GrandezzaCopertine = 999; c.Tema = "ciano"; c.Opzioni.Riapri = true; c.Uso.Avvii++; c.CartelleExtra = new[] { @"D:\Giochi" };
                c.Programmi = new[] { new ProgrammaSfondo("Spotify", "Musica", "close") };
                if (!c.Salva()) return false;
                var k = Impostazioni.Carica(json, p, diario);
                return k.Preferiti.Single() == "steam:1" && k.Preferito("STEAM:1") && k.CopertinaScelta("steam:1") == "x.jpg" && k.ProfiloGioco("steam:1") == "bal"
                    && k.ProfiloGioco("steam:2") == null && k.GrandezzaCopertine == 260 && k.Tema == "ciano" && k.Opzioni.Riapri && k.Uso.Avvii == 1
                    && k.CartelleExtra.Single() == @"D:\Giochi" && k.Programmi.Single().Nome == "Spotify";
            });
        });
        Con((p, diario, json) => Verifica("file parziale: il resto resta di fabbrica, le voci sconosciute si conservano", () =>
        {
            Scrivi(p.Impostazioni, "{\"opt\":{\"power\":false,\"nuova\":7},\"domani\":{\"a\":1},\"discord\":null}");
            var c = Impostazioni.Carica(json, p, diario);
            if (c.Opzioni.Power || !c.Opzioni.Smart || c.Discord.Presenza || !c.Discord.MostraGioco) return false;
            c.Salva();
            var o = Oggetto(json.Leggi(p.Impostazioni));
            return (int)Oggetto(o["opt"])["nuova"]! == 7 && (int)Oggetto(o["domani"])["a"]! == 1;
        }));
        Con((p, diario, json) => Verifica("valori non validi vengono corretti", () =>
        {
            Scrivi(p.Impostazioni, "{\"opt\":{},\"theme\":\"giallo\",\"coverSize\":\"abc\",\"updateUrl\":\"  \",\"filter\":\"todo\",\"favs\":\"steam:9\",\"programs\":[null,{\"name\":\"\"},{\"name\":\"obs\"}],\"extraDirs\":null,\"covers\":{\"\":\"x\",\"steam:1\":\"y\"},\"gameProfiles\":null}");
            var c = Impostazioni.Carica(json, p, diario);
            return c.Tema == "viola" && c.GrandezzaCopertine == 160 && c.UrlAggiornamenti == Impostazioni.UrlPredefinito && c.Filtro == "all"
                && c.Preferiti.Single() == "steam:9" && c.Programmi.Single().Nome == "obs" && c.CartelleExtra.Count == 0
                && c.CopertinaScelta("") == null && c.CopertinaScelta("steam:1") == "y" && c.ProfiloGioco("steam:1") == null;
        }));
        Con((p, diario, json) => Verifica("impostazioni della 2.4 convertite", () =>
        {
            Scrivi(p.Impostazioni, "{\"chkPower\":false,\"chkDvr\":true,\"closeApps\":\"Spotify.exe, chrome;spotify\",\"lowerApps\":\"Discord\",\"sort\":\"Ore\",\"chkLed\":false,\"steamName\":\"Prova\",\"favs\":[\"steam:1\"]}");
            var c = Impostazioni.Carica(json, p, diario);
            string progs = string.Join("|", c.Programmi.Select(x => x.Nome + ":" + x.Categoria + ":" + x.Azione));
            return !c.Opzioni.Power && c.Opzioni.Dvr && c.Opzioni.Close && c.Ordinamento == "hours" && !c.Led && c.SteamNome == "Prova" && c.Preferito("steam:1")
                && progs == "Spotify:Musica:close|chrome:Browser:close|Discord:Chat:lower" && File.ReadAllText(p.Registro).Contains("convertite");
        }));
    }

    static void ProveOre()
    {
        Console.WriteLine("Ore, sessioni e libreria salvata");
        var quando = new DateTime(2027, 1, 2, 10, 30, 0, DateTimeKind.Utc);
        Con((p, diario, json) => Verifica("ore di gioco: si sommano e si rileggono", () =>
        {
            var s = Statistiche.Carica(json, p);
            if (s.Totale != 0 || s.Secondi("steam:1") != 0 || s.UltimaVolta("steam:1") != null) return false;
            s.SegnaGiocato("steam:2", quando);
            s.AggiungiTempo("steam:1", 60); s.AggiungiTempo("steam:1", 30.5);
            s.Salva();
            var k = Statistiche.Carica(json, p);
            return k.Totale == 90.5 && k.Secondi("STEAM:1") == 90.5 && k.UltimaVolta("steam:2") == quando.ToLocalTime() && k.Giochi.Single().Key == "steam:1";
        }));
        Con((p, diario, json) => Verifica("sessioni: si rileggono, con e senza FPS", () =>
        {
            var s = Sessioni.Carica(json, p);
            s.Aggiungi("steam:1", "Uno", quando, 59.6, true, "max", 61.25, 40.04);
            s.Aggiungi("steam:2", "Due", quando, 10, false, "none");
            var l = Sessioni.Carica(json, p).Elenco;
            return l.Count == 2 && l[0].Nome == "Uno" && l[0].Secondi == 60 && l[0].Ottimizzata && l[0].Fps == 61.2 && l[0].FpsBassi == 40 && l[0].Inizio == quando.ToLocalTime() && l[1].Fps == null;
        }));
        Con((p, diario, json) => Verifica("sessioni: restano le ultime 500; un oggetto solo vale come elenco", () =>
        {
            Scrivi(p.Sessioni, "{\"id\":\"vecchia\",\"name\":\"V\",\"sec\":1}");
            var s = Sessioni.Carica(json, p);
            if (s.Elenco.Single().Id != "vecchia") return false;
            for (int i = 0; i < 500; i++) s.Aggiungi("g" + i, "G", quando, 1, false, "");
            var l = Sessioni.Carica(json, p).Elenco;
            return l.Count == 500 && l[0].Id == "g0";
        }));
        Con((p, diario, json) => Verifica("libreria salvata: voci rotte scartate, campi conservati", () =>
        {
            Scrivi(p.LibrerieSalvate, "{\"scanned\":[{\"Id\":\"steam:1\",\"Name\":\"Uno\",\"Proof\":\"x.acf\"},null,{\"Name\":\"senza id\"}],\"manual\":{\"Id\":\"manual:a\"},\"owned\":[{\"Id\":\"steam:2\"}],\"sigs\":{\"Steam\":\"AB\"},\"scannedAt\":\"2027-01-01T00:00:00Z\"}");
            var a = ArchivioLibreria.Carica(json, p);
            if (a.Trovati.Count != 1 || a.Manuali.Count != 1 || a.Posseduti.Count != 0 || a.Impronte["steam"] != "AB") return false;
            a.Salva();
            var k = ArchivioLibreria.Carica(json, p);
            return (string)k.Trovati[0]["Proof"]! == "x.acf" && k.Impronte["Steam"] == "AB" && k.LettaIl == "2027-01-01T00:00:00Z" && Libreria.Leggi(p.LibrerieSalvate).Count == 1;
        }));
    }

    static void ProveCopie()
    {
        Console.WriteLine("Copie e rapporto errori");
        Con((p, diario, json) =>
        {
            var copie = new Copie(p, diario);
            Verifica("niente da copiare: nessuna copia", () => !copie.Giornaliera());
            Verifica("copia giornaliera: una al giorno, solo file che si leggono, senza state.json", () =>
            {
                Scrivi(p.Impostazioni, "{\"n\":1}"); Scrivi(p.Statistiche, "{rotto"); Scrivi(p.Stato, "{}");
                var oggi = new DateTime(2027, 1, 2);
                if (!copie.Giornaliera(oggi) || copie.Giornaliera(oggi)) return false;
                var f = Directory.GetFiles(Path.Combine(p.Recupero, "2027-01-02")).Select(Path.GetFileName).ToArray();
                return f.Length == 1 && f[0] == "settings.json";
            });
            Verifica("restano le ultime 5 copie giornaliere", () =>
            {
                for (int i = 3; i <= 9; i++) copie.Giornaliera(new DateTime(2027, 1, i));
                var g = Directory.GetDirectories(p.Recupero).Select(Path.GetFileName).OrderBy(x => x).ToArray();
                return g.Length == 5 && g[0] == "2027-01-05";
            });
            string server = Path.Combine(p.Dati, "..", "server");
            Verifica("backup: copia completa nella cartella del PC", () =>
            {
                File.Delete(p.Statistiche);
                var r = copie.Automatica(server, "3.7", 2);
                return r.Riuscito && r.File == 1 && File.Exists(Path.Combine(r.Cartella, "settings.json")) && r.Cartella.Contains(Copie.NomePc())
                    && File.ReadAllText(Path.Combine(r.Cartella, "versione.txt")) == "3.7";
            });
            Verifica("backup: restano solo le ultime copie, nessuna a metà", () =>
            {
                for (int i = 0; i < 3; i++) { System.Threading.Thread.Sleep(1100); copie.Automatica(server, "3.7", 2); }
                var g = Directory.GetDirectories(Path.Combine(server, Copie.NomePc()));
                return g.Length == 2 && !g.Any(x => Path.GetFileName(x).StartsWith("in_corso"));
            });
            Verifica("backup: con un file rovinato fallisce senza lasciare resti", () =>
            {
                Scrivi(p.Statistiche, "{rotto");
                string altro = Path.Combine(p.Dati, "..", "altro");
                var r = copie.Automatica(altro, "3.7", 2);
                return !r.Riuscito && !r.ServerSpento && r.Errore.Length > 0 && Directory.GetDirectories(Path.Combine(altro, Copie.NomePc())).Length == 0;
            });
            Verifica("server spento: risposta rapida", () =>
            {
                var t = System.Diagnostics.Stopwatch.StartNew();
                var r = copie.Automatica(@"\\192.0.2.1\Stellar\Backup", "3.7", 2);
                return !r.Riuscito && r.ServerSpento && t.ElapsedMilliseconds < 4000;
            });
        });
        Verifica("rapporto: nomi, indirizzi e cartelle personali nascosti", () =>
        {
            string t = Rapporto.Nascondi(@"File c:\users\mario\x su \\casa\Stellar\a da 192.168.1.40 di mario rossi", new[] { "Mario Rossi", "di" }, @"C:\Users\Mario");
            return t == @"File %USERPROFILE%\x su \\server\Stellar\a da x.x.x.x di ***";
        });
        Con((p, diario, json) => Verifica("rapporto: contiene le ultime 300 righe del registro", () =>
        {
            for (int i = 0; i < 310; i++) diario.Registra("riga " + i + ".");
            string t = File.ReadAllText(new Rapporto(p).Crea("3.7", new string[0]));
            return t.StartsWith("Rapporto di Stellar Launcher 3.7") && t.Contains("riga 309.") && t.Contains("riga 10.") && !t.Contains("riga 9.");
        }));
    }
}
