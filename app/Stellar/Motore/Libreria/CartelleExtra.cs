using System.Collections.Generic;
using System.IO;
using System.Linq;

namespace Stellar;

// Cartelle scelte nelle impostazioni: ogni sottocartella con un .exe diventa un gioco
public sealed class CartelleExtra : INegozio
{
    readonly List<string> cartelle;
    public CartelleExtra(IEnumerable<string> cartelle) { this.cartelle = cartelle.Where(c => c.Length > 0).ToList(); }
    public string Nome => "Extra";

    // nomi e non date: Windows aggiorna in ritardo la data delle cartelle e sembrerebbero cambiate
    public string Impronta() => Negozi.Impronta(cartelle.SelectMany(c => new[] { c }.Concat(Sotto(c).Select(s =>
        Path.GetFileName(s) + ":" + string.Join("/", Directory.EnumerateFileSystemEntries(s).Select(Path.GetFileName).OrderBy(n => n))))));

    public List<Gioco> Leggi()
    {
        var giochi = new List<Gioco>();
        foreach (string sotto in cartelle.SelectMany(Sotto))
        {
            string nome = Path.GetFileName(sotto), exe = CercaEseguibile.Trova(sotto, nome);
            if (exe.Length == 0) continue;
            var g = Negozi.Nuovo("dir:" + exe.ToLowerInvariant(), nome, "Manuale", exe, sotto, exe, Path.GetFileNameWithoutExtension(exe));
            g.Extra = true;
            giochi.Add(g);
        }
        return giochi;
    }

    static string[] Sotto(string cartella) => Directory.Exists(cartella) ? Directory.GetDirectories(cartella) : new string[0];
}
