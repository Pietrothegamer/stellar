using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using D = System.Collections.Generic.Dictionary<string, object?>;

namespace Stellar;

public sealed class NegozioEpic : INegozio
{
    readonly string schede;
    public NegozioEpic(Ambiente pc) { schede = Path.Combine(pc.DatiComuni, "Epic", "EpicGamesLauncher", "Data", "Manifests"); }
    public string Nome => "Epic";
    public string Impronta() => Negozi.Impronta(Negozi.File_(schede, "*.item"));

    public List<Gioco> Leggi()
    {
        var giochi = new List<Gioco>();
        if (!Directory.Exists(schede)) return giochi;
        foreach (string scheda in Directory.GetFiles(schede, "*.item"))
        {
            try
            {
                if (Json.Leggi(File.ReadAllText(scheda)) is D j && Gioco_(j, scheda) is { } g) giochi.Add(g);
            }
            // una scheda rovinata non ferma le altre
            catch (Exception e) when (e is IOException or UnauthorizedAccessException or ArgumentException or InvalidOperationException) { }
        }
        return giochi;
    }

    Gioco? Gioco_(D j, string scheda)
    {
        string nome = Json.Testo(j, "DisplayName"), app = Json.Testo(j, "AppName"), principale = Json.Testo(j, "MainGameAppName");
        if (nome.Length == 0 || app.Length == 0) return null;
        if (principale.Length > 0 && !principale.Equals(app, StringComparison.OrdinalIgnoreCase)) return null;   // contenuto aggiuntivo
        if (Json.Booleano(j, "bIsIncompleteInstall")) return null;   // scaricamento non finito
        string cartella = Json.Testo(j, "InstallLocation"), avvio = Json.Testo(j, "LaunchExecutable"), exe;
        if (cartella.Length == 0 || !Directory.Exists(cartella)) return null;
        if (avvio.Length > 0)
        {
            exe = Path.Combine(cartella, avvio);
            if (!File.Exists(exe)) return null;
        }
        else
        {
            // senza programma di avvio può essere un componente di Unreal: tengo solo i giochi
            if (!Json.Elenco(j, "AppCategories").OfType<string>().Contains("games", StringComparer.OrdinalIgnoreCase)) return null;
            exe = CercaEseguibile.Trova(cartella, nome);
            if (exe.Length == 0) return null;
        }
        return Negozi.Nuovo("epic:" + app, nome, Nome, $"com.epicgames.launcher://apps/{app}?action=launch&silent=true", cartella, exe, Path.GetFileNameWithoutExtension(exe), scheda);
    }
}
