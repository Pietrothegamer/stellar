using System.Collections.Generic;
using System.IO;
using System.Linq;

namespace Stellar;

// GOG, EA e Ubisoft: il registro dice dove cercare, ma una voce vale solo se cartella e programma ci sono
public abstract class NegozioDaRegistro : INegozio
{
    protected readonly Ambiente pc;
    readonly string[] elenchi;
    protected NegozioDaRegistro(Ambiente pc, params string[] elenchi) { this.pc = pc; this.elenchi = elenchi; }
    public abstract string Nome { get; }
    public string Impronta() => Negozi.Impronta(elenchi.SelectMany(e => pc.Registro.Sottochiavi(Radice.Macchina, e)));

    public List<Gioco> Leggi() => elenchi
        .SelectMany(e => pc.Registro.Sottochiavi(Radice.Macchina, e).Select(voce => Gioco_(voce, campo => pc.Registro.Valore(Radice.Macchina, e + "\\" + voce, campo) ?? "")))
        .OfType<Gioco>().ToList();

    protected abstract Gioco? Gioco_(string voce, System.Func<string, string> valore);
}

public sealed class NegozioGog : NegozioDaRegistro
{
    public NegozioGog(Ambiente pc) : base(pc, @"SOFTWARE\WOW6432Node\GOG.com\Games", @"SOFTWARE\GOG.com\Games") { }
    public override string Nome => "GOG";

    protected override Gioco? Gioco_(string voce, System.Func<string, string> valore)
    {
        string nome = valore("gameName"), exe = valore("exe"), cartella = valore("path");
        if (nome.Length == 0 || !File.Exists(exe) || !Directory.Exists(cartella)) return null;
        return Negozi.Nuovo("gog:" + voce, nome, Nome, exe, cartella, exe, Path.GetFileNameWithoutExtension(exe));
    }
}

public sealed class NegozioEa : NegozioDaRegistro
{
    public NegozioEa(Ambiente pc) : base(pc, @"SOFTWARE\WOW6432Node\EA Games", @"SOFTWARE\EA Games") { }
    public override string Nome => "EA";

    protected override Gioco? Gioco_(string voce, System.Func<string, string> valore)
    {
        string cartella = valore("Install Dir"), nome = valore("DisplayName");
        if (cartella.Length == 0) return null;
        if (nome.Length == 0) nome = voce;
        string exe = CercaEseguibile.Trova(cartella, nome);
        return exe.Length == 0 ? null : Negozi.Nuovo("ea:" + voce, nome, Nome, exe, cartella.TrimEnd('\\'), exe, Path.GetFileNameWithoutExtension(exe));
    }
}

public sealed class NegozioUbisoft : NegozioDaRegistro
{
    public NegozioUbisoft(Ambiente pc) : base(pc, @"SOFTWARE\WOW6432Node\Ubisoft\Launcher\Installs") { }
    public override string Nome => "Ubisoft";

    protected override Gioco? Gioco_(string voce, System.Func<string, string> valore)
    {
        string cartella = valore("InstallDir").Replace('/', '\\').TrimEnd('\\');
        if (cartella.Length == 0) return null;
        string nome = Path.GetFileName(cartella), exe = CercaEseguibile.Trova(cartella, nome);
        return exe.Length == 0 ? null : Negozi.Nuovo("ubisoft:" + voce, nome, Nome, $"uplay://launch/{voce}/0", cartella, exe, Path.GetFileNameWithoutExtension(exe));
    }
}
