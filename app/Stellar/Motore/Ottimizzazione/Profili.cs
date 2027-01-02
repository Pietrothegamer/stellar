namespace Stellar;

public sealed class OpzioniProfilo
{
    public bool Power, Close, Lower, Ram, GameMode, Dvr, PrioritaGioco, Smart;
    public bool Qualcosa => Power || Close || Lower || Ram || GameMode || Dvr || PrioritaGioco || Smart;
}

// I profili: "max", "bal", "none", "custom"; per un gioco anche "global" (come la pagina Ottimizzazioni)
public static class Profili
{
    public static OpzioniProfilo Opzioni(string nome, Opzioni personalizzate) => nome switch
    {
        "max" => new OpzioniProfilo { Power = true, Close = true, Lower = true, Ram = true, GameMode = true, Dvr = true, PrioritaGioco = true, Smart = true },
        "bal" => new OpzioniProfilo { Power = true, Lower = true, GameMode = true, Smart = true },
        "none" => new OpzioniProfilo(),
        _ => new OpzioniProfilo
        {
            Power = personalizzate.Power, Close = personalizzate.Close, Lower = personalizzate.Lower, Ram = personalizzate.Ram,
            GameMode = personalizzate.GameMode, Dvr = personalizzate.Dvr, PrioritaGioco = personalizzate.PrioritaGioco, Smart = personalizzate.Smart,
        },
    };

    // "Modalità prestazioni elevate", senza gioco: non chiude niente
    public static OpzioniProfilo Turbo() => new OpzioniProfilo { Power = true, Lower = true, GameMode = true };

    public static string Etichetta(string nome) => nome switch
    {
        "max" => "Massime prestazioni",
        "bal" => "Equilibrato",
        "none" => "Nessuna ottimizzazione",
        "custom" => "Personalizzato",
        _ => "Come la pagina Ottimizzazioni",
    };

    // quale profilo corrisponde alle singole scelte
    public static string Rileva(Opzioni scelte)
    {
        foreach (string nome in new[] { "max", "bal" })
        {
            var p = Opzioni(nome, scelte);
            if (p.Power == scelte.Power && p.Close == scelte.Close && p.Lower == scelte.Lower && p.Ram == scelte.Ram
                && p.GameMode == scelte.GameMode && p.Dvr == scelte.Dvr && p.PrioritaGioco == scelte.PrioritaGioco && p.Smart == scelte.Smart) return nome;
        }
        return "custom";
    }

    public static void Applica(string nome, Impostazioni impostazioni)
    {
        var s = impostazioni.Opzioni;
        var p = Opzioni(nome, s);
        s.Power = p.Power; s.Close = p.Close; s.Lower = p.Lower; s.Ram = p.Ram;
        s.GameMode = p.GameMode; s.Dvr = p.Dvr; s.PrioritaGioco = p.PrioritaGioco; s.Smart = p.Smart;
        impostazioni.Profilo = nome;
    }

    public static string DelGioco(Impostazioni impostazioni, string id) => impostazioni.ProfiloGioco(id) ?? "global";
    public static OpzioniProfilo PerGioco(Impostazioni impostazioni, string id) => Opzioni(DelGioco(impostazioni, id), impostazioni.Opzioni);
}
