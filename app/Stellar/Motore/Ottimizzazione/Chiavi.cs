namespace Stellar;

// I valori di Windows che l'ottimizzazione cambia (tutti nel registro dell'utente)
internal static class Chiavi
{
    public const string GameBar = @"Software\Microsoft\GameBar", ModalitaGioco = "AutoGameModeEnabled";
    public const string GameConfig = @"System\GameConfigStore", Registrazione = "GameDVR_Enabled";
    public const string GameDvr = @"Software\Microsoft\Windows\CurrentVersion\GameDVR", Cattura = "AppCaptureEnabled";
    public const string Temi = @"Software\Microsoft\Windows\CurrentVersion\Themes\Personalize", Trasparenza = "EnableTransparency";
    public const string Assente = "absent";

    // scrive e rilegge: riuscito solo se il valore è davvero quello
    public static bool Imposta(IRegistroUtente r, string chiave, string nome, int valore) =>
        r.Scrivi(chiave, nome, valore) && r.Leggi(chiave, nome, out var v) && v == valore;

    // rimette il valore di prima ("absent" = non c'era); se è già così non scrive
    public static bool Rimetti(IRegistroUtente r, string chiave, string nome, string prima)
    {
        bool letto = r.Leggi(chiave, nome, out var ora);
        if (prima == Assente) return (letto && ora == null) || r.Cancella(chiave, nome);
        if (!int.TryParse(prima, out int n)) return true;   // valore senza senso: non c'è niente da rimettere
        return (letto && ora == n) || Imposta(r, chiave, nome, n);
    }

    public static string Testo(int? valore) => valore?.ToString() ?? Assente;
}
