using System;
using System.Collections.Generic;
using System.Linq;

namespace Stellar;

public sealed class EsitoScansione
{
    public List<Gioco> Giochi { get; } = new List<Gioco>();
    public List<string> Errori { get; } = new List<string>();    // negozi che non si sono letti
    public List<string> Letti { get; } = new List<string>();     // negozi riletti perché cambiati
    public List<string> Spariti { get; internal set; } = new List<string>();   // nomi dei giochi che non ci sono più
    public Dictionary<string, string> Impronte { get; } = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase);
}

// Va eseguita in secondo piano. Rilegge solo i negozi cambiati; gli altri giochi vengono ricontrollati uno per uno,
// così chi è stato disinstallato sparisce subito.
public static class Scansione
{
    // avanzamento: negozio in corso, passi finiti, passi totali
    public static EsitoScansione Esegui(IReadOnlyList<INegozio> negozi, IReadOnlyList<Gioco> vecchi, IReadOnlyDictionary<string, string> impronte, bool forza,
                                        Action<string, int, int>? avanzamento = null)
    {
        var r = new EsitoScansione();
        for (int i = 0; i < negozi.Count; i++)
        {
            var negozio = negozi[i];
            avanzamento?.Invoke(negozio.Nome, i, negozi.Count);
            var suoi = vecchi.Where(g => negozio.Nome == "Extra" ? g.Extra : g.Negozio == negozio.Nome).ToList();
            try
            {
                string impronta = negozio.Impronta();
                if (!forza && impronte.TryGetValue(negozio.Nome, out var prima) && prima == impronta)
                    r.Giochi.AddRange(suoi.Where(g => ControlloInstallato.Installato(g)));
                else
                {
                    r.Letti.Add(negozio.Nome);
                    r.Giochi.AddRange(negozio.Leggi());
                }
                r.Impronte[negozio.Nome] = impronta;
            }
            // qualunque errore di un negozio: si tengono i giochi che già si conoscevano e si va avanti con gli altri
            catch (Exception)
            {
                r.Errori.Add(negozio.Nome);
                r.Giochi.AddRange(suoi.Where(g => ControlloInstallato.Installato(g, true)));
            }
        }
        var ids = new HashSet<string>(r.Giochi.Select(g => g.Id), StringComparer.OrdinalIgnoreCase);
        r.Spariti = vecchi.Where(g => !ids.Contains(g.Id)).Select(g => g.Nome).ToList();
        return r;
    }

    // scansione e salvataggio in library.json. I giochi aggiunti a mano restano come sono.
    public static EsitoScansione Aggiorna(ArchivioLibreria archivio, IReadOnlyList<INegozio> negozi, bool forza, Action<string, int, int>? avanzamento = null)
    {
        var vecchi = archivio.Trovati.Concat(archivio.Manuali.Where(d => d.ContainsKey("Extra"))).Select(d => VociLibreria.Leggi(d, true)).ToList();
        var r = Esegui(negozi, vecchi, archivio.Impronte, forza, avanzamento);
        archivio.Trovati.Clear();
        archivio.Trovati.AddRange(r.Giochi.Where(g => !g.Extra).Select(VociLibreria.Scrivi));
        archivio.Manuali.RemoveAll(d => d.ContainsKey("Extra"));
        archivio.Manuali.AddRange(r.Giochi.Where(g => g.Extra).Select(VociLibreria.Scrivi));
        archivio.Impronte.Clear();
        foreach (var c in r.Impronte) archivio.Impronte[c.Key] = c.Value;
        archivio.LettaIl = Date.Scrivi(DateTime.Now);
        archivio.Salva();
        return r;
    }
}
