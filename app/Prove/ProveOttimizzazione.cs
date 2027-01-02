using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using Stellar;

static partial class Prove
{
    sealed class Banco
    {
        public readonly Finto Pc = new Finto();
        public readonly Percorsi Percorsi;
        public readonly Diario Diario;
        public readonly FileJson Json;
        public readonly List<string> Detto = new List<string>();
        public Banco(string cartella)
        {
            Percorsi = new Percorsi(cartella);
            Diario = new Diario(Percorsi);
            Json = new FileJson(Percorsi, Diario);
            Diario.Messaggio += a => Detto.Add(a.Testo);
        }
        // oggetti nuovi ogni volta: come dopo aver riaperto Stellar
        public StatoRipristino Stato => new StatoRipristino(Json, Percorsi, Diario);
        public EsitoOttimizzazione Applica(OpzioniProfilo o, IReadOnlyList<ProgrammaSfondo>? programmi = null, string gioco = "", string piano = "") =>
            new Ottimizzatore(Pc.Pc, Stato, Diario).Applica(o, programmi ?? new ProgrammaSfondo[0], gioco, piano);
        public bool Annulla(bool riapri = false) => new Ripristino(Pc.Pc, Stato, Diario).Annulla(riapri);
        public RegolazioniWindows Regolazioni => new RegolazioniWindows(Pc.Pc, Json, Percorsi, Diario);
        public string TestoStato => File.Exists(Percorsi.Stato) ? File.ReadAllText(Percorsi.Stato) : "";
        public string Foto() => $"{Pc.Piano.Corrente}|{string.Join(",", Pc.Registro.Valori.OrderBy(x => x.Key).Select(x => x.Key + "=" + x.Value))}|" +
            string.Join(",", Pc.Aperti.OrderBy(p => p.Id).Select(p => p.Nome + ":" + p.Priorita));
    }

    static OpzioniProfilo Tutto() => new OpzioniProfilo { Power = true, Lower = true, GameMode = true, Dvr = true };
    static ProgrammaSfondo Prog(string nome, string azione) => new ProgrammaSfondo(nome, "Altro", azione);

    // una cartella e un PC finto con un po' di cose accese
    static Banco NuovoBanco(string cartella)
    {
        var b = new Banco(cartella);
        b.Pc.Registro.Valori["GameDVR_Enabled"] = 1;       // AppCaptureEnabled e AutoGameModeEnabled non ci sono
        b.Pc.Apri("Discord"); b.Pc.Apri("msedge", "AboveNormal"); b.Pc.Apri("msedge", "Idle");
        return b;
    }

    static void ProveOttimizzazione()
    {
        Console.WriteLine("Ottimizzazione");
        Prova("processi protetti: Windows, negozi, touchpad, antivirus, Stellar",
            new[] { "explorer", "DWM", "Steam", "SynTPEnh", "lghub", "MsMpEng", "Memory Compression", "voicemeeter8", "Stellar", "powershell" }.All(Protetti.Contiene)
            && !Protetti.Contiene("msedge") && !Protetti.Contiene("discord"));
        Prova("anti-cheat riconosciuti", new[] { "EasyAntiCheat", "BEService", "bedaisy", "vgc", "faceit", "eac_launcher", "javelin" }.All(Protetti.AntiCheat) && !Protetti.AntiCheat("steam"));

        ConCartella(c =>
        {
            var fs = new FileJson(new Percorsi(c), new Diario(new Percorsi(c)));
            var s = Impostazioni.Carica(fs, new Percorsi(c), new Diario(new Percorsi(c)));
            var bal = Profili.Opzioni("bal", s.Opzioni);
            var max = Profili.Opzioni("max", s.Opzioni);
            Prova("profilo Equilibrato", bal.Power && !bal.Close && bal.Lower && !bal.Ram && bal.GameMode && !bal.Dvr && !bal.PrioritaGioco && bal.Smart);
            Prova("profili Massime e Nessuna", max.Power && max.Close && max.Lower && max.Ram && max.GameMode && max.Dvr && max.PrioritaGioco && max.Smart && !Profili.Opzioni("none", s.Opzioni).Qualcosa);
            var t = Profili.Turbo();
            Prova("prestazioni elevate senza gioco: non chiude programmi", t.Power && t.Lower && t.GameMode && !t.Close && !t.Ram && !t.Dvr);
            Prova("rileva il profilo dalle scelte", Profili.Rileva(s.Opzioni) == "max");
            Profili.Applica("bal", s);
            Prova("applica un profilo alle impostazioni", s.Profilo == "bal" && Profili.Rileva(s.Opzioni) == "bal" && !s.Opzioni.Close);
            s.Opzioni.Ram = true;
            Prova("scelte diverse: personalizzato", Profili.Rileva(s.Opzioni) == "custom" && Profili.Opzioni("custom", s.Opzioni).Ram);
            Prova("gioco senza profilo suo: vale quello generale", Profili.DelGioco(s, "steam:1") == "global" && Profili.PerGioco(s, "steam:1").Ram);
            s.ImpostaProfiloGioco("steam:1", "none");
            Prova("profilo scelto per il gioco", Profili.DelGioco(s, "steam:1") == "none" && !Profili.PerGioco(s, "steam:1").Qualcosa);
            Prova("nomi dei profili", Profili.Etichetta("max") == "Massime prestazioni" && Profili.Etichetta("global") == "Come la pagina Ottimizzazioni");
        });

        ConCartella(c =>
        {
            var b = NuovoBanco(c); string prima = b.Foto();
            var e = b.Applica(Tutto(), new[] { Prog("msedge.exe", "lower"), Prog("Discord", "lower") });
            Prova("ottimizzazione applicata", b.Pc.Piano.Corrente == Ottimizzatore.PianoElevate && b.Pc.Registro.Valori["AutoGameModeEnabled"] == 1
                && b.Pc.Registro.Valori["GameDVR_Enabled"] == 0 && b.Pc.Registro.Valori["AppCaptureEnabled"] == 0
                && b.Pc.Aperti.Count(p => p.Priorita == "BelowNormal") == 2 && b.Pc.Aperti.Count(p => p.Priorita == "Idle") == 1);
            Prova("conta solo quello che è riuscito", e.Riuscite == 5 && e.Fallite == 0 && e.PianoPrestazioni == Ottimizzatore.PianoElevate);
            Prova("lo stato resta sul disco", b.Stato.Pendente);
            Prova("ripristino completo", b.Annulla() && b.Foto() == prima);
            Prova("dopo il ripristino niente state.json né .bak", !File.Exists(b.Percorsi.Stato) && !File.Exists(b.Percorsi.Stato + ".bak"));
        });

        // ogni modifica deve trovare già sul disco il valore di prima
        ConCartella(c =>
        {
            var b = NuovoBanco(c); var mancanti = new List<string>(); var visti = 0;
            b.Pc.PrimaDi = cosa =>
            {
                visti++;
                string s = b.TestoStato;
                bool ok = cosa == "piano" ? s.Contains(PianoFinto.Bilanciato)
                    : cosa == "registro AutoGameModeEnabled" ? s.Contains("\"gamemode\":\"absent\"")
                    : cosa.StartsWith("registro ") ? s.Contains("\"dvr\"") && s.Contains("\"a\":\"absent\"")
                    : cosa == "priorità" ? s.Contains("\"lowered\"") && (s.Contains("\"name\":\"msedge\"") || s.Contains("\"name\":\"Discord\""))
                    : s.Contains("\"closed\"");
                if (!ok) mancanti.Add(cosa);
            };
            b.Applica(Tutto(), new[] { Prog("msedge", "lower"), Prog("Discord", "lower") });
            Prova("lo stato è salvato PRIMA di ogni modifica", visti == 6 && mancanti.Count == 0);
        });

        // chiusura improvvisa prima e dopo ogni singola modifica
        foreach (bool primaDiCambiare in new[] { true, false })
        {
            var rotti = new List<int>(); int crolli = 0;
            for (int n = 1; n <= 8; n++)
                ConCartella(c =>
                {
                    var b = NuovoBanco(c); b.Pc.Apri("Spotify"); b.Pc.Apri("OneDrive");
                    string prima = b.Foto();
                    b.Pc.AMorte = n; b.Pc.PrimaDiCambiare = primaDiCambiare;
                    var tutto = Tutto(); tutto.Close = true;
                    try { b.Applica(tutto, new[] { Prog("msedge", "lower"), Prog("Discord", "lower"), Prog("Spotify", "close"), Prog("OneDrive", "kill") }); }
                    catch (Crollo) { crolli++; }
                    b.Pc.AMorte = int.MaxValue;
                    b.Annulla(riapri: false);
                    // i programmi chiusi non si riaprono in questa prova: si confronta tutto il resto
                    string SenzaChiusi(string foto) => foto.Replace(",Spotify:Normal", "").Replace(",OneDrive:Normal", "");
                    if (SenzaChiusi(b.Foto()) != SenzaChiusi(prima) || b.Stato.Pendente) rotti.Add(n);
                });
            Prova($"chiusura improvvisa {(primaDiCambiare ? "prima" : "dopo")} di ognuna delle modifiche: tutto torna come prima", rotti.Count == 0 && crolli == 8);
        }

        ConCartella(c =>
        {
            var b = NuovoBanco(c); string prima = b.Foto();
            b.Applica(Tutto(), new[] { Prog("Discord", "lower") });
            b.Applica(Tutto(), new[] { Prog("Discord", "lower"), Prog("msedge", "lower") });
            b.Annulla();
            Prova("due ottimizzazioni di fila: si torna ai valori di partenza", b.Foto() == prima);
        });

        ConCartella(c =>
        {
            var b = NuovoBanco(c); string prima = b.Foto();
            b.Applica(Tutto(), new[] { Prog("Discord", "lower") });
            b.Pc.Piano.Negato = true; b.Pc.Registro.Negati.Add("GameDVR_Enabled");
            bool tutto = b.Annulla();
            Prova("ripristino parziale: quello che non riesce resta da rifare", !tutto && b.Stato.Pendente);
            b.Pc.Piano.Negato = false; b.Pc.Registro.Negati.Clear();
            Prova("al tentativo dopo si completa", b.Annulla() && b.Foto() == prima && !b.Stato.Pendente);
        });

        ConCartella(c =>
        {
            var b = NuovoBanco(c);
            b.Applica(Tutto());
            b.Pc.Piano.Piani.Remove(PianoFinto.Bilanciato);
            Prova("piano di prima cancellato: non resta da ripristinare per sempre", b.Annulla() && !b.Stato.Pendente && b.Detto.Any(t => t.Contains("non esiste più")));
        });

        ConCartella(c =>
        {
            var b = NuovoBanco(c); string prima = b.Foto();
            Directory.CreateDirectory(b.Percorsi.Stato);   // lo stato non si può scrivere
            var e = b.Applica(Tutto(), new[] { Prog("Discord", "lower"), Prog("msedge", "kill") });
            Prova("se lo stato non si salva non si tocca niente", b.Foto() == prima && b.Pc.Modifiche == 0 && e.Riuscite == 0 && e.Fallite > 0);
        });

        ConCartella(c =>
        {
            var b = NuovoBanco(c); b.Pc.Piano.Piani = new List<string> { PianoFinto.Bilanciato };
            var e = b.Applica(new OpzioniProfilo { Power = true });
            Prova("piano prestazioni assente: lo crea una volta", e.Riuscite == 1 && b.Pc.Piano.Corrente == e.PianoPrestazioni && e.PianoPrestazioni != null);
            b.Annulla();
            b.Applica(new OpzioniProfilo { Power = true }, piano: e.PianoPrestazioni!);
            Prova("riusa il piano già creato", b.Pc.Piano.Piani.Count == 2);
        });
        ConCartella(c =>
        {
            var b = NuovoBanco(c); b.Pc.Piano.Piani = new List<string> { PianoFinto.Bilanciato }; b.Pc.Piano.SenzaDuplicati = true;
            var e = b.Applica(new OpzioniProfilo { Power = true });
            Prova("PC senza piano prestazioni: resta quello attuale", e.Fallite == 1 && b.Pc.Piano.Corrente == PianoFinto.Bilanciato && !b.Stato.Pendente);
        });
        ConCartella(c =>
        {
            var b = NuovoBanco(c); b.Pc.Registro.Negati.Add("AutoGameModeEnabled"); b.Pc.Piano.Negato = true;
            var e = b.Applica(new OpzioniProfilo { Power = true, GameMode = true });
            Prova("modifica negata: contata e non segnata", e.Fallite == 2 && e.Riuscite == 0 && !b.Stato.Pendente);
        });

        ConCartella(c =>
        {
            var b = NuovoBanco(c);
            var gioco = b.Pc.Apri("bf6"); var cheat = b.Pc.Apri("faceit"); var steam = b.Pc.Apri("steam");
            b.Applica(new OpzioniProfilo { Close = true, Lower = true }, new[] { Prog("bf6", "kill"), Prog("faceit", "kill"), Prog("steam", "lower") }, "BF6");
            Prova("gioco, anti-cheat e protetti non si toccano", b.Pc.Aperti.Contains(gioco) && b.Pc.Aperti.Contains(cheat) && steam.Priorita == "Normal"
                && b.Detto.Count(t => t.Contains("protetto")) == 3);
        });

        ConCartella(c =>
        {
            var b = NuovoBanco(c);
            b.Pc.Apri("Spotify"); var lento = b.Pc.Apri("lento"); b.Pc.Ostinati.Add("lento");
            var e = b.Applica(new OpzioniProfilo { Close = true }, new[] { Prog("Spotify", "close"), Prog("lento", "close"), Prog("assente", "close") });
            Prova("chiude chi si chiude, senza forzare gli altri", b.Pc.PerNome("Spotify").Count == 0 && b.Pc.Aperti.Contains(lento) && e.Riuscite == 1 && e.Fallite == 1);
            b.Annulla(riapri: true);
            Prova("riapre solo chi si è chiuso, mai un secondo", b.Pc.Avviati.SequenceEqual(new[] { @"C:\finto\Spotify.exe" }) && b.Pc.PerNome("lento").Count == 1);
        });
        ConCartella(c =>
        {
            var b = NuovoBanco(c); b.Pc.Apri("lento"); b.Pc.Ostinati.Add("lento");
            b.Applica(new OpzioniProfilo { Close = true }, new[] { Prog("lento", "close") });
            b.Pc.Aperti.RemoveAll(p => p.Nome == "lento");
            b.Annulla(riapri: true);
            Prova("programma che si chiude dopo: a fine partita si riapre", b.Pc.PerNome("lento").Count == 1);
        });
        ConCartella(c =>
        {
            var b = NuovoBanco(c); b.Pc.Apri("OneDrive"); b.Pc.Apri("Spotify");
            b.Applica(new OpzioniProfilo { Close = true }, new[] { Prog("OneDrive", "close"), Prog("Spotify", "kill") });
            Prova("OneDrive si chiude con il suo comando", b.Pc.Avviati.Contains(@"C:\finto\OneDrive.exe /shutdown") && b.Pc.PerNome("Spotify").Count == 0);
            b.Pc.Avviati.Clear();
            b.Pc.Aperti.RemoveAll(p => p.Nome == "OneDrive");
            b.Annulla(riapri: false);
            Prova("senza «riapri» non riapre niente", b.Pc.Avviati.Count == 0 && !b.Stato.Pendente);
        });

        ConCartella(c =>
        {
            var b = NuovoBanco(c);
            var d = b.Pc.Aperti.First(p => p.Nome == "Discord");
            b.Applica(new OpzioniProfilo { Lower = true }, new[] { Prog("Discord", "lower") });
            d.Avvio++;   // stesso numero, programma diverso
            b.Annulla();
            Prova("priorità: solo al processo giusto", d.Priorita == "BelowNormal" && !b.Stato.Pendente);
        });

        ConCartella(c =>
        {
            var b = NuovoBanco(c);
            b.Pc.Apri("piccolo").Memoria = 10L << 20; b.Pc.Apri("grosso"); b.Pc.Apri("explorer"); b.Pc.Apri("vgc"); b.Pc.Apri("mio");
            b.Applica(new OpzioniProfilo { Ram = true }, gioco: "mio");
            Prova("RAM: salta piccoli, protetti, anti-cheat e gioco", b.Pc.Svuotati.Contains("grosso") && !new[] { "piccolo", "explorer", "vgc", "mio" }.Any(b.Pc.Svuotati.Contains) && !b.Stato.Pendente);
        });

        // state.json scritto dalla 3.6 (turbo o partita), con i campi come li scrive PowerShell
        ConCartella(c =>
        {
            var b = NuovoBanco(c);
            var d = b.Pc.Aperti.First(p => p.Nome == "Discord"); d.Priorita = "BelowNormal";
            var m = b.Pc.Aperti.First(p => p.Nome == "msedge"); m.Priorita = "BelowNormal";
            b.Pc.Piano.Corrente = Ottimizzatore.PianoElevate;
            b.Pc.Registro.Valori["AutoGameModeEnabled"] = 1; b.Pc.Registro.Valori["GameDVR_Enabled"] = 0; b.Pc.Registro.Valori["AppCaptureEnabled"] = 0;
            Scrivi(b.Percorsi.Stato, "{\"restore\":{\"plan\":\"" + PianoFinto.Bilanciato + "\",\"perfPlan\":\"x\",\"gamemode\":\"absent\",\"dvr\":{\"g\":\"1\",\"a\":\"absent\"},"
                + "\"lowered\":[{\"id\":" + d.Id + ",\"name\":\"Discord\",\"prio\":\"Normal\",\"start\":\"" + d.Avvio + "\"}],"
                + "\"closed\":{\"name\":\"Spotify\",\"path\":\"C:\\\\finto\\\\Spotify.exe\"},"
                + "\"smart\":[{\"id\":" + m.Id + ",\"name\":\"msedge\",\"prio\":\"AboveNormal\",\"start\":\"" + m.Avvio + "\"}],\"done\":5,\"failed\":0},"
                + "\"session\":{\"id\":\"steam:10\",\"name\":\"Gioco\",\"pid\":4242,\"proc\":\"bf6\"}}");
            Prova("legge lo state.json della 3.6", b.Stato.Pendente && b.Annulla(riapri: true));
            Prova("ripristina tutto quello scritto dalla 3.6", b.Pc.Piano.Corrente == PianoFinto.Bilanciato && !b.Pc.Registro.Valori.ContainsKey("AutoGameModeEnabled")
                && b.Pc.Registro.Valori["GameDVR_Enabled"] == 1 && !b.Pc.Registro.Valori.ContainsKey("AppCaptureEnabled")
                && d.Priorita == "Normal" && m.Priorita == "AboveNormal" && b.Pc.PerNome("Spotify").Count == 1);
            Prova("la partita segnata nello stato si conserva", b.TestoStato.Contains("steam:10") && !b.TestoStato.Contains("lowered") && !b.Stato.Pendente);
        });

        ConCartella(c =>
        {
            var b = NuovoBanco(c); string prima = b.Foto();
            b.Applica(Tutto(), new[] { Prog("Discord", "lower") });
            File.WriteAllText(b.Percorsi.Stato, "{ rott");
            b.Annulla();
            Prova("state.json rovinato: recupera dalla copia", b.Pc.Piano.Corrente == PianoFinto.Bilanciato && b.Pc.Registro.Valori["GameDVR_Enabled"] == 1);
        });
        ConCartella(c =>
        {
            var b = NuovoBanco(c); Scrivi(b.Percorsi.Stato, "boh"); string prima = b.Foto();
            Prova("state.json illeggibile: avvisa, non tocca niente e lo mette da parte", !b.Annulla() && b.Foto() == prima && !b.Stato.Pendente
                && File.Exists(b.Percorsi.Stato + ".rovinato"));
            Prova("senza niente da ripristinare va bene", b.Annulla() && b.Foto() == prima);
        });

        // regolazioni di Windows: si tolgono spegnendo l'interruttore
        ConCartella(c =>
        {
            var b = NuovoBanco(c); var r = b.Regolazioni;
            var mancanti = 0;
            b.Pc.PrimaDi = cosa => { if (!File.Exists(b.Percorsi.Regolazioni)) mancanti++; };
            Prova("accelerazione del mouse spenta", r.Accelerazione(true) && r.AccelerazioneSpenta && b.Pc.Parametri.ValoriMouse.SequenceEqual(new[] { 0, 0, 0 }));
            Prova("animazioni e trasparenze spente", r.Animazioni(true) && r.AnimazioniRidotte && r.Trasparenze(true) && r.TrasparenzeSpente);
            Prova("il valore di prima è salvato PRIMA di cambiarlo", mancanti == 0);
            b.Pc.PrimaDi = null;
            r.Accelerazione(true);   // due volte: non deve salvare "spento" come valore di prima
            var dopo = b.Regolazioni;   // come dopo aver riaperto Stellar
            Prova("riaccendendo torna il valore di prima, non quello di fabbrica", dopo.Accelerazione(false) && b.Pc.Parametri.ValoriMouse.SequenceEqual(new[] { 4, 12, 1 }));
            Prova("animazioni e trasparenze come prima", dopo.Animazioni(false) && b.Pc.Parametri.Animate && dopo.Trasparenze(false) && !b.Pc.Registro.Valori.ContainsKey("EnableTransparency"));
            b.Pc.Parametri.ValoriMouse = new[] { 0, 0, 0 };
            Prova("spento dalla 3.6 (niente di salvato): torna il valore di Windows", dopo.Accelerazione(false) && b.Pc.Parametri.ValoriMouse.SequenceEqual(new[] { 6, 10, 1 }));
        });
        ConCartella(c =>
        {
            var b = NuovoBanco(c); Directory.CreateDirectory(b.Percorsi.Regolazioni);
            Prova("se il valore di prima non si salva, non cambia", !b.Regolazioni.Accelerazione(true) && !b.Regolazioni.Trasparenze(true) && b.Pc.Modifiche == 0);
        });
        ConCartella(c =>
        {
            var b = NuovoBanco(c); b.Regolazioni.Accelerazione(true);
            Scrivi(Path.Combine(c, "settings.json"), "{}");
            var e = new Copie(b.Percorsi, b.Diario).Automatica(Path.Combine(c, "copie"), "prova", 5);
            Prova("le copie di sicurezza non portano lo stato di questo PC", e.Riuscito && !File.Exists(Path.Combine(e.Cartella, "regolazioni.json")) && File.Exists(Path.Combine(e.Cartella, "settings.json")));
        });
    }
}
