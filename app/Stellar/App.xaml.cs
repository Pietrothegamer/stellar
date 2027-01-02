using System;
using System.ComponentModel;
using System.Diagnostics;
using System.IO;
using System.Linq;
using System.Threading;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Markup;

namespace Stellar;

public partial class App : Application
{
    static IDisposable? blocco;

    static App()
    {
        // da .NET 4.8.1 i suggerimenti durano 2147483647 ms e mandano in errore i timer di WPF: bastano 30 secondi
        ToolTipService.ShowDurationProperty.OverrideMetadata(typeof(DependencyObject), new FrameworkPropertyMetadata(30000));
    }

    public static Impostazioni Impostazioni { get; private set; } = null!;

    // si scrive solo se nessun altro Stellar (anche il 3.6) sta usando gli stessi dati
    public static bool Salva() => blocco != null && Impostazioni.Salva();

    protected override void OnStartup(StartupEventArgs e)
    {
        base.OnStartup(e);
        bool contatore = e.Args.Length == 2 && e.Args[0] == Contatore.Argomento;
        if (!contatore) blocco = IstanzaUnica.Prendi();
        var percorsi = Percorsi.Predefiniti();
        var diario = new Diario(percorsi);
        Impostazioni = Impostazioni.Carica(new FileJson(percorsi, diario), percorsi, diario);
        // lo stile si legge con i colori del tema già al loro posto, prima di creare la finestra
        using (var lettore = new StreamReader(typeof(App).Assembly.GetManifestResourceStream("Stellar.Stile.xaml")!))
            Resources = (ResourceDictionary)XamlReader.Parse(Tema.Converti(lettore.ReadToEnd(), Impostazioni.Tema));
        if (contatore) { AvviaContatore(e.Args[1], percorsi); return; }
        MainWindow = new Finestra();
        MainWindow.Show();
    }

    protected override void OnExit(ExitEventArgs e) { blocco?.Dispose(); base.OnExit(e); }

    // secondo processo, con i diritti di amministratore: solo il contatore, e si chiude insieme a Stellar
    void AvviaContatore(string idStellar, Percorsi percorsi)
    {
        ShutdownMode = ShutdownMode.OnExplicitShutdown;
        try
        {
            var stellar = Process.GetProcessById(int.Parse(idStellar));
            if (!EventWaitHandle.TryOpenExisting(Contatore.NomeFerma, out var ferma)) { Shutdown(); return; }
            var conta = new ContaFotogrammi();
            var traccia = new TracciaFps(conta);
            Exit += (_, _) => traccia.Dispose();
            _ = new SopraIlGioco(conta, traccia, Primo.CartelleDi(Libreria.Leggi(percorsi.LibrerieSalvate)).Concat(Impostazioni.CartelleExtra));
            void Chiudi() => Dispatcher.BeginInvoke(new Action(Shutdown));
            new Thread(() => { ferma!.WaitOne(); Chiudi(); }) { IsBackground = true }.Start();
            new Thread(() => { stellar.WaitForExit(); Chiudi(); }) { IsBackground = true }.Start();
        }
        catch (Win32Exception x) { Shutdown(x.NativeErrorCode); }
        catch (Exception x) when (x is ArgumentException or FormatException or OverflowException or PlatformNotSupportedException) { Shutdown(-1); }
    }
}
