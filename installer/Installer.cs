// Installer di Stellar Launcher: un solo .exe con dentro i file del programma.
// Doppio clic = installa. Opzioni: /silenzioso  /cartella=C:\...  /disinstalla
// Installa solo per l'utente attuale, senza permessi di amministratore.
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.IO;
using System.Reflection;
using System.Runtime.InteropServices;
using System.Threading;
using System.Windows.Forms;
using Microsoft.Win32;

public static class Motore
{
    public const string Chiave = @"Software\Microsoft\Windows\CurrentVersion\Uninstall\StellarLauncher";
    public const string NomeDisinstalla = "Disinstalla_Stellar.exe";
    const string Prefisso = "file.";
    public static string Cartella;
    public static bool Prova;      // cartella scelta a mano: niente icone e niente registro

    public static string CartellaNormale
    {
        get { return Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), @"Programs\StellarLauncher"); }
    }
    public static string CartellaDati
    {
        get { return Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData), "StellarLauncher"); }
    }

    public static List<string> Files()
    {
        List<string> l = new List<string>();
        foreach (string n in Assembly.GetExecutingAssembly().GetManifestResourceNames())
            if (n.StartsWith(Prefisso, StringComparison.Ordinal)) l.Add(n.Substring(Prefisso.Length));
        return l;
    }

    public static byte[] Leggi(string nome)
    {
        using (Stream s = Assembly.GetExecutingAssembly().GetManifestResourceStream(Prefisso + nome))
        using (MemoryStream m = new MemoryStream()) { s.CopyTo(m); return m.ToArray(); }
    }

    // Stellar tiene questo mutex per tutto il tempo in cui è aperto
    public static bool StellarAperto()
    {
        if (Prova) return false;
        try { using (Mutex.OpenExisting(@"Local\StellarLauncher3")) { return true; } }
        catch (WaitHandleCannotBeOpenedException) { return false; }
        catch (UnauthorizedAccessException) { return true; }
    }

    public static void Installa()
    {
        Directory.CreateDirectory(Cartella);
        List<string> nomi = Files();
        // prima scrivo tutto accanto, poi scambio: se manca spazio la versione di prima resta intera
        try
        {
            foreach (string n in nomi) File.WriteAllBytes(Path.Combine(Cartella, n + ".nuovo"), Leggi(n));
            Scambia(nomi);
        }
        finally { foreach (string n in nomi) try { File.Delete(Path.Combine(Cartella, n + ".nuovo")); } catch (IOException) { } }

        string io = Assembly.GetExecutingAssembly().Location, dis = Path.Combine(Cartella, NomeDisinstalla);
        if (!string.Equals(io, dis, StringComparison.OrdinalIgnoreCase)) File.WriteAllBytes(dis, File.ReadAllBytes(io));
        if (Prova) return;
        foreach (string l in Icone()) Collegamento(l);
        using (RegistryKey k = Registry.CurrentUser.CreateSubKey(Chiave))
        {
            k.SetValue("DisplayName", "Stellar Launcher");
            k.SetValue("DisplayIcon", Path.Combine(Cartella, "Stellar.ico"));
            k.SetValue("Publisher", "Stellar");
            k.SetValue("InstallLocation", Cartella);
            k.SetValue("UninstallString", "\"" + dis + "\" /disinstalla");
            k.SetValue("NoModify", 1, RegistryValueKind.DWord);
            k.SetValue("NoRepair", 1, RegistryValueKind.DWord);
        }
    }

    static void Scambia(List<string> nomi)
    {
        List<string> fatti = new List<string>();
        try
        {
            foreach (string n in nomi)
            {
                string f = Path.Combine(Cartella, n), v = f + ".vecchio";
                if (File.Exists(v)) File.Delete(v);
                if (File.Exists(f)) File.Move(f, v);
                fatti.Add(n);
                File.Move(f + ".nuovo", f);
            }
        }
        catch
        {
            foreach (string n in fatti)
            {
                string f = Path.Combine(Cartella, n);
                try { if (File.Exists(f + ".vecchio")) { if (File.Exists(f)) File.Delete(f); File.Move(f + ".vecchio", f); } } catch (IOException) { }
            }
            throw;
        }
        foreach (string n in nomi) try { File.Delete(Path.Combine(Cartella, n + ".vecchio")); } catch (IOException) { }
    }

    static string[] Icone()
    {
        return new string[] {
            Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.DesktopDirectory), "Stellar Launcher.lnk"),
            Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.Programs), "Stellar Launcher.lnk") };
    }

    static string Wscript { get { return Path.Combine(Environment.SystemDirectory, "wscript.exe"); } }

    static void Collegamento(string percorso)
    {
        Type t = Type.GetTypeFromProgID("WScript.Shell");
        object sh = Activator.CreateInstance(t);
        object l = t.InvokeMember("CreateShortcut", BindingFlags.InvokeMethod, null, sh, new object[] { percorso });
        Type c = l.GetType();
        string[,] v = {
            { "TargetPath", Wscript }, { "Arguments", "\"" + Path.Combine(Cartella, "Avvia_Stellar.vbs") + "\"" },
            { "WorkingDirectory", Cartella }, { "IconLocation", Path.Combine(Cartella, "Stellar.ico") + ", 0" }, { "Description", "Stellar Launcher" } };
        for (int i = 0; i < v.GetLength(0); i++) c.InvokeMember(v[i, 0], BindingFlags.SetProperty, null, l, new object[] { v[i, 1] });
        c.InvokeMember("Save", BindingFlags.InvokeMethod, null, l, null);
        Identita(percorso);
    }

    // Stesso AppId della finestra (Stellar_Launcher.ps1): fissato alla barra, Stellar resta una sola icona
    [StructLayout(LayoutKind.Sequential, Pack = 4)] struct PKey { public Guid Fmt; public uint Pid; }
    [StructLayout(LayoutKind.Sequential)] struct PVar { public ushort Vt, R1, R2, R3; public IntPtr P, P2; }
    [ComImport, Guid("886D8EEB-8CF2-4446-8D02-CDBA1DBDCF99"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IPropertyStore
    {
        void GetCount(out uint n); void GetAt(uint i, out PKey k); void GetValue(ref PKey k, out PVar v);
        void SetValue(ref PKey k, ref PVar v); void Commit();
    }
    [DllImport("shell32.dll", CharSet = CharSet.Unicode, PreserveSig = false)]
    static extern void SHGetPropertyStoreFromParsingName(string path, IntPtr bc, int flags, ref Guid iid, out IPropertyStore s);

    static void Identita(string percorso)
    {
        Guid iid = new Guid("886D8EEB-8CF2-4446-8D02-CDBA1DBDCF99"); IPropertyStore s;
        SHGetPropertyStoreFromParsingName(percorso, IntPtr.Zero, 2, ref iid, out s);
        PKey k = new PKey(); k.Fmt = new Guid("9F4C2855-9F79-4B39-A8D0-E1D42DE1D5F3"); k.Pid = 5;
        PVar v = new PVar(); v.Vt = 31; v.P = Marshal.StringToCoTaskMemUni("Pietrothegamer.StellarLauncher");
        try { s.SetValue(ref k, ref v); s.Commit(); }
        finally { Marshal.FreeCoTaskMem(v.P); Marshal.ReleaseComObject(s); }
    }

    public static void Apri()
    {
        Process.Start(Wscript, "\"" + Path.Combine(Cartella, "Avvia_Stellar.vbs") + "\"");
    }

    // Toglie solo i file di Stellar, mai cartelle intere: se l'utente ci ha messo altro, resta
    public static void Disinstalla(bool ancheDati)
    {
        foreach (string n in Files()) { string f = Path.Combine(Cartella, n); if (File.Exists(f)) File.Delete(f); }
        string b = Path.Combine(Cartella, "backup");     // versioni precedenti salvate dagli aggiornamenti
        if (Directory.Exists(b)) Directory.Delete(b, true);
        if (!Prova)
        {
            foreach (string l in Icone()) if (File.Exists(l)) File.Delete(l);
            Registry.CurrentUser.DeleteSubKeyTree(Chiave, false);
            using (RegistryKey r = Registry.CurrentUser.OpenSubKey(@"Software\Microsoft\Windows\CurrentVersion\Run", true))
                if (r != null) r.DeleteValue("StellarLauncher", false);
            if (ancheDati && Directory.Exists(CartellaDati)) Directory.Delete(CartellaDati, true);
        }
        // un programma non può cancellare se stesso: lo fa Windows subito dopo la chiusura
        ProcessStartInfo p = new ProcessStartInfo(Path.Combine(Environment.SystemDirectory, "cmd.exe"),
            "/d /c ping -n 3 127.0.0.1 >nul & del /q \"" + Path.Combine(Cartella, NomeDisinstalla) + "\" & rd \"" + Cartella + "\"");
        p.CreateNoWindow = true; p.UseShellExecute = false; p.WorkingDirectory = Path.GetTempPath();
        Process.Start(p);
    }
}

public class Finestra : Form
{
    readonly Label titolo = new Label(), testo = new Label();
    readonly Button si = new Button(), no = new Button();
    readonly string versione;

    public Finestra(string versione)
    {
        this.versione = versione;
        Text = "Stellar Launcher " + versione;
        AutoScaleDimensions = new SizeF(96, 96); AutoScaleMode = AutoScaleMode.Dpi;
        ClientSize = new Size(560, 250);
        FormBorderStyle = FormBorderStyle.FixedDialog; MaximizeBox = false; MinimizeBox = false;
        StartPosition = FormStartPosition.CenterScreen;
        BackColor = Color.FromArgb(5, 3, 10); ForeColor = Color.White;
        Font = new Font("Segoe UI", 10.5f);
        Icon = Icon.ExtractAssociatedIcon(Assembly.GetExecutingAssembly().Location);
        PictureBox logo = new PictureBox();
        logo.Image = Image.FromStream(new MemoryStream(Motore.Leggi("Stellar_Logo.png")));
        logo.SizeMode = PictureBoxSizeMode.Zoom; logo.SetBounds(28, 40, 128, 128);
        titolo.SetBounds(182, 34, 350, 40); titolo.Font = new Font("Bahnschrift", 19f, FontStyle.Bold);
        testo.SetBounds(184, 80, 350, 92); testo.ForeColor = Color.FromArgb(201, 190, 223);
        Stile(si, Color.FromArgb(122, 0, 255)); si.SetBounds(184, 184, 170, 42);
        Stile(no, Color.FromArgb(42, 23, 63)); no.SetBounds(366, 184, 120, 42);
        no.Text = "Chiudi"; no.Click += delegate { Close(); };
        si.Click += delegate { Premuto(); };
        CancelButton = no; AcceptButton = si;
        Controls.AddRange(new Control[] { logo, titolo, testo, si, no });
        Mostra("Installo Stellar " + versione, "Un momento.", null);
        Shown += delegate { Refresh(); Prova(); };
    }

    static void Stile(Button b, Color c)
    {
        b.FlatStyle = FlatStyle.Flat; b.FlatAppearance.BorderSize = 0; b.BackColor = c; b.ForeColor = Color.White;
        b.Font = new Font("Segoe UI Semibold", 10.5f);
    }

    void Mostra(string t, string d, string azione)
    {
        titolo.Text = t; testo.Text = d; si.Visible = azione != null; si.Text = azione ?? "";
        no.Left = azione != null ? si.Right + 12 : si.Left;
    }

    bool fatto;
    public void Prova()
    {
        if (Motore.StellarAperto())
        {
            Mostra("Stellar è aperto", "Chiudi Stellar, e il gioco se stai giocando. Poi premi Riprova.", "Riprova");
            return;
        }
        try
        {
            Motore.Installa(); fatto = true;
            Mostra("Stellar è installato", "Trovi l'icona sul desktop e nel menu Start.\nSe avevi già Stellar, libreria, ore e impostazioni sono rimaste.", "Apri Stellar");
            si.Focus();
        }
        catch (Exception e) { Mostra("Installazione non riuscita", e.Message + "\nLa versione di prima non è stata cambiata.", "Riprova"); }
    }

    void Premuto()
    {
        if (!fatto) { Prova(); return; }
        try { Motore.Apri(); Close(); } catch (Exception e) { Mostra("Stellar non si apre", e.Message, "Apri Stellar"); }
    }
}

public static class Programma
{
    public static string Versione
    {
        get { return ((AssemblyInformationalVersionAttribute)Attribute.GetCustomAttribute(Assembly.GetExecutingAssembly(), typeof(AssemblyInformationalVersionAttribute))).InformationalVersion; }
    }

    [STAThread]
    public static int Main(string[] args)
    {
        bool zitto = false, togli = false;
        Motore.Cartella = Motore.CartellaNormale;
        foreach (string a in args)
        {
            if (a.Equals("/silenzioso", StringComparison.OrdinalIgnoreCase)) zitto = true;
            else if (a.Equals("/disinstalla", StringComparison.OrdinalIgnoreCase)) togli = true;
            else if (a.StartsWith("/cartella=", StringComparison.OrdinalIgnoreCase)) { Motore.Cartella = Path.GetFullPath(a.Substring(10).Trim('"')); Motore.Prova = true; }
            else return 87;
        }
        Application.EnableVisualStyles();
        Application.SetCompatibleTextRenderingDefault(false);
        if (!togli)
        {
            if (!zitto) { Application.Run(new Finestra(Versione)); return 0; }
            if (Motore.StellarAperto()) return 2;
            try { Motore.Installa(); return 0; } catch (Exception) { return 1; }
        }
        const string T = "Stellar Launcher";
        bool dati = false;
        if (!zitto && MessageBox.Show("Vuoi disinstallare Stellar Launcher?", T, MessageBoxButtons.YesNo, MessageBoxIcon.Question) != DialogResult.Yes) return 0;
        while (Motore.StellarAperto())
        {
            if (zitto) return 2;
            if (MessageBox.Show("Stellar è aperto. Chiudilo e premi Riprova.", T, MessageBoxButtons.RetryCancel, MessageBoxIcon.Warning) != DialogResult.Retry) return 2;
        }
        if (!zitto) dati = MessageBox.Show("Vuoi cancellare anche libreria, ore di gioco e impostazioni?\n\nCon No le ritrovi se reinstalli Stellar.", T, MessageBoxButtons.YesNo, MessageBoxIcon.Question, MessageBoxDefaultButton.Button2) == DialogResult.Yes;
        try { Motore.Disinstalla(dati); }
        catch (Exception e) { if (!zitto) MessageBox.Show("Disinstallazione non riuscita: " + e.Message, T, MessageBoxButtons.OK, MessageBoxIcon.Error); return 1; }
        if (!zitto) MessageBox.Show("Stellar Launcher è stato disinstallato.", T, MessageBoxButtons.OK, MessageBoxIcon.Information);
        return 0;
    }
}
