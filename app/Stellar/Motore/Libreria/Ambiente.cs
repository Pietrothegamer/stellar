using System;
using System.Collections.Generic;
using System.IO;
using System.Reflection;
using System.Security;
using Microsoft.Win32;

namespace Stellar;

// Quello che i negozi chiedono a Windows. Nelle prove si passano versioni finte.
public enum Radice { Utente, Macchina, Classi }

public interface IRegistro
{
    // null se la chiave o il valore non ci sono; nome "" = valore predefinito
    string? Valore(Radice radice, string chiave, string nome);
    IReadOnlyList<string> Sottochiavi(Radice radice, string chiave);
}

public sealed class AppMenu
{
    public AppMenu(string nome, string id) { Nome = nome; Id = id; }
    public string Nome { get; }
    public string Id { get; }   // per le app del Microsoft Store: famiglia!applicazione
}

public interface IMenuStart { IReadOnlyList<AppMenu> Elenco(); }

public sealed class Ambiente
{
    public Ambiente(IRegistro registro, IMenuStart menu, string datiComuni, string programmi, string programmiX86)
    { Registro = registro; Menu = menu; DatiComuni = datiComuni; Programmi = programmi; ProgrammiX86 = programmiX86; }

    public static Ambiente Questo() => new Ambiente(new RegistroWindows(), new MenuStartWindows(),
        Environment.GetFolderPath(Environment.SpecialFolder.CommonApplicationData),
        Environment.GetFolderPath(Environment.SpecialFolder.ProgramFiles),
        Environment.GetFolderPath(Environment.SpecialFolder.ProgramFilesX86));

    public IRegistro Registro { get; }
    public IMenuStart Menu { get; }
    public string DatiComuni { get; }
    public string Programmi { get; }
    public string ProgrammiX86 { get; }
}

// Solo lettura, sempre nella vista a 64 bit
internal sealed class RegistroWindows : IRegistro
{
    public string? Valore(Radice radice, string chiave, string nome) => Apri(radice, chiave, k => k.GetValue(nome)?.ToString(), null);
    public IReadOnlyList<string> Sottochiavi(Radice radice, string chiave) => Apri<IReadOnlyList<string>>(radice, chiave, k => k.GetSubKeyNames(), new string[0]);

    static T Apri<T>(Radice radice, string chiave, Func<RegistryKey, T> leggi, T assente)
    {
        var alveare = radice == Radice.Utente ? RegistryHive.CurrentUser : radice == Radice.Macchina ? RegistryHive.LocalMachine : RegistryHive.ClassesRoot;
        try
        {
            using var b = RegistryKey.OpenBaseKey(alveare, RegistryView.Registry64);
            using var k = b.OpenSubKey(chiave);
            return k == null ? assente : leggi(k);
        }
        catch (Exception e) when (e is SecurityException or UnauthorizedAccessException or IOException) { return assente; }
    }
}

// La cartella "Applicazioni" di Windows: gli stessi nomi del menu Start. Richiede circa 2 secondi.
internal sealed class MenuStartWindows : IMenuStart
{
    public IReadOnlyList<AppMenu> Elenco()
    {
        var shell = Activator.CreateInstance(Type.GetTypeFromProgID("Shell.Application", true)!)!;
        var voci = Chiedi(Chiedi(shell, "NameSpace", "shell:AppsFolder"), "Items");
        var l = new List<AppMenu>();
        int n = (int)Chiedi(voci, "Count");
        for (int i = 0; i < n; i++)
        {
            var v = Chiedi(voci, "Item", i);
            l.Add(new AppMenu((string)Chiedi(v, "Name"), (string)Chiedi(v, "Path")));
        }
        return l;
    }

    static object Chiedi(object o, string nome, params object[] argomenti) =>
        o.GetType().InvokeMember(nome, BindingFlags.GetProperty | BindingFlags.InvokeMethod, null, o, argomenti)!;
}
