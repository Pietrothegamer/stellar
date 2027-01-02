using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using Stellar;

// Prove del pezzo 3 (Steam). La rete è finta: nessuna richiesta esce dal PC.
static partial class Prove
{
    sealed class ReteFinta : IRete
    {
        public List<string> Richieste = new();
        public Func<string, string?> Risposta = _ => null;
        public string? Testo(string indirizzo, int secondi) { Richieste.Add(indirizzo); return Risposta(indirizzo); }
        public bool Scarica(string indirizzo, string file, int secondi)
        {
            Richieste.Add(indirizzo);
            if (indirizzo.Contains("rotta")) return false;
            File.WriteAllBytes(file, new byte[indirizzo.Contains("vuota") ? 900 : 9000]);
            return true;
        }
    }

    static string Scheda(string id, string nome, string tipo = "game") =>
        $"{{\"{id}\":{{\"success\":true,\"data\":{{\"name\":\"{nome}\",\"type\":\"{tipo}\",\"header_image\":\"https://esempio.invalid/{id}/h.jpg\",\"background_raw\":\"https://esempio.invalid/{id}/b.jpg\",\"short_description\":\"<b>Uno</b> &amp; due\"}}}}}}";

    static string IdRichiesto(string indirizzo) => System.Text.RegularExpressions.Regex.Match(indirizzo, @"appids=(\d+)").Groups[1].Value;

    static void ProveSteam()
    {
        Console.WriteLine("Steam");
        Verifica("lettore .vdf: blocchi, virgolette con \\, commenti, file rovinato", () =>
        {
            var d = Vdf.Leggi("\"a\" { // nota\n \"B\" \"x \\\"y\\\"\" \"c\" { \"d\" \"1\" } }");
            var a = (Dictionary<string, object>)d["A"];
            return (string)a["b"] == "x \"y\"" && (string)((Dictionary<string, object>)a["c"])["d"] == "1"
                && Vdf.Leggi("\"a\" { \"b").Count >= 0 && Vdf.Leggi(new string('{', 100000)).Count == 0;
        });
        ConCartella(d =>
        {
            var reg = new RegistroFinto();
            var pc = new Ambiente(reg, new MenuFinto(), d, d, d);
            string sr = Path.Combine(d, "steam"), acc = "12345", sid = (76561197960265728UL + 12345UL).ToString();
            reg.Valori[@"Utente|Software\Valve\Steam|SteamPath"] = sr;
            Verifica("Steam assente o senza account: nessun dato", () => SteamLocale.Giochi(pc).Count == 0 && SteamLocale.Utente(pc) == null);
            Scrivi(Path.Combine(sr, "config", "loginusers.vdf"), "\"users\" { \"" + sid + "\" { \"PersonaName\" \"Prova\" \"MostRecent\" \"1\" } }");
            Scrivi(Path.Combine(sr, "userdata", acc, "config", "localconfig.vdf"),
                "\"UserLocalConfigStore\" { \"Software\" { \"Valve\" { \"Steam\" { \"apps\" { \"730\" { \"LastPlayed\" \"1700000000\" \"Playtime\" \"90\" } \"440\" { } } } } } }");
            Directory.CreateDirectory(Path.Combine(sr, "userdata", acc, "570"));
            Scrivi(Path.Combine(sr, "appcache", "librarycache", "220_library_600x900.jpg"), "x");
            Verifica("account, ore, ultima partita e giochi posseduti mai avviati", () =>
            {
                var u = SteamLocale.Utente(pc)!;
                var g = SteamLocale.Giochi(pc);
                return u.Nome == "Prova" && g.Count == 4 && g["730"].Minuti == 90 && g["730"].Ultima == DateTimeOffset.FromUnixTimeSeconds(1700000000).LocalDateTime
                    && g["440"].Minuti == 0 && g["440"].Ultima == null && g.ContainsKey("570") && g.ContainsKey("220");
            });

            string dati = Path.Combine(d, "dati");
            Verifica("ore di Steam: vale il numero più alto, anche nel totale", () =>
            {
                Scrivi(Path.Combine(dati, "stats.json"), "{\"games\":{\"steam:730\":60,\"steam:440\":100,\"epic:x\":30},\"last\":{\"steam:730\":\"2027-01-01T10:00:00Z\"}}");
                var ore = SteamLocale.Giochi(pc);
                var l = new List<Gioco> { G("steam:730", "Steam", "a"), G("steam:440", "Steam", "b"), G("epic:x", "Epic", "c") };
                Libreria.AggiungiOre(l, dati, ore);
                return l[0].Secondi == 5400 && l[1].Secondi == 100 && l[2].Secondi == 30 && l[0].Ultima == new DateTime(2027, 1, 1, 10, 0, 0, DateTimeKind.Utc).ToLocalTime()
                    && Libreria.Totali(dati, ore).Secondi == 5400 + 100 + 30 && Libreria.Totali(dati).Secondi == 190;
            });
        });
        ConCartella(d =>
        {
            var percorsi = new Percorsi(d);
            var json = new FileJson(percorsi, new Diario(percorsi));
            var rete = new ReteFinta();
            var adesso = new DateTime(2027, 1, 2, 12, 0, 0);
            var steam = new SincronizzaSteam(percorsi, json, rete, () => adesso);
            var giochi = new Dictionary<string, DatiSteam>
            {
                ["730"] = new DatiSteam(90, null), ["440"] = new DatiSteam(0, null), ["570"] = new DatiSteam(0, null), ["220"] = new DatiSteam(0, null),
            };
            var archivio = ArchivioLibreria.Carica(json, percorsi);
            archivio.Trovati.Add(new Dictionary<string, object?> { ["Id"] = "steam:570", ["Name"] = "Installato", ["Source"] = "Steam" });
            var daFare = steam.AggiornaPosseduti(giochi, archivio);
            Verifica("posseduti: da controllare i più giocati per primi, senza quelli installati", () => string.Join(",", daFare) == "730,220,440" && archivio.Posseduti.Count == 0);

            rete.Risposta = u => IdRichiesto(u) switch { "730" => Scheda("730", "Uno"), "440" => Scheda("440", "Colonna sonora", "music"), _ => "{\"220\":{\"success\":false}}" };
            var e = steam.ScaricaNomi(daFare);
            Verifica("nomi scaricati e salvati, senza immagini", () => e.Scaricati == 3 && !e.SteamNonRisponde && !Directory.Exists(percorsi.Immagini)
                && NomiSteam.Carica(json, percorsi).Nome("730") == "Uno" && NomiSteam.Carica(json, percorsi).Descrizione("730") == "Uno & due");
            daFare = steam.AggiornaPosseduti(giochi, archivio);
            Verifica("elenco da installare: solo giochi veri, salvato come la 3.6", () =>
            {
                var l = Libreria.Leggi(percorsi.LibrerieSalvate);
                var k = ArchivioLibreria.Carica(json, percorsi);
                return daFare.Count == 0 && k.Posseduti.Count == 1 && (bool)k.Posseduti[0]["Installed"]! == false && l.Single(g => g.Id == "steam:730").Installato == false;
            });
            Verifica("Steam non leggibile: l'elenco resta quello di prima", () =>
            {
                steam.AggiornaPosseduti(new Dictionary<string, DatiSteam>(), archivio);
                return archivio.Posseduti.Count == 1;
            });
            Verifica("Steam non risponde: si ferma al primo e non segna niente", () =>
            {
                rete.Richieste.Clear(); rete.Risposta = _ => null;
                var r = steam.ScaricaNomi(new[] { "1", "2", "3" });
                return r.SteamNonRisponde && r.Scaricati == 0 && rete.Richieste.Count == 1 && NomiSteam.Carica(json, percorsi).Nome("1") == "";
            });

            var installati = new List<Gioco> { G("steam:570", "Steam", "Installato"), G("epic:x", "Epic", "altro") };
            var posseduti = new List<Gioco> { G("steam:730", "Steam", "Uno") };
            rete.Richieste.Clear(); rete.Risposta = u => Scheda(IdRichiesto(u), "Gioco " + IdRichiesto(u));
            Verifica("immagini: complete per gli installati, solo la copertina per gli altri", () =>
            {
                var r = steam.ScaricaImmagini(installati, posseduti);
                return r.Scaricati == 2 && File.Exists(Path.Combine(percorsi.Immagini, "570_header.jpg")) && File.Exists(Path.Combine(percorsi.Immagini, "570_bg.jpg"))
                    && File.Exists(Path.Combine(percorsi.Immagini, "730_header.jpg")) && !File.Exists(Path.Combine(percorsi.Immagini, "730_bg.jpg"))
                    && !Directory.GetFiles(percorsi.Immagini, "*.tmp").Any();
            });
            Verifica("non riprova prima di due settimane", () =>
            {
                rete.Richieste.Clear();
                steam.ScaricaImmagini(installati, posseduti);
                bool niente = rete.Richieste.Count == 0;
                adesso = adesso.AddDays(15);
                steam.ScaricaImmagini(installati, posseduti);
                return niente && rete.Richieste.Count > 0;
            });
            Verifica("al massimo 20 per volta, e dice se ne restano", () =>
            {
                var tanti = Enumerable.Range(1000, 25).Select(i => G("steam:" + i, "Steam", "g")).ToList();
                var r = steam.ScaricaImmagini(tanti, new Gioco[0]);
                return r.Scaricati == 20 && r.Altri;
            });
        });
        ConCartella(d =>
        {
            var percorsi = new Percorsi(d);
            var json = new FileJson(percorsi, new Diario(percorsi));
            var rete = new ReteFinta();
            var steam = new SincronizzaSteam(percorsi, json, rete, () => new DateTime(2027, 1, 2));
            rete.Risposta = _ => "{\"response\":{\"store_items\":["
                + "{\"appid\":11,\"assets\":{\"asset_url_format\":\"steam/apps/11/${FILENAME}?t=5\",\"library_capsule\":\"abc/library_capsule.jpg\"}},"
                + "{\"appid\":12,\"assets\":{\"asset_url_format\":\"steam/apps/12/${FILENAME}?t=5\"}},"
                + "{\"appid\":13,\"assets\":{\"asset_url_format\":\"steam/apps/13/${FILENAME}?t=5\",\"library_capsule\":\"vuota.jpg\"}},"
                + "{\"appid\":14,\"assets\":{\"asset_url_format\":\"steam/apps/14/${FILENAME}?t=5\",\"library_capsule\":\"rotta.jpg\"}}]}}";
            var giochi = new[] { "11", "12", "13", "14" }.Select(i => G("steam:" + i, "Steam", "g")).Concat(new[] { G("epic:x", "Epic", "e") }).ToList();
            Verifica("copertina verticale salvata dal suo indirizzo esatto, riquadro vuoto scartato", () =>
            {
                var r = steam.ScaricaVerticali(giochi);
                return r.Scaricati == 1 && File.Exists(Path.Combine(percorsi.Immagini, "11_portrait.jpg")) && Directory.GetFiles(percorsi.Immagini).Length == 1
                    && rete.Richieste.Contains("https://shared.steamstatic.com/store_item_assets/steam/apps/11/abc/library_capsule.jpg?t=5");
            });
            Verifica("una prova sola per apertura; senza rete non segna niente", () =>
            {
                rete.Richieste.Clear();
                steam.ScaricaVerticali(giochi);
                bool niente = rete.Richieste.Count == 0;
                rete.Risposta = _ => null;
                return niente && new SincronizzaSteam(percorsi, json, rete, () => new DateTime(2027, 1, 2)).ScaricaVerticali(giochi).SteamNonRisponde;
            });
        });
    }
}
