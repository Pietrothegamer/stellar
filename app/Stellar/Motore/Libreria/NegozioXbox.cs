using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Text.RegularExpressions;

namespace Stellar;

// I giochi Xbox stanno in XboxGames oppure hanno il file MicrosoftGame.config
public sealed class NegozioXbox : INegozio
{
    internal const string Pacchetti = @"Software\Classes\Local Settings\Software\Microsoft\Windows\CurrentVersion\AppModel\Repository\Packages";
    readonly Ambiente pc;
    public NegozioXbox(Ambiente pc) { this.pc = pc; }
    public string Nome => "Xbox";
    public string Impronta() => Negozi.Impronta(pc.Registro.Sottochiavi(Radice.Utente, Pacchetti));

    public List<Gioco> Leggi()
    {
        var giochi = new List<Gioco>();
        var visti = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
        IReadOnlyList<AppMenu>? menu = null;   // lento: si legge solo se c'è almeno un gioco
        foreach (string pacchetto in pc.Registro.Sottochiavi(Radice.Utente, Pacchetti))
        {
            // nome_versione_architettura_risorsa_editore
            string[] parti = pacchetto.Split('_');
            if (parti.Length < 2 || Regex.IsMatch(parti[0], @"^Microsoft\.(Gaming|Xbox)", RegexOptions.IgnoreCase)) continue;
            string cartella = pc.Registro.Valore(Radice.Utente, Pacchetti + "\\" + pacchetto, "PackageRootFolder") ?? "";
            if (cartella.Length == 0 || !Directory.Exists(cartella)) continue;
            if (cartella.IndexOf(@"\XboxGames\", StringComparison.OrdinalIgnoreCase) < 0 && !File.Exists(Path.Combine(cartella, "MicrosoftGame.config"))) continue;
            string famiglia = parti[0] + "_" + parti[parti.Length - 1];
            menu ??= pc.Menu.Elenco();
            var app = menu.FirstOrDefault(a => a.Id.StartsWith(famiglia + "!", StringComparison.OrdinalIgnoreCase));
            if (app == null || !visti.Add(famiglia)) continue;
            giochi.Add(Negozi.Nuovo("xbox:" + famiglia, app.Nome, Nome, @"shell:AppsFolder\" + app.Id, cartella, CercaEseguibile.Trova(cartella, app.Nome), ""));
        }
        return giochi;
    }
}
