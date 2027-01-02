using System;
using System.Globalization;

namespace Stellar;

// Le date nei file sono testo ISO 8601 in ora universale, come quelle della 3.6
internal static class Date
{
    public static string Scrivi(DateTime quando) => quando.ToUniversalTime().ToString("o", CultureInfo.InvariantCulture);

    // ora del PC; null se il testo non è una data
    public static DateTime? Leggi(string testo) =>
        DateTime.TryParse(testo, CultureInfo.InvariantCulture, DateTimeStyles.RoundtripKind, out var d) ? d.ToLocalTime() : (DateTime?)null;
}
