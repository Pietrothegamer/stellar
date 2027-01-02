using System;
using System.Globalization;

namespace Stellar;

public static class Testi
{
    static readonly CultureInfo Italiano = CultureInfo.GetCultureInfo("it-IT");

    public static string Ore(double secondi) =>
        secondi < 60 ? "0 h" : secondi < 3600 ? (secondi / 60).ToString("N0", Italiano) + " min" : (secondi / 3600).ToString("N1", Italiano) + " h";

    public static string QuantoFa(DateTime? quando, DateTime adesso)
    {
        if (quando is not { } d) return "mai";
        int giorni = (adesso.Date - d.Date).Days;
        return giorni <= 0 ? "oggi" : giorni == 1 ? "ieri" : giorni < 7 ? giorni + " giorni fa" : d.ToString("d MMM yyyy", Italiano);
    }
}
