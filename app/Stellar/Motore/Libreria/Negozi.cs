using System;
using System.Collections.Generic;
using System.IO;
using System.Security.Cryptography;
using System.Text;

namespace Stellar;

// Una fonte di giochi installati
public interface INegozio
{
    string Nome { get; }
    // cambia quando cambiano i file o le voci di installazione: se è uguale non serve rileggere
    string Impronta();
    List<Gioco> Leggi();
}

public static class Negozi
{
    public static IReadOnlyList<INegozio> Tutti(Ambiente pc, IEnumerable<string> cartelleExtra) => new INegozio[]
    {
        new NegozioSteam(pc), new NegozioEpic(pc), new NegozioGog(pc), new NegozioXbox(pc),
        new NegozioEa(pc), new NegozioUbisoft(pc), new CartelleExtra(cartelleExtra),
    };

    internal static string Impronta(IEnumerable<string> voci)
    {
        using var sha = SHA256.Create();
        return BitConverter.ToString(sha.ComputeHash(Encoding.UTF8.GetBytes(string.Join("|", voci)))).Replace("-", "").Substring(0, 16);
    }

    // nomi, grandezze e date
    internal static IEnumerable<string> File_(string cartella, string modello)
    {
        if (!Directory.Exists(cartella)) yield break;
        foreach (var f in new DirectoryInfo(cartella).GetFiles(modello))
            yield return $"{f.Name} {f.Length} {f.LastWriteTimeUtc.Ticks}";
    }

    internal static Gioco Nuovo(string id, string nome, string negozio, string avvio, string cartella, string eseguibile, string processo, string prova = "") =>
        new Gioco(id, nome, negozio, true) { Avvio = avvio, Cartella = cartella, Eseguibile = eseguibile, Processo = processo, Prova = prova };
}
