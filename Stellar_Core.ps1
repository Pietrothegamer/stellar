# Stellar Launcher 3.6 - motore
# Dati (impostazioni, ore, libreria, sessioni), scansione dei giochi, ottimizzazioni reversibili,
# lettura dell'hardware, strumenti, aggiornamenti e misura FPS.
# Qui non c'e' interfaccia: gli eventi passano da Write-Event, che li mette in coda per la finestra.

# ---------------------------------------------------------------- Codice nativo (compilato una volta, poi riusato)
$NativeSrc = @'
using System; using System.Collections.Generic; using System.Text; using System.Runtime.InteropServices;
namespace Stellar {
  // Lettore dei file .vdf di Steam (testo con "chiave" "valore" e blocchi { })
  public static class Vdf {
    public static Dictionary<string, object> Parse(string s) { int i = 0; return Obj(s, ref i); }
    static Dictionary<string, object> Obj(string s, ref int i) {
      var d = new Dictionary<string, object>(StringComparer.OrdinalIgnoreCase);
      string key = null;
      while (i < s.Length) {
        char c = s[i];
        if (c == '"') { string t = Str(s, ref i); if (key == null) key = t; else { d[key] = t; key = null; } }
        else if (c == '{') { i++; var o = Obj(s, ref i); if (key != null) { d[key] = o; key = null; } }
        else if (c == '}') { i++; return d; }
        else if (c == '/' && i + 1 < s.Length && s[i + 1] == '/') { while (i < s.Length && s[i] != '\n') i++; }
        else i++;
      }
      return d;
    }
    static string Str(string s, ref int i) {
      i++; var sb = new StringBuilder();
      while (i < s.Length && s[i] != '"') { if (s[i] == '\\' && i + 1 < s.Length) i++; sb.Append(s[i]); i++; }
      i++; return sb.ToString();
    }
  }
  public static class Native {
    [DllImport("psapi.dll")] public static extern bool EmptyWorkingSet(IntPtr h);
    [DllImport("user32.dll", EntryPoint = "SystemParametersInfo")] public static extern bool SpiArr(uint a, uint u, int[] p, uint f);
    [DllImport("user32.dll", EntryPoint = "SystemParametersInfo")] public static extern bool SpiPtr(uint a, uint u, IntPtr p, uint f);
    [DllImport("user32.dll", EntryPoint = "SystemParametersInfo")] public static extern bool SpiBool(uint a, uint u, ref bool p, uint f);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern IntPtr FindWindow(string c, string t);
    [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int n);
    [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
    [StructLayout(LayoutKind.Sequential)] struct LII { public uint Size; public uint Time; }
    [DllImport("user32.dll")] static extern bool GetLastInputInfo(ref LII p);
    // secondi passati dall'ultimo tasto o movimento del mouse
    public static int IdleSeconds() { var p = new LII(); p.Size = 8; if (!GetLastInputInfo(ref p)) return 0; return (int)(unchecked((uint)Environment.TickCount - p.Time) / 1000); }
    // Barra delle applicazioni: senza un'identita' propria Windows mostra l'icona di PowerShell
    [StructLayout(LayoutKind.Sequential, Pack = 4)] public struct PKey { public Guid Fmt; public uint Pid; }
    [StructLayout(LayoutKind.Sequential)] public struct PVar { public ushort Vt; public ushort R1, R2, R3; public IntPtr P; public IntPtr P2; }
    [ComImport, Guid("886D8EEB-8CF2-4446-8D02-CDBA1DBDCF99"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IPropertyStore {
      void GetCount(out uint n); void GetAt(uint i, out PKey k); void GetValue(ref PKey k, out PVar v);
      void SetValue(ref PKey k, ref PVar v); void Commit();
    }
    [DllImport("shell32.dll", PreserveSig = false)] static extern void SHGetPropertyStoreForWindow(IntPtr h, ref Guid iid, out IPropertyStore s);
    static void Put(IPropertyStore s, uint pid, string t) {
      var k = new PKey(); k.Fmt = new Guid("9F4C2855-9F79-4B39-A8D0-E1D42DE1D5F3"); k.Pid = pid;
      var v = new PVar(); // testo nullo = proprieta' tolta
      if (t != null) { v.Vt = 31; v.P = Marshal.StringToCoTaskMemUni(t); }
      try { s.SetValue(ref k, ref v); } finally { if (v.P != IntPtr.Zero) Marshal.FreeCoTaskMem(v.P); }
    }
    public static void SetTaskbar(IntPtr h, string id, string cmd, string name, string icon) {
      var iid = new Guid("886D8EEB-8CF2-4446-8D02-CDBA1DBDCF99"); IPropertyStore s;
      SHGetPropertyStoreForWindow(h, ref iid, out s);
      try { Put(s, 2, cmd); Put(s, 4, name); Put(s, 3, icon); Put(s, 5, id); s.Commit(); } finally { Marshal.ReleaseComObject(s); }
    }
  }
}
'@

# ---------------------------------------------------------------- Percorsi e costanti
$DataDir      = Join-Path $env:APPDATA 'StellarLauncher'
$CacheDir     = Join-Path $DataDir 'cache'
$ImgCacheDir  = Join-Path $CacheDir 'img'
$CoversDir    = Join-Path $DataDir 'copertine'   # copertine scelte dall'utente
$StatsFile    = Join-Path $DataDir 'stats.json'
$SettingsFile = Join-Path $DataDir 'settings.json'
$LibFile      = Join-Path $DataDir 'library.json'
$SessionsFile = Join-Path $DataDir 'sessions.json'
$NamesFile    = Join-Path $DataDir 'steam_names.json'
$StateFile    = Join-Path $DataDir 'state.json'
$HwCacheFile  = Join-Path $CacheDir 'hwinfo.json'
$LogFile      = Join-Path $DataDir 'stellar.log'
$SnapDir      = Join-Path $DataDir 'recupero'
$OnlineFile   = Join-Path $CacheDir 'online.json'
$DefaultUpdateUrl = 'https://raw.githubusercontent.com/Pietrothegamer/stellar/main/'
$PlanHigh     = '8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c'   # Prestazioni elevate
$PlanUltimate = 'e9a42b02-d5df-448d-aa00-03f14749eb61'   # Prestazioni ottimali

# Processi che Stellar non chiude, non rallenta e non tocca mai
$Protected = @('explorer', 'dwm', 'csrss', 'winlogon', 'wininit', 'lsass', 'services', 'smss', 'svchost', 'system', 'idle',
               'registry', 'fontdrvhost', 'sihost', 'ctfmon', 'taskhostw', 'audiodg', 'searchhost', 'startmenuexperiencehost',
               'shellexperiencehost', 'runtimebroker', 'securityhealthservice', 'msmpeng', 'nissrv', 'spoolsv', 'conhost',
               'powershell', 'pwsh', 'wscript', 'steam', 'steamwebhelper', 'steamservice', 'eadesktop', 'eabackgroundservice',
               'epicgameslauncher', 'epicwebhelper', 'galaxyclient', 'xboxpcapp', 'gamingservices', 'gamingservicesnet',
               'easyanticheat', 'easyanticheat_eos', 'beservice', 'vgc', 'vgtray', 'javelin', 'nvcontainer', 'nvdisplay.container',
               'amdrsserv', 'radeonsoftware',
               'mpdefendercoreservice', 'mpcmdrun', 'smartscreen', 'securityhealthsystray', 'sgrmbroker', 'lsaiso', 'wudfhost', 'dllhost',
               'searchindexer', 'searchapp', 'searchprotocolhost', 'searchfilterhost', 'textinputhost', 'applicationframehost', 'lockapp',
               'logonui', 'userinit', 'unsecapp', 'wmiprvse', 'dashost', 'tiworker', 'trustedinstaller', 'wuauclt', 'mousocoreworker',
               'memory compression', 'secure system', 'igfxem', 'igfxhk', 'igfxtray', 'igfxcuiservice') + @(
               # touchpad: Synaptics, Elan, Alps, Asus
               'syntpenh', 'syntphelper', 'syntpenhservice', 'syntplpr', 'etdctrl', 'etdctrlhelper', 'etdservice', 'etdtouch', 'etdgesture',
               'apoint', 'apntex', 'apmsgfwd', 'hidfind', 'hidmonitorsvc', 'asustpcenter', 'asustploader', 'asustphelper', 'asusptpservice',
               # tastiera, mouse e tasti funzione: Logitech, Razer, Corsair, SteelSeries, Lenovo, HP
               'lcore', 'lghub', 'lghub_agent', 'lghub_system_tray', 'lghub_updater', 'logioptions', 'logioptionsmgr', 'logioptionsplus', 'logioptionsplus_agent',
               'razer synapse service', 'razer synapse service process', 'rzsdkservice', 'razercentralservice', 'razer synapse 3', 'razerappengine', 'icue', 'corsair.service',
               'steelseriesengine', 'steelseriesgg', 'tposd', 'tphkload', 'tphkmgr', 'tpnumlkd', 'shtctky', 'hotkeyserviceuwp', 'lenovoutilityservice',
               # audio: Realtek, Nahimic, Waves, Dolby, Conexant, Sonar, Voicemeeter
               'rtkngui64', 'ravcpl64', 'ravbg64', 'rthdvcpl', 'rtkauduservice64', 'rtkaudioservice64', 'rtkbtmanserv', 'nahimicservice', 'nahimicsvc32', 'nahimicsvc64', 'nahimic3',
               'wavessvc64', 'wavessyssvc64', 'maxxaudiopro', 'dolbydax2api', 'dolbydax2desktopui', 'dax3api', 'cxaudmsg64', 'cxutilsvc', 'smartaudio3', 'sa3',
               'steelseriessonar', 'voicemeeter', 'voicemeeterpro', 'voicemeeter8')
$AntiCheat = @('easyanticheat', 'easyanticheat_eos', 'beservice', 'bedaisy', 'vgc', 'vgtray', 'javelin', 'faceit', 'eac_launcher')

$BuiltIn = [pscustomobject]@{ Id = 'steam:2807960'; Name = 'Battlefield 6'; Source = 'Steam'
                              Launch = 'steam://rungameid/2807960'; Process = 'bf6'; Dir = '' }
$BuiltInDesc = 'Sparatutto militare su larga scala: fanteria, mezzi e distruzione dello scenario.'

# Tema: Acc colore principale, Acl versione chiara (testi e icone), Acd versione scura, On scritte sopra Acc, Hi parole in evidenza.
# Map cambia anche i fondi: a sinistra il colore del tema viola, a destra quello del tema. Per un tema nuovo basta aggiungerlo qui.
$Themes = @{
    viola = @{ Acc = '#7A00FF'; Acl = '#B66AFF'; Acd = '#2A173F'; On = '#FFFFFF'; Hi = '#B66AFF'; Name = 'Viola' }
    ciano = @{ Acc = '#00BFAF'; Acl = '#00E5D4'; Acd = '#0E3A3D'; On = '#03211F'; Hi = '#00E5D4'; Name = 'Ciano'
               Map = @{ '080611' = '05090C'; '05030A' = '030608'; '0B0716' = '07171B'; '050309' = '020506'
                        '12101B' = '0A1C21'; '14111F' = '0A1D22'; '0F0D18' = '07171B'; '100D19' = '07171B'; '0E0C17' = '07171B'; '0E0B18' = '081A1F'
                        '0E0B17' = '07171B'; '0D0B15' = '07151A'; '0C0A14' = '061317'; '0B0814' = '061317'; '08060F' = '05090C'; '09060F' = '05090C'; '120F1D' = '0A1C21'
                        '120A20' = '07171B'; '15111F' = '0D2329'; '1A1526' = '0F282E'; '1D1828' = '10292F'; '1F1A2C' = '12303A'; '2A2238' = '17363D'; '4A4260' = '37606A'
                        'AFA3C7' = '9DBDC1'; '7F739A' = '7599A0'; '6E6290' = '648990'; 'C9BEDF' = 'BBD5D7'; 'D6CDEB' = 'CDE4E5'; 'D9D2EA' = 'D3E7E8'
                        'E6DEF7' = 'DDF2F2'; 'E9DDFF' = 'D8F7F4'; 'F2ECFF' = 'EAFBFA'; 'F3EEFF' = 'EAFBFA' } }
    blu   = @{ Acc = '#0A6CFF'; Acl = '#6AB0FF'; Acd = '#152A45'; On = '#FFFFFF'; Hi = '#6AB0FF'; Name = 'Blu' }
    rosso = @{ Acc = '#E0002B'; Acl = '#FF6A86'; Acd = '#3F1720'; On = '#FFFFFF'; Hi = '#FF6A86'; Name = 'Rosso' }
    verde = @{ Acc = '#00B85C'; Acl = '#5CF0A0'; Acd = '#143A28'; On = '#04190E'; Hi = '#5CF0A0'; Name = 'Verde' }
}
# Colore del tema viola -> colore del tema attivo (la trasparenza, se c'e', resta)
function Convert-SkinColor([string]$hex, $theme) {
    if (-not $theme.Map -or $hex.Length -lt 7 -or $hex[0] -ne '#') { return $hex }
    $k = $hex.Substring($hex.Length - 6).ToUpper()
    if ($theme.Map.ContainsKey($k)) { return $hex.Substring(0, $hex.Length - 6) + $theme.Map[$k] }
    return $hex
}

$script:EvQ = New-Object 'System.Collections.Concurrent.ConcurrentQueue[object]'

# ---------------------------------------------------------------- Registro (file stellar.log + coda per la finestra)
function Write-Log($msg, $level) {
    if (-not $level) { $level = 'info' }
    try {
        if (-not (Test-Path -LiteralPath $DataDir)) { New-Item -ItemType Directory -Force -Path $DataDir | Out-Null }
        $fi = New-Object IO.FileInfo $LogFile
        if ($fi.Exists -and $fi.Length -gt 1MB) { Move-Item -LiteralPath $LogFile ($LogFile + '.old') -Force }
        [IO.File]::AppendAllText($LogFile, ("{0:yyyy-MM-dd HH:mm:ss} [{1}] {2}`r`n" -f (Get-Date), $level.ToUpper(), $msg), [Text.Encoding]::UTF8)
    } catch {}
}
# level: ok (verde), info (azzurro), act (viola), warn, err (rosso)
function Write-Event($msg, $level) {
    if (-not $level) { $level = 'info' }
    Write-Log $msg $level
    try { $script:EvQ.Enqueue(@{ Msg = [string]$msg; Level = $level; Time = (Get-Date) }) } catch {}
}

function Import-Native {
    if ('Stellar.Native' -as [type]) { return }
    $sha = [Security.Cryptography.SHA256]::Create()
    $hash = [BitConverter]::ToString($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($NativeSrc))).Replace('-', '').Substring(0, 12)
    $dll = Join-Path $CacheDir ("StellarNative_$hash.dll")
    if (Test-Path -LiteralPath $dll) {
        try { Add-Type -Path $dll -ErrorAction Stop; if ('Stellar.Native' -as [type]) { return } } catch { Write-Log "Libreria nativa in cache non valida, la ricreo" 'warn' }
    }
    try {
        New-Item -ItemType Directory -Force -Path $CacheDir | Out-Null
        Add-Type -TypeDefinition $NativeSrc -OutputAssembly $dll -OutputType Library -ErrorAction Stop
        if (-not ('Stellar.Native' -as [type])) { Add-Type -Path $dll -ErrorAction Stop }
    } catch {
        if (-not ('Stellar.Native' -as [type])) { Add-Type -TypeDefinition $NativeSrc }
    }
}

# ---------------------------------------------------------------- JSON sicuro (file temporaneo + copia .bak)
function ConvertTo-Hash($o) {
    if ($null -eq $o) { return $null }
    if ($o -is [System.Management.Automation.PSCustomObject]) {
        $h = @{}
        foreach ($p in $o.PSObject.Properties) { $h[$p.Name] = ConvertTo-Hash $p.Value }
        return $h
    }
    if ($o -is [System.Collections.IDictionary]) { $h = @{}; foreach ($k in @($o.Keys)) { $h[[string]$k] = ConvertTo-Hash $o[$k] }; return $h }
    if (($o -is [System.Collections.IEnumerable]) -and ($o -isnot [string])) {
        $a = New-Object System.Collections.ArrayList
        foreach ($i in $o) { [void]$a.Add((ConvertTo-Hash $i)) }
        return , $a.ToArray()
    }
    return $o
}
function Read-Json($path) {
    $broken = $false
    foreach ($p in @($path, ($path + '.bak'))) {
        if (Test-Path -LiteralPath $p) {
            $broken = $true
            try {
                $t = [IO.File]::ReadAllText($p, [Text.Encoding]::UTF8)
                if ($t.Trim()) {
                    $o = ConvertFrom-Json -InputObject $t -ErrorAction Stop
                    if ($p -ne $path) { Write-Event ("File danneggiato, recuperato dalla copia: " + (Split-Path $path -Leaf)) 'warn' }
                    return $o
                }
            } catch { Write-Log "File non leggibile: $p ($_)" 'warn' }
        }
    }
    # ultima possibilità: le copie giornaliere (solo per i file dei dati, e solo se il file c'era ma è rovinato)
    if ($broken -and $SnapDir -and ((Split-Path $path) -eq $DataDir)) {
        foreach ($d in @(Get-ChildItem -LiteralPath $SnapDir -Directory -ErrorAction SilentlyContinue | Sort-Object Name -Descending)) {
            $f = Join-Path $d.FullName (Split-Path $path -Leaf)
            if (-not (Test-Path -LiteralPath $f)) { continue }
            try {
                $o = ConvertFrom-Json -InputObject ([IO.File]::ReadAllText($f, [Text.Encoding]::UTF8)) -ErrorAction Stop
                if ($null -ne $o) { Write-Event ("File danneggiato, recuperato dalla copia del {0}: {1}" -f $d.Name, (Split-Path $path -Leaf)) 'warn'; return $o }
            } catch {}
        }
    }
    return $null
}
# Una copia al giorno dei dati (solo file che si rileggono bene). Restano le ultime 5.
function New-DataSnapshot {
    $day = Join-Path $SnapDir ((Get-Date).ToString('yyyy-MM-dd'))
    if (Test-Path -LiteralPath $day) { return $false }
    $tmp = $day + '.tmp'
    try {
        if (Test-Path -LiteralPath $tmp) { Remove-Item -LiteralPath $tmp -Recurse -Force }
        New-Item -ItemType Directory -Force -Path $tmp -ErrorAction Stop | Out-Null
        $n = 0
        foreach ($f in (Get-ChildItem -LiteralPath $DataDir -File -Filter '*.json' -ErrorAction Stop)) {
            if ($f.Extension -ne '.json' -or $f.Name -eq 'state.json') { continue }
            try {
                $t = [IO.File]::ReadAllText($f.FullName, [Text.Encoding]::UTF8)
                if (-not $t.Trim()) { continue }
                $null = ConvertFrom-Json -InputObject $t -ErrorAction Stop
                Copy-Item -LiteralPath $f.FullName (Join-Path $tmp $f.Name) -Force -ErrorAction Stop; $n++
            } catch { Write-Log "Copia giornaliera: salto $($f.Name) ($_)" 'warn' }
        }
        if ($n -eq 0) { Remove-Item -LiteralPath $tmp -Recurse -Force; return $false }
        Move-Item -LiteralPath $tmp $day -ErrorAction Stop
        @(Get-ChildItem -LiteralPath $SnapDir -Directory | Where-Object { $_.Name -match '^\d{4}-\d{2}-\d{2}$' } | Sort-Object Name -Descending | Select-Object -Skip 5) |
            ForEach-Object { Remove-Item -LiteralPath $_.FullName -Recurse -Force -ErrorAction SilentlyContinue }
        return $true
    } catch { Write-Log "Copia giornaliera non riuscita: $_" 'warn'; return $false }
}
function Write-Json($path, $obj, $depth) {
    if (-not $depth) { $depth = 6 }
    try {
        $dir = Split-Path $path
        if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Force -Path $dir | Out-Null }
        $json = ConvertTo-Json -InputObject $obj -Depth $depth
        $tmp = $path + '.tmp'
        [IO.File]::WriteAllText($tmp, $json, (New-Object Text.UTF8Encoding $false))
        # controllo che il file scritto si rilegga
        $null = ConvertFrom-Json -InputObject ([IO.File]::ReadAllText($tmp, [Text.Encoding]::UTF8)) -ErrorAction Stop
        if (Test-Path -LiteralPath $path) { Copy-Item -LiteralPath $path ($path + '.bak') -Force }
        Move-Item -LiteralPath $tmp $path -Force
        return $true
    } catch { Write-Log "Salvataggio non riuscito: $path ($_)" 'err'; return $false }
}

# ---------------------------------------------------------------- Impostazioni
function New-DefaultConfig {
    return @{
        opt          = @{ power = $true; close = $true; lower = $true; ram = $true; gamemode = $true; dvr = $true; gameprio = $true; smart = $true; reopen = $false }
        profile      = 'max'
        programs     = @(
            @{ name = 'Spotify';  cat = 'Musica';  action = 'close' },
            @{ name = 'OneDrive'; cat = 'Cloud';   action = 'close' },
            @{ name = 'msedge';   cat = 'Browser'; action = 'close' },
            @{ name = 'Discord';  cat = 'Chat';    action = 'lower' }
        )
        gameProfiles = @{}
        selectedId   = $BuiltIn.Id
        sort = 'name'; view = 'grid'; filter = 'all'; coverSize = 160
        favs         = @()
        updateUrl    = $DefaultUpdateUrl; autoUpdate = $true
        perfPlan     = ''
        steamLinked  = $false; steamName = ''
        theme = 'viola'; glow = 'media'; anim = $true; led = $true; titles = $true
        covers       = @{}
        windowMode   = 'normal'
        autostart    = $false; startMin = $false; lang = 'it'
        notify       = @{ ok = $true; err = $true; update = $true; game = $true }
        minimizeOnGame = $true
        extraDirs    = @()
        backupDir    = ''
        autoBackup   = @{ on = $false; dir = ''; last = '' }
        discord      = @{ presence = $false; showGame = $true; id = ''; name = ''; avatar = '' }
        lastNews     = ''
        presentMon   = ''
        usage        = @{ opens = 0; launches = 0; lastOpenMs = 0; avgOpenMs = 0 }
        firstVersion = ''
    }
}
function Merge-Config($def, $src) {
    foreach ($k in @($src.Keys)) {
        if ($def.ContainsKey($k) -and ($def[$k] -is [hashtable]) -and ($src[$k] -is [hashtable]) -and $k -notin @('gameProfiles', 'covers')) { Merge-Config $def[$k] $src[$k] }
        else { $def[$k] = $src[$k] }
    }
}
# Converte le impostazioni della 2.4 / 2.5.x nel formato nuovo
function Convert-OldConfig($s) {
    $n = @{}
    $n.opt = @{}
    foreach ($pair in @(@('chkPower', 'power'), @('chkClose', 'close'), @('chkLower', 'lower'), @('chkRam', 'ram'), @('chkGameMode', 'gamemode'), @('chkDvr', 'dvr'))) {
        if ($s.ContainsKey($pair[0])) { $n.opt[$pair[1]] = [bool]$s[$pair[0]] }
    }
    $progs = New-Object System.Collections.ArrayList
    $seen = @{}
    foreach ($pair in @(@('closeApps', 'close'), @('lowerApps', 'lower'))) {
        if ($s.ContainsKey($pair[0]) -and $s[$pair[0]]) {
            foreach ($x in ([string]$s[$pair[0]] -split '[,;]')) {
                $nm = ($x.Trim()) -replace '\.exe$', ''
                if ($nm -and -not $seen.ContainsKey($nm.ToLower())) { $seen[$nm.ToLower()] = $true; [void]$progs.Add(@{ name = $nm; cat = (Get-ProgramCategory $nm); action = $pair[1] }) }
            }
        }
    }
    if ($progs.Count -gt 0) { $n.programs = $progs.ToArray() }
    if ($s.ContainsKey('sort')) { $n.sort = switch ([string]$s.sort) { 'Recenti' { 'recent' } 'Ore' { 'hours' } default { 'name' } } }
    foreach ($k in @('view', 'selectedId', 'updateUrl', 'autoUpdate', 'perfPlan', 'steamLinked', 'steamName', 'favs')) { if ($s.ContainsKey($k)) { $n[$k] = $s[$k] } }
    if ($s.ContainsKey('chkLed')) { $n.led = [bool]$s.chkLed }
    return $n
}
function Load-Config {
    $cfg = New-DefaultConfig
    $o = Read-Json $SettingsFile
    if ($o) {
        $s = ConvertTo-Hash $o
        if (-not $s.ContainsKey('opt')) { $s = Convert-OldConfig $s; Write-Log 'Impostazioni della versione precedente convertite' 'info' }
        Merge-Config $cfg $s
    }
    if (-not ([string]$cfg.updateUrl).Trim()) { $cfg.updateUrl = $DefaultUpdateUrl }
    if (-not $Themes.ContainsKey([string]$cfg.theme)) { $cfg.theme = 'viola' }
    $cs = 160; if (-not [int]::TryParse([string]$cfg.coverSize, [ref]$cs)) { $cs = 160 }; $cfg.coverSize = [math]::Min(260, [math]::Max(130, $cs))
    $cfg.favs = @(@($cfg.favs) | Where-Object { $_ })
    $cfg.programs = @(@($cfg.programs) | Where-Object { $_ -and $_.name })
    $cfg.extraDirs = @(@($cfg.extraDirs) | Where-Object { $_ })
    if (-not ($cfg.gameProfiles -is [hashtable])) { $cfg.gameProfiles = @{} }
    if (-not ($cfg.covers -is [hashtable])) { $cfg.covers = @{} }
    $cfg.covers.Remove('')
    if ($cfg.filter -in @('todo', 'inst')) { $cfg.filter = 'all' }   # la Libreria si apre sempre sui giochi installati
    return $cfg
}
function Save-Config { [void](Write-Json $SettingsFile $script:cfg 6) }

function Get-ProgramCategory($name) {
    switch -Regex (([string]$name).ToLower()) {
        '^(spotify|itunes|vlc|musicbee|deezer|applemusic)'           { return 'Musica' }
        '^(onedrive|dropbox|googledrivefs|icloud)'                    { return 'Cloud' }
        '^(msedge|chrome|firefox|opera|brave|vivaldi)'               { return 'Browser' }
        '^(discord|teams|ms-teams|slack|telegram|whatsapp|skype|zoom)' { return 'Chat' }
        '^(obs|obs64|streamlabs|shadowplay|nvidia share)'            { return 'Registrazione' }
        '^(adobe|creative cloud|ccxprocess)'                         { return 'Grafica' }
        default { return 'Altro' }
    }
}

# ---------------------------------------------------------------- Ore di gioco e sessioni
function Load-Stats {
    $st = @{ total = 0.0; games = @{}; last = @{} }
    $o = Read-Json $StatsFile
    if ($o) {
        if ($null -ne $o.total) { $st.total = [double]$o.total }
        if ($o.games) { foreach ($p in $o.games.PSObject.Properties) { $st.games[$p.Name] = [double]$p.Value } }
        if ($o.last)  { foreach ($p in $o.last.PSObject.Properties)  { $st.last[$p.Name]  = [string]$p.Value } }
    }
    return $st
}
function Save-Stats { [void](Write-Json $StatsFile $script:stats 4) }
function Load-Sessions {
    $o = Read-Json $SessionsFile
    $l = New-Object System.Collections.ArrayList
    if ($o) { foreach ($x in @($o)) { if ($x) { [void]$l.Add((ConvertTo-Hash $x)) } } }
    return , $l
}
function Save-Sessions {
    while ($script:sessions.Count -gt 500) { $script:sessions.RemoveAt(0) }
    [void](Write-Json $SessionsFile $script:sessions.ToArray() 4)
}
function Add-Session($g, $start, $sec, $optimized, $profile, $fps) {
    $e = @{ id = $g.Id; name = $g.Name; start = $start.ToUniversalTime().ToString('o'); sec = [math]::Round($sec)
            opt = [bool]$optimized; profile = [string]$profile; fps = $null; low = $null }
    if ($fps -and $fps.Avg) { $e.fps = [math]::Round($fps.Avg, 1); $e.low = [math]::Round($fps.Low, 1) }
    [void]$script:sessions.Add($e)
    Save-Sessions
}
function Parse-Date($s) {
    if (-not $s) { return $null }
    try { return [datetime]::Parse([string]$s, [Globalization.CultureInfo]::InvariantCulture, [Globalization.DateTimeStyles]::RoundtripKind).ToLocalTime() } catch { return $null }
}

# ---------------------------------------------------------------- Libreria: scansione
function Get-SteamRoot {
    $root = $null
    try { $root = (Get-ItemProperty 'HKCU:\Software\Valve\Steam' -ErrorAction Stop).SteamPath } catch {}
    if (-not $root) {
        foreach ($c in @("${env:ProgramFiles(x86)}\Steam", "$env:ProgramFiles\Steam")) { if ($c -and (Test-Path $c)) { $root = $c; break } }
    }
    if (-not $root) { return $null }
    return ($root -replace '/', '\')
}
# Programmi dei negozi su questo PC. Exe = programma da aprire, Uri = collegamento se il programma non ha un file avviabile.
function Get-StoreApps {
    $defs = @(
        @{ Name = 'Epic';    Full = 'Epic Games'; Scheme = @('com.epicgames.launcher'); Url = 'https://store.epicgames.com/download' },
        @{ Name = 'GOG';     Full = 'GOG Galaxy'; Scheme = @('goggalaxy');              Url = 'https://www.gog.com/galaxy' },
        @{ Name = 'Xbox';    Full = 'Xbox';       Scheme = @();                         Url = 'https://www.xbox.com/apps/xbox-app-for-pc' },
        @{ Name = 'EA';      Full = 'EA app';     Scheme = @('link2ea', 'origin2');     Url = 'https://www.ea.com/ea-app' },
        @{ Name = 'Ubisoft'; Full = 'Ubisoft Connect'; Scheme = @('uplay');             Url = 'https://www.ubisoft.com/ubisoft-connect' })
    $sr = Get-SteamRoot; $se = $(if ($sr) { Join-Path $sr 'steam.exe' } else { '' })
    $out = @(@{ Name = 'Steam'; Full = 'Steam'; Installed = [bool]($se -and (Test-Path -LiteralPath $se)); Exe = $se; Uri = ''; Url = 'https://store.steampowered.com/about/' })
    foreach ($d in $defs) {
        $r = @{ Name = $d.Name; Full = $d.Full; Installed = $false; Exe = ''; Uri = ''; Url = $d.Url }
        if ($d.Name -eq 'Xbox') {
            $k = 'HKCU:\Software\Classes\Local Settings\Software\Microsoft\Windows\CurrentVersion\AppModel\Repository\Packages'
            if (@(Get-ChildItem $k -ErrorAction SilentlyContinue | Where-Object { $_.PSChildName -like 'Microsoft.GamingApp_*' }).Count) { $r.Installed = $true; $r.Uri = 'msgamingapp:' }
        }
        foreach ($s in $d.Scheme) {
            # dopo una disinstallazione la voce nel registro può restare: conta solo se il programma esiste ancora
            $cmd = [string](Get-ItemProperty -LiteralPath "Registry::HKEY_CLASSES_ROOT\$s\shell\open\command" -ErrorAction SilentlyContinue).'(default)'
            if ($cmd -match '^\s*"([^"]+\.exe)"' -or $cmd -match '^\s*(.+?\.exe)') {
                $exe = [Environment]::ExpandEnvironmentVariables($Matches[1])
                if (Test-Path -LiteralPath $exe -PathType Leaf) { $r.Installed = $true; $r.Exe = $exe; break }
            }
        }
        $out += $r
    }
    return $out
}
# Account con cui Steam e' aperto su questo PC (letto da loginusers.vdf: nessuna password)
function Get-SteamUser {
    $root = Get-SteamRoot
    if (-not $root) { return $null }
    $f = Join-Path $root 'config\loginusers.vdf'
    if (-not (Test-Path $f)) { return $null }
    $txt = [IO.File]::ReadAllText($f)
    $best = $null
    foreach ($m in [regex]::Matches([string]$txt, '"(\d{17})"\s*\{([^}]*)\}')) {
        $body = $m.Groups[2].Value
        $u = [pscustomobject]@{
            Id     = $m.Groups[1].Value
            Name   = [regex]::Match($body, '"PersonaName"\s*"([^"]*)"').Groups[1].Value
            Recent = ($body -match '"(?i:MostRecent)"\s*"1"')
        }
        if (-not $best -or $u.Recent) { $best = $u }
    }
    return $best
}
function Get-SteamLibDirs {
    $libs = New-Object System.Collections.Generic.List[string]
    $root = Get-SteamRoot
    if (-not $root) { return @() }
    $libs.Add($root)
    $vdf = Join-Path $root 'steamapps\libraryfolders.vdf'
    if (Test-Path $vdf) {
        $txt = [IO.File]::ReadAllText($vdf)
        foreach ($m in [regex]::Matches($txt, '"path"\s+"([^"]+)"')) { $libs.Add(($m.Groups[1].Value -replace '\\\\', '\')) }
    }
    $seen = @{}
    return @($libs | Where-Object { $k = $_.TrimEnd('\').ToLower(); if ($seen.ContainsKey($k)) { $false } else { $seen[$k] = $true; $true } })
}
# Cerca il programma del gioco dentro la sua cartella: livello per livello, fermandosi presto. '' se non c'e'.
$JunkExe = '(?i)unins|setup|install|crash|redist|^vc_|dxsetup|dotnet|helper|report|^eac|easyanticheat|battleye|beservice|touchup|cleanup|prereq'
function Find-GameExe($dir, $name) {
    if (-not $dir -or -not (Test-Path -LiteralPath $dir -PathType Container)) { return '' }
    $junk = $(if ($JunkExe) { $JunkExe } else { 'unins|setup|crash|redist' })
    $want = (([string]$name) -replace '[^A-Za-z0-9]', '').ToLower()
    $level = @([string]$dir); $seen = 0
    for ($depth = 0; $depth -lt 6 -and $level.Count -gt 0; $depth++) {
        $next = New-Object System.Collections.Generic.List[string]
        $best = $null; $bestScore = -1.0
        foreach ($d in $level) {
            if (++$seen -gt 500) { break }
            try {
                foreach ($f in (New-Object IO.DirectoryInfo $d).GetFiles('*.exe')) {
                    if ($f.BaseName -match $junk) { continue }
                    $b = ($f.BaseName -replace '[^A-Za-z0-9]', '').ToLower()
                    $score = [double]$f.Length
                    if ($want -and $b.Length -ge 3 -and ($want.StartsWith($b) -or $b.StartsWith($want))) { $score += 1e12 }
                    if ($score -gt $bestScore) { $best = $f.FullName; $bestScore = $score }
                }
                foreach ($x in [IO.Directory]::GetDirectories($d)) { $next.Add($x) }
            } catch {}   # cartella protetta: passo oltre
        }
        if ($best) { return $best }
        $level = $next.ToArray()
    }
    return ''
}
function Test-NetPath([string]$p) {
    if ($p.StartsWith('\\')) { return $true }
    try { if ($p -match '^[A-Za-z]:') { return ((New-Object IO.DriveInfo $p.Substring(0, 1)).DriveType -eq 'Network') } } catch {}
    return $false
}
# Il gioco c'e' davvero? Controllo veloce su cartella, programma e scheda del negozio (Proof).
# Con $skipNet i percorsi di rete valgono come presenti: un server spento bloccherebbe la finestra.
function Test-GameInstalled($g, $skipNet) {
    if (-not $g -or -not $g.Id) { return $false }
    if ($g.Source -eq 'Manuale') {
        $l = [string]$g.Launch
        if (-not $l) { return $false }
        if ($skipNet -and (Test-NetPath $l)) { return $true }
        return (Test-Path -LiteralPath $l -PathType Leaf)
    }
    $dir = [string]$g.Dir
    if (-not $dir) { return $false }
    if ($skipNet -and (Test-NetPath $dir)) { return $true }
    if (-not (Test-Path -LiteralPath $dir -PathType Container)) { return $false }
    foreach ($p in @([string]$g.Exe, [string]$g.Proof)) { if ($p -and -not (Test-Path -LiteralPath $p -PathType Leaf)) { return $false } }
    return $true
}
function Get-SteamGames {
    $res = New-Object System.Collections.Generic.List[object]
    foreach ($lib in (Get-SteamLibDirs)) {
        $sa = Join-Path $lib 'steamapps'
        if (-not (Test-Path $sa)) { continue }
        foreach ($f in (Get-ChildItem $sa -Filter 'appmanifest_*.acf' -ErrorAction SilentlyContinue)) {
            try { $t = [IO.File]::ReadAllText($f.FullName) } catch { continue }
            $id  = [regex]::Match($t, '"appid"\s+"(\d+)"').Groups[1].Value
            $nm  = [regex]::Match($t, '"name"\s+"([^"]+)"').Groups[1].Value
            $dir = [regex]::Match($t, '"installdir"\s+"([^"]+)"').Groups[1].Value
            if (-not $id -or -not $nm -or -not $dir) { continue }
            if ($nm -match 'Steamworks|Proton|Steam Linux Runtime|Redistributable|Steam Controller|SteamVR') { continue }
            # StateFlags: 4 = installato del tutto. Un gioco in aggiornamento lo perde per un po' ma ha gia' una versione (buildid) sul disco.
            $fl = [regex]::Match($t, '"StateFlags"\s+"(\d+)"').Groups[1].Value
            $build = [regex]::Match($t, '"buildid"\s+"(\d+)"').Groups[1].Value
            $full = ($fl -and (([long]$fl) -band 4))
            if ($fl -and -not $full -and (-not $build -or $build -eq '0' -or $fl -eq '1')) { continue }
            $path = Join-Path (Join-Path $sa 'common') $dir
            if (-not (Test-Path -LiteralPath $path -PathType Container)) { continue }
            $exe = Find-GameExe $path $nm
            # senza .exe accetto solo quello che Steam dichiara installato e che ha dei file (qualche gioco parte da .bat o Java)
            if (-not $exe -and -not ($full -and @(Get-ChildItem -LiteralPath $path -ErrorAction SilentlyContinue | Select-Object -First 1).Count)) { continue }
            $proc = ''
            if ($id -eq '2807960') { $proc = 'bf6' }
            $res.Add([pscustomobject]@{ Id = "steam:$id"; Name = $nm; Source = 'Steam'; Launch = "steam://rungameid/$id"
                                        Process = $proc; Dir = $path; Exe = $exe; Proof = $f.FullName })
        }
    }
    return $res
}
function Get-EpicGames {
    $res = New-Object System.Collections.Generic.List[object]
    $dir = Join-Path $env:ProgramData 'Epic/EpicGamesLauncher/Data/Manifests'
    if (-not (Test-Path $dir)) { return $res }
    foreach ($f in (Get-ChildItem $dir -Filter '*.item' -ErrorAction SilentlyContinue)) {
        try { $j = ConvertFrom-Json -InputObject ([IO.File]::ReadAllText($f.FullName)) } catch { continue }
        if (-not $j.DisplayName -or -not $j.AppName) { continue }
        if ($j.MainGameAppName -and $j.MainGameAppName -ne $j.AppName) { continue }
        if ($j.bIsIncompleteInstall -eq $true) { continue }   # scaricamento non finito
        $loc = [string]$j.InstallLocation
        if (-not $loc -or -not (Test-Path -LiteralPath $loc -PathType Container)) { continue }
        $exe = ''; $proc = ''
        if ($j.LaunchExecutable) {
            $exe = Join-Path $loc ([string]$j.LaunchExecutable)
            if (-not (Test-Path -LiteralPath $exe -PathType Leaf)) { continue }
        } else {
            # senza programma di avvio puo' essere un componente aggiuntivo di Unreal: tengo solo i giochi
            if (@($j.AppCategories) -notcontains 'games') { continue }
            $exe = Find-GameExe $loc ([string]$j.DisplayName)
            if (-not $exe) { continue }
        }
        $proc = [IO.Path]::GetFileNameWithoutExtension($exe)
        $res.Add([pscustomobject]@{ Id = "epic:$($j.AppName)"; Name = [string]$j.DisplayName; Source = 'Epic'
                                    Launch = "com.epicgames.launcher://apps/$($j.AppName)?action=launch&silent=true"
                                    Process = $proc; Dir = $loc; Exe = $exe; Proof = $f.FullName })
    }
    return $res
}
function Get-GogGames {
    $res = New-Object System.Collections.Generic.List[object]
    foreach ($base in @('HKLM:\SOFTWARE\WOW6432Node\GOG.com\Games', 'HKLM:\SOFTWARE\GOG.com\Games')) {
        foreach ($k in (Get-ChildItem $base -ErrorAction SilentlyContinue)) {
            try {
                $p = Get-ItemProperty $k.PSPath
                # la voce nel registro puo' essere vecchia: conta solo se cartella e programma esistono
                if ($p.gameName -and $p.exe -and $p.path -and (Test-Path -LiteralPath $p.path -PathType Container) -and (Test-Path -LiteralPath $p.exe -PathType Leaf)) {
                    $res.Add([pscustomobject]@{ Id = "gog:$($k.PSChildName)"; Name = [string]$p.gameName; Source = 'GOG'; Launch = [string]$p.exe
                                                Process = [IO.Path]::GetFileNameWithoutExtension([string]$p.exe); Dir = [string]$p.path; Exe = [string]$p.exe })
                }
            } catch {}
        }
    }
    return $res
}
function Get-XboxGames {
    $res = New-Object System.Collections.Generic.List[object]
    try {
        # i giochi Xbox stanno in XboxGames oppure hanno il file MicrosoftGame.config
        $pkgs = @(Get-AppxPackage -ErrorAction Stop | Where-Object {
            -not $_.IsFramework -and $_.InstallLocation -and $_.Name -notmatch '^Microsoft\.(Gaming|Xbox)' -and
            ($_.InstallLocation -like '*\XboxGames\*' -or (Test-Path -LiteralPath (Join-Path $_.InstallLocation 'MicrosoftGame.config'))) })
        if ($pkgs.Count -eq 0) { return $res }
        $start = @(Get-StartApps)
        foreach ($pkg in $pkgs) {
            $pfn = $pkg.PackageFamilyName; $loc = [string]$pkg.InstallLocation
            if ($pkg.Status -and [string]$pkg.Status -ne 'Ok') { continue }
            if (-not (Test-Path -LiteralPath $loc -PathType Container)) { continue }
            $app = $start | Where-Object { $_.AppID -like "$pfn!*" } | Select-Object -First 1
            if ($app) {
                $res.Add([pscustomobject]@{ Id = "xbox:$pfn"; Name = [string]$app.Name; Source = 'Xbox'
                                            Launch = "shell:AppsFolder\$($app.AppID)"; Process = ''; Dir = $loc; Exe = (Find-GameExe $loc ([string]$app.Name)) })
            }
        }
    } catch {}
    return $res
}
# EA app: il registro dice dove cercare, ma vale solo se la cartella e il programma ci sono
function Get-EaGames {
    $res = New-Object System.Collections.Generic.List[object]
    foreach ($base in @('HKLM:\SOFTWARE\WOW6432Node\EA Games', 'HKLM:\SOFTWARE\EA Games')) {
        foreach ($k in (Get-ChildItem $base -ErrorAction SilentlyContinue)) {
            try {
                $p = Get-ItemProperty $k.PSPath
                $dir = [string]$p.'Install Dir'
                if (-not $dir) { continue }
                $nm = $(if ($p.DisplayName) { [string]$p.DisplayName } else { [string]$k.PSChildName })
                $exe = Find-GameExe $dir $nm
                if (-not $exe) { continue }
                $res.Add([pscustomobject]@{ Id = "ea:$($k.PSChildName)"; Name = $nm; Source = 'EA'; Launch = $exe
                                            Process = [IO.Path]::GetFileNameWithoutExtension($exe); Dir = $dir.TrimEnd('\'); Exe = $exe })
            } catch {}
        }
    }
    return $res
}
function Get-UbisoftGames {
    $res = New-Object System.Collections.Generic.List[object]
    foreach ($k in (Get-ChildItem 'HKLM:\SOFTWARE\WOW6432Node\Ubisoft\Launcher\Installs' -ErrorAction SilentlyContinue)) {
        try {
            $dir = ([string](Get-ItemProperty $k.PSPath).InstallDir) -replace '/', '\'
            if (-not $dir) { continue }
            $dir = $dir.TrimEnd('\'); $nm = Split-Path $dir -Leaf
            $exe = Find-GameExe $dir $nm
            if (-not $exe) { continue }
            $res.Add([pscustomobject]@{ Id = "ubisoft:$($k.PSChildName)"; Name = $nm; Source = 'Ubisoft'; Launch = "uplay://launch/$($k.PSChildName)/0"
                                        Process = [IO.Path]::GetFileNameWithoutExtension($exe); Dir = $dir; Exe = $exe })
        } catch {}
    }
    return $res
}
# Cartelle extra scelte nelle impostazioni: ogni sottocartella con un .exe diventa un gioco
function Get-ExtraDirGames($dirs) {
    $res = New-Object System.Collections.Generic.List[object]
    foreach ($d in @($dirs)) {
        if (-not $d -or -not (Test-Path -LiteralPath $d)) { continue }
        foreach ($sub in (Get-ChildItem -LiteralPath $d -Directory -ErrorAction SilentlyContinue)) {
            $exe = Find-GameExe $sub.FullName $sub.Name
            if (-not $exe) { continue }
            $res.Add([pscustomobject]@{ Id = 'dir:' + $exe.ToLower(); Name = $sub.Name; Source = 'Manuale'
                                        Launch = $exe; Process = [IO.Path]::GetFileNameWithoutExtension($exe); Dir = $sub.FullName; Exe = $exe; Extra = $true })
        }
    }
    return $res
}
$Stores = @('Steam', 'Epic', 'GOG', 'Xbox', 'EA', 'Ubisoft', 'Extra')
# Impronta veloce di un negozio (nomi, date e grandezze dei file di installazione): se non cambia non serve rileggere tutto
function Get-StoreSignature($store, $extraDirs) {
    $p = New-Object System.Collections.Generic.List[string]
    $keys = { param($path) foreach ($k in @(Get-ChildItem $path -ErrorAction SilentlyContinue)) { $p.Add([string]$k.PSChildName) } }
    $files = { param($path, $filter) foreach ($f in @(Get-ChildItem $path -Filter $filter -ErrorAction SilentlyContinue)) { $p.Add("$($f.Name) $($f.Length) $($f.LastWriteTimeUtc.Ticks)") } }
    switch ($store) {
        'Steam'   { foreach ($lib in (Get-SteamLibDirs)) { $p.Add($lib); & $files (Join-Path $lib 'steamapps') 'appmanifest_*.acf' } }
        'Epic'    { & $files (Join-Path $env:ProgramData 'Epic/EpicGamesLauncher/Data/Manifests') '*.item' }
        'GOG'     { & $keys 'HKLM:\SOFTWARE\WOW6432Node\GOG.com\Games'; & $keys 'HKLM:\SOFTWARE\GOG.com\Games' }
        'Xbox'    { & $keys 'HKCU:\Software\Classes\Local Settings\Software\Microsoft\Windows\CurrentVersion\AppModel\Repository\Packages' }
        'EA'      { & $keys 'HKLM:\SOFTWARE\WOW6432Node\EA Games'; & $keys 'HKLM:\SOFTWARE\EA Games' }
        'Ubisoft' { & $keys 'HKLM:\SOFTWARE\WOW6432Node\Ubisoft\Launcher\Installs' }
        'Extra'   { foreach ($d in @($extraDirs)) { if ($d) { $p.Add([string]$d); foreach ($x in @(Get-ChildItem -LiteralPath $d -Directory -ErrorAction SilentlyContinue)) {
                        # nomi e non date: Windows aggiorna in ritardo la data delle cartelle e sembrerebbero cambiate
                        $p.Add($x.Name + ':' + (@(Get-ChildItem -LiteralPath $x.FullName -ErrorAction SilentlyContinue | ForEach-Object { $_.Name } | Sort-Object) -join '/')) } } } }
    }
    $sha = [Security.Cryptography.SHA256]::Create()
    try { return [BitConverter]::ToString($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes(($p -join '|')))).Replace('-', '').Substring(0, 16) } finally { $sha.Dispose() }
}
# Scansione (gira in background). Rilegge solo i negozi cambiati; gli altri giochi vengono comunque ricontrollati uno per uno,
# cosi' chi e' stato disinstallato sparisce subito. Un negozio che non si legge non blocca gli altri.
# $old: giochi gia' noti, $sigs: impronte dell'ultima volta, $SP: avanzamento mostrato dalla finestra.
function Invoke-LibraryScan($extraDirs, $old, $sigs, $force, $SP) {
    $res = New-Object System.Collections.Generic.List[object]
    $errors = New-Object System.Collections.Generic.List[string]; $read = New-Object System.Collections.Generic.List[string]
    $sw = [Diagnostics.Stopwatch]::StartNew(); $newSigs = @{}; $n = 0
    foreach ($store in $Stores) {
        if ($SP) { $SP.Store = $store; $SP.Done = $n; $SP.Total = $Stores.Count }
        $mine = @(@($old) | Where-Object { $_ -and $(if ($store -eq 'Extra') { [bool]$_.PSObject.Properties['Extra'] } else { $_.Source -eq $store }) })
        try {
            $sig = Get-StoreSignature $store $extraDirs
            if (-not $force -and $sigs -and $sigs[$store] -eq $sig) { foreach ($g in $mine) { if (Test-GameInstalled $g $false) { $res.Add($g) } } }
            else {
                $read.Add($store)
                foreach ($g in @(& $(if ($store -eq 'Extra') { { Get-ExtraDirGames $extraDirs } } else { "Get-$($store.Substring(0, 1).ToUpper() + $store.Substring(1).ToLower())Games" }))) { if ($g) { $res.Add($g) } }
            }
            $newSigs[$store] = $sig
        } catch { $errors.Add($store); foreach ($g in $mine) { if (Test-GameInstalled $g $true) { $res.Add($g) } } }
        $n++
    }
    if ($SP) { $SP.Done = $n }
    $ids = @{}; foreach ($g in $res) { $ids[$g.Id] = $true }
    $gone = @(@($old) | Where-Object { $_ -and -not $ids.ContainsKey($_.Id) } | ForEach-Object { [string]$_.Name })
    return @{ Games = $res.ToArray(); Errors = $errors.ToArray(); Read = $read.ToArray(); Gone = $gone; Ms = $sw.ElapsedMilliseconds; Sigs = $newSigs }
}

function Load-LibraryFile {
    $r = @{ scanned = @(); manual = @(); owned = @(); sigs = @{}; scannedAt = '' }
    $j = Read-Json $LibFile
    if ($j) {
        $r.scanned = @(@($j.scanned) | Where-Object { $_ -and $_.Id })
        $r.manual  = @(@($j.manual)  | Where-Object { $_ -and $_.Id })
        $r.owned   = @(@($j.owned)   | Where-Object { $_ -and $_.Id -and $_.Name })
        if ($j.sigs) { $r.sigs = ConvertTo-Hash $j.sigs }
        if ($j.scannedAt) { $r.scannedAt = [string]$j.scannedAt }
    }
    return $r
}
function Save-Library {
    [void](Write-Json $LibFile @{ scanned = @($script:lib.scanned); manual = @($script:lib.manual); owned = @($script:lib.owned)
                                  sigs = $script:lib.sigs; scannedAt = $script:lib.scannedAt } 5)
}
# Unisce le fonti senza doppioni: stesso Id, stessa cartella vista da due negozi, gioco manuale dentro la cartella di un gioco trovato
function Build-Library($scanned, $manual) {
    $list = New-Object System.Collections.Generic.List[object]
    $ids = @{}; $dirs = @{}
    foreach ($src in @('Steam', 'Epic', 'GOG', 'Xbox', 'Ubisoft', 'EA', '')) {
        foreach ($g in @($scanned)) {
            if (-not $g -or -not $g.Id -or $ids.ContainsKey($g.Id)) { continue }
            if ($src) { if ($g.Source -ne $src) { continue } }
            $d = $(if ($g.Dir) { ([string]$g.Dir).TrimEnd('\', '/').ToLower() + '\' } else { '' })
            $dup = $false
            # due giochi dello stesso negozio possono dividere la cartella; tra negozi diversi e' lo stesso gioco
            if ($d) { foreach ($x in @($dirs.Keys)) { if ($dirs[$x] -ne $g.Source -and ($d.StartsWith($x) -or $x.StartsWith($d))) { $dup = $true; break } } }
            if ($dup) { continue }
            $ids[$g.Id] = $true; $list.Add($g); if ($d) { $dirs[$d] = $g.Source }
        }
    }
    foreach ($g in @($manual)) {
        if (-not $g -or -not $g.Id -or $ids.ContainsKey($g.Id)) { continue }
        $lp = ([string]$g.Launch).ToLower() -replace '/', '\'
        $dup = $false
        foreach ($d in $dirs.Keys) { if ($lp.StartsWith(($d -replace '/', '\'))) { $dup = $true; break } }
        if (-not $dup) { $ids[$g.Id] = $true; $list.Add($g) }
    }
    return , $list.ToArray()
}
# Lo stesso gioco installato davvero due volte (per esempio da Steam e da Epic): Id -> altri negozi
function Get-TwinStores($library) {
    $by = @{}; $out = @{}
    foreach ($g in @($library)) { $k = ([string]$g.Name).ToLower() -replace '[^\w]', ''; if ($k) { if (-not $by.ContainsKey($k)) { $by[$k] = New-Object System.Collections.ArrayList }; [void]$by[$k].Add($g) } }
    foreach ($l in $by.Values) { if ($l.Count -gt 1) { foreach ($g in $l) { $out[$g.Id] = @($l | Where-Object { $_.Id -ne $g.Id } | ForEach-Object { [string]$_.Source } | Select-Object -Unique) } } }
    return $out
}

# ---------------------------------------------------------------- Dati di Steam sul PC
# Ore giocate e ultima partita secondo Steam
# Giochi del tuo account che Steam conosce su questo PC, anche se non installati e mai avviati
function Get-SteamKnownIds($root, $acc) {
    $ids = @{}
    foreach ($d in @(Get-ChildItem (Join-Path $root "userdata/$acc") -Directory -ErrorAction SilentlyContinue)) { if ($d.Name -match '^\d{2,}$') { $ids[$d.Name] = $true } }
    # le immagini della libreria sono comuni a tutti gli account del PC: le uso solo se ce n'è uno
    $lu = Join-Path $root 'config/loginusers.vdf'
    $n = 0; if (Test-Path $lu) { $n = [regex]::Matches([IO.File]::ReadAllText($lu), '"\d{17}"\s*\{').Count }
    if ($n -eq 1) {
        foreach ($i in @(Get-ChildItem (Join-Path $root 'appcache/librarycache') -ErrorAction SilentlyContinue)) {
            if ($i.PSIsContainer) { if ($i.Name -match '^\d{2,}$') { $ids[$i.Name] = $true } }
            elseif ($i.Name -match '^(\d{2,})_library') { $ids[$Matches[1]] = $true }
        }
    }
    return @($ids.Keys)
}
# Dai dati già scaricati ricava i giochi non installati e gli identificativi ancora da controllare
function Get-OwnedList($apps, $details, $scanned) {
    $inst = @{}; foreach ($g in @($scanned)) { if ($g) { $inst[$g.Id] = $true } }
    $list = New-Object System.Collections.Generic.List[object]; $todo = New-Object System.Collections.Generic.List[string]
    # prima i giochi più giocati, poi gli altri
    foreach ($id in @($apps.Keys | Sort-Object { -[int]$apps[$_].Playtime }, { [long]$_ })) {
        if ($inst.ContainsKey("steam:$id")) { continue }
        if (-not $details.ContainsKey($id)) { $todo.Add($id); continue }
        $d = $details[$id]
        if ($d.type -ne 'game' -or -not $d.name) { continue }
        $list.Add([pscustomobject]@{ Id = "steam:$id"; Name = $d.name; Source = 'Steam'; Launch = "steam://rungameid/$id"; Process = ''; Dir = ''; Installed = $false })
    }
    return @{ List = $list.ToArray(); Todo = $todo.ToArray() }
}
function Read-SteamLocal {
    $out = @{}
    $root = Get-SteamRoot
    if (-not $root) { return $out }
    $u = Get-SteamUser
    if (-not $u) { return $out }
    try {
        $acc = [string](([uint64]$u.Id) - [uint64]76561197960265728)
        # giochi acquistati ma mai avviati qui: Steam non li scrive nelle ore, però ne tiene la cartella o le immagini
        foreach ($k in (Get-SteamKnownIds $root $acc)) { $out[$k] = @{ Playtime = 0; LastPlayed = [long]0 } }
        $f = Join-Path $root "userdata/$acc/config/localconfig.vdf"
        if (-not (Test-Path $f)) { return $out }
        $d = [Stellar.Vdf]::Parse([IO.File]::ReadAllText($f))
        $apps = $d['UserLocalConfigStore']['Software']['Valve']['Steam']['apps']
        if (-not $apps) { return $out }
        foreach ($k in @($apps.Keys)) {
            $a = $apps[$k]
            if ($a -isnot [System.Collections.IDictionary]) { continue }
            $pt = 0; $lp = [long]0
            if ($a.ContainsKey('Playtime'))   { [void][int]::TryParse([string]$a['Playtime'], [ref]$pt) }
            if ($a.ContainsKey('LastPlayed')) { [void][long]::TryParse([string]$a['LastPlayed'], [ref]$lp) }
            $out[[string]$k] = @{ Playtime = $pt; LastPlayed = $lp }
        }
    } catch { Write-Log "Dati di Steam non letti del tutto: $_" 'warn' }
    return $out
}
# Indice delle immagini nella cache di Steam (una sola lettura del disco invece di una per gioco)
function Get-SteamArtIndex {
    $idx = @{}
    $root = Get-SteamRoot
    if (-not $root) { return $idx }
    $lc = Join-Path $root 'appcache\librarycache'
    if (-not (Test-Path $lc)) { return $idx }
    foreach ($f in (Get-ChildItem $lc -Recurse -File -Include '*.jpg', '*.png' -ErrorAction SilentlyContinue)) {
        $n = $f.Name.ToLower()
        $id = $null; $file = $null
        if ($n -match '^(\d+)_(.+)$') { $id = $Matches[1]; $file = $Matches[2] }
        else {
            $rel = $f.FullName.Substring($lc.Length).TrimStart('\')
            if ($rel -match '^(\d+)\\') { $id = $Matches[1]; $file = $n }
        }
        if ($id -and $file) { $key = "$id|$file"; if (-not $idx.ContainsKey($key)) { $idx[$key] = $f.FullName } }
    }
    return $idx
}
function Load-Names {
    $h = @{}
    $j = Read-Json $NamesFile
    if ($j) {
        foreach ($p in $j.PSObject.Properties) {
            $e = @{}
            foreach ($q in $p.Value.PSObject.Properties) { $e[$q.Name] = [string]$q.Value }
            $h[$p.Name] = $e
        }
    }
    return $h
}
# Dati di un gioco dal negozio Steam (nome, tipo, descrizione, immagini) + immagini salvate in cache
function Get-SteamStoreDetails($id, $imgDir, $light) {
    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        $r = Invoke-RestMethod -Uri "https://store.steampowered.com/api/appdetails?appids=$id&l=italian" -TimeoutSec 8 -ErrorAction Stop
        if (-not $r) { return $null }   # troppe richieste: Steam risponde vuoto, riprovo più tardi
        $e = $r."$id"
        if ($e -and $e.success -and $e.data) {
            $desc = ([string]$e.data.short_description) -replace '<[^>]+>', '' -replace '&quot;', '"' -replace '&amp;', '&' -replace '&#39;', "'"
            $d = @{ name = [string]$e.data.name; type = [string]$e.data.type; header = [string]$e.data.header_image
                    bg = [string]$e.data.background_raw; desc = $desc.Trim(); at = (Get-Date).ToUniversalTime().ToString('o') }
            if ($imgDir) {
                if (-not (Test-Path $imgDir)) { New-Item -ItemType Directory -Force -Path $imgDir | Out-Null }
                foreach ($pair in @(@('header', "${id}_header.jpg"), @('bg', "${id}_bg.jpg"))) {
                    if ($light -and $pair[0] -eq 'bg') { continue }   # giochi da installare: basta la copertina
                    $u = $d[$pair[0]]
                    if ($u) {
                        $dest = Join-Path $imgDir $pair[1]
                        if (Test-Path -LiteralPath $dest) { continue }   # già sul PC: non la scarico di nuovo
                        try {
                            # prima in un file provvisorio: la finestra non deve mai leggere un'immagine a metà
                            Invoke-WebRequest -Uri $u -OutFile ($dest + '.tmp') -UseBasicParsing -TimeoutSec 10 -ErrorAction Stop
                            if ((Get-Item ($dest + '.tmp')).Length -ge 1024) { Move-Item ($dest + '.tmp') $dest -Force -ErrorAction Stop } else { Remove-Item ($dest + '.tmp') -Force }
                        } catch {}
                    }
                }
            }
            return $d
        }
        return @{ name = ''; type = 'none'; header = ''; bg = ''; desc = ''; at = (Get-Date).ToUniversalTime().ToString('o') }
    } catch { return $null }
}
function Get-SteamDetailsBatch($ids, $imgDir, $max, $light) {
    $out = @{}; $n = 0; $offline = $false
    foreach ($id in @($ids)) {
        if ($n -ge $max) { break }
        $d = Get-SteamStoreDetails $id $imgDir (@($light) -contains $id)
        if ($null -eq $d) { $offline = $true; break }
        $out[[string]$id] = $d; $n++
    }
    return @{ Details = $out; Offline = $offline }
}
# Copertine verticali che Steam non ha messo sul PC: una sola richiesta per tutti i giochi, poi scarico le immagini
function Get-SteamPortraits($ids, $imgDir) {
    $ids = @($ids | Where-Object { $_ -match '^\d+$' } | Select-Object -First 50)
    $r = @{ Done = @(); Saved = 0; Offline = $false }
    if ($ids.Count -eq 0) { return $r }
    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        $q = '{"ids":[' + (@($ids | ForEach-Object { '{"appid":' + $_ + '}' }) -join ',') + '],"context":{"language":"italian","country_code":"IT"},"data_request":{"include_assets":true}}'
        $a = Invoke-RestMethod -Uri ('https://api.steampowered.com/IStoreBrowseService/GetItems/v1/?input_json=' + [uri]::EscapeDataString($q)) -TimeoutSec 15 -ErrorAction Stop
    } catch { $r.Offline = $true; return $r }
    if (-not $a -or -not $a.response -or -not $a.response.store_items) { $r.Offline = $true; return $r }
    if (-not (Test-Path $imgDir)) { New-Item -ItemType Directory -Force -Path $imgDir | Out-Null }
    $failed = @{}
    foreach ($i in @($a.response.store_items)) {
        $id = [string]$i.appid
        if ($ids -notcontains $id -or -not $i.assets -or -not $i.assets.library_capsule -or -not $i.assets.asset_url_format) { continue }
        $u = 'https://shared.steamstatic.com/store_item_assets/' + ([string]$i.assets.asset_url_format).Replace('${FILENAME}', [string]$i.assets.library_capsule)
        $dest = Join-Path $imgDir "${id}_portrait.jpg"; $tmp = $dest + '.tmp'
        try {
            Invoke-WebRequest -Uri $u -OutFile $tmp -UseBasicParsing -TimeoutSec 10 -ErrorAction Stop
            # sotto i 4 KB è il riquadro vuoto di Steam, non una copertina
            if ((Get-Item -LiteralPath $tmp).Length -ge 4096) { Move-Item -LiteralPath $tmp $dest -Force -ErrorAction Stop; $r.Saved++ } else { Remove-Item -LiteralPath $tmp -Force }
        } catch { $failed[$id] = $true; Remove-Item -LiteralPath $tmp -Force -ErrorAction SilentlyContinue }
    }
    $r.Done = @($ids | Where-Object { -not $failed.ContainsKey($_) })
    return $r
}

# ---------------------------------------------------------------- Piano energetico
function Get-ActivePlan {
    [regex]::Match((powercfg /getactivescheme | Out-String), '[a-fA-F0-9]{8}-[a-fA-F0-9\-]{27}').Value.ToLower()
}
function Get-PlanList {
    @([regex]::Matches((powercfg /list | Out-String), '[a-fA-F0-9]{8}-[a-fA-F0-9\-]{27}') | ForEach-Object { $_.Value.ToLower() })
}
# Trova un piano "prestazioni" che esiste davvero (molti portatili hanno solo "Bilanciato"); se manca lo crea una volta
function Find-PerfPlan($pref) {
    $list = Get-PlanList
    foreach ($g in @($pref, $PlanUltimate, $PlanHigh)) { if ($g -and ($list -contains $g)) { return $g } }
    foreach ($tpl in @($PlanHigh, $PlanUltimate)) {
        $out = powercfg /duplicatescheme $tpl 2>$null | Out-String
        $g = [regex]::Match($out, '[a-fA-F0-9]{8}-[a-fA-F0-9\-]{27}').Value.ToLower()
        if ($g -and ((Get-PlanList) -contains $g)) { return $g }
    }
    return $null
}

# ---------------------------------------------------------------- Profili di ottimizzazione
function Get-ProfileOptions($name, $custom) {
    switch ($name) {
        'max'  { return @{ power = $true; close = $true;  lower = $true; ram = $true;  gamemode = $true;  dvr = $true;  gameprio = $true;  smart = $true } }
        'bal'  { return @{ power = $true; close = $false; lower = $true; ram = $false; gamemode = $true;  dvr = $false; gameprio = $false; smart = $true } }
        'none' { return @{ power = $false; close = $false; lower = $false; ram = $false; gamemode = $false; dvr = $false; gameprio = $false; smart = $false } }
        default {
            $h = @{}
            foreach ($k in @('power', 'close', 'lower', 'ram', 'gamemode', 'dvr', 'gameprio', 'smart')) { $h[$k] = [bool]$custom[$k] }
            return $h
        }
    }
}
function Get-ProfileLabel($name) {
    switch ($name) { 'max' { 'Massime prestazioni' } 'bal' { 'Equilibrato' } 'none' { 'Nessuna ottimizzazione' } 'custom' { 'Personalizzato' } default { 'Come la pagina Ottimizzazioni' } }
}

function Get-RegValue($key, $name) {
    try { $v = (Get-ItemProperty -LiteralPath $key -Name $name -ErrorAction Stop).$name; return $v } catch { return $null }
}
function Set-RegDword($key, $name, $value) {
    if (-not (Test-Path -LiteralPath $key)) { New-Item -Path $key -Force | Out-Null }
    Set-ItemProperty -LiteralPath $key -Name $name -Value $value -Type DWord
    return ((Get-RegValue $key $name) -eq $value)
}

# Esegue le ottimizzazioni scelte (gira in background). Restituisce cosa ripristinare a fine partita.
# Ogni passo viene verificato: nel registro compare solo quello che e' davvero successo.
# $OP (facoltativo) riceve l'avanzamento vero: Done passi finiti su Total, Text passo in corso.
function Invoke-Optimize($opts, $programs, $gameProc, $perfPref, $protected, $OP) {
    if (-not $OP) { $OP = @{} }
    $progN = $(if ($opts.close -or $opts.lower) { @($programs).Count } else { 0 })
    $OP.Done = 0; $OP.Total = @('power', 'gamemode', 'dvr', 'ram' | Where-Object { $opts[$_] }).Count + $progN
    $r = @{ plan = $null; perfPlan = $null; gamemode = 'skip'; dvr = $null; lowered = @(); closed = @(); done = 0; failed = 0 }
    $prot = @($protected | ForEach-Object { ([string]$_).ToLower() })
    if ($gameProc) { $prot += ([string]$gameProc).ToLower() }

    if ($opts.power) {
        $OP.Text = 'Piano energetico'
        Write-Event 'Piano energetico: cerco Prestazioni elevate' 'act'
        $before = Get-ActivePlan
        $target = Find-PerfPlan $perfPref
        if (-not $target) { Write-Event 'Piano energetico: questo PC non ha un piano Prestazioni elevate, resta quello attuale' 'warn'; $r.failed++ }
        else {
            $r.perfPlan = $target
            if ($before -eq $target) { Write-Event 'Piano energetico: già su Prestazioni elevate' 'ok'; $r.done++ }
            else {
                powercfg /setactive $target 2>$null
                if ((Get-ActivePlan) -eq $target) { $r.plan = $before; Write-Event 'Piano energetico: Prestazioni elevate attivo' 'ok'; $r.done++ }
                else { Write-Event 'Piano energetico: Windows non ha permesso il cambio' 'err'; $r.failed++ }
            }
        }
    }
    if ($opts.power) { $OP.Done++ }
    if ($opts.gamemode) {
        $OP.Text = 'Modalità Gioco di Windows'
        $k = 'HKCU:\Software\Microsoft\GameBar'
        $old = Get-RegValue $k 'AutoGameModeEnabled'
        try {
            if (Set-RegDword $k 'AutoGameModeEnabled' 1) {
                $r.gamemode = $(if ($null -eq $old) { 'absent' } else { [string][int]$old })
                Write-Event 'Modalità Gioco di Windows attivata' 'ok'; $r.done++
            } else { throw 'verifica' }
        } catch { Write-Event 'Modalità Gioco: impostazione non modificabile' 'err'; $r.failed++ }
    }
    if ($opts.gamemode) { $OP.Done++ }
    if ($opts.dvr) {
        $OP.Text = 'Registrazione della Game Bar'
        $k1 = 'HKCU:\System\GameConfigStore'; $k2 = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\GameDVR'
        $o1 = Get-RegValue $k1 'GameDVR_Enabled'; $o2 = Get-RegValue $k2 'AppCaptureEnabled'
        try {
            $a = Set-RegDword $k1 'GameDVR_Enabled' 0
            $b = Set-RegDword $k2 'AppCaptureEnabled' 0
            if ($a -and $b) {
                $r.dvr = @{ g = $(if ($null -eq $o1) { 'absent' } else { [string][int]$o1 }); a = $(if ($null -eq $o2) { 'absent' } else { [string][int]$o2 }) }
                Write-Event 'Registrazione Game Bar sospesa durante il gioco' 'ok'; $r.done++
            } else { throw 'verifica' }
        } catch { Write-Event 'Game Bar: impostazione non modificabile' 'err'; $r.failed++ }
    }
    if ($opts.dvr) { $OP.Done++ }
    $closed = New-Object System.Collections.ArrayList
    $lowered = New-Object System.Collections.ArrayList
    $base = [int]$OP.Done; $pi = 0
    foreach ($p in @($programs)) {
        if ($progN -eq 0) { break }
        $OP.Done = $base + $pi; $pi++
        $name = ([string]$p.name) -replace '\.exe$', ''
        $OP.Text = "Programmi in background: $name"
        if (-not $name) { continue }
        if ($prot -contains $name.ToLower()) { Write-Event "$name è protetto: non lo tocco" 'warn'; continue }
        $procs = @(Get-Process -Name $name -ErrorAction SilentlyContinue)
        if ($procs.Count -eq 0) { continue }
        if ($p.action -eq 'close' -and $opts.close) {
            $path = $null; try { $path = $procs[0].Path } catch {}
            if ($name -ieq 'OneDrive' -and $path) {
                try { Start-Process -FilePath $path -ArgumentList '/shutdown' -WindowStyle Hidden } catch {}
                # OneDrive finisce prima la sincronizzazione: aspetto fino a 6 secondi
                $sw = [Diagnostics.Stopwatch]::StartNew()
                while ($sw.ElapsedMilliseconds -lt 6000) { Start-Sleep -Milliseconds 250; if (@(Get-Process -Name $name -ErrorAction SilentlyContinue).Count -eq 0) { break } }
            } else {
                foreach ($pr in $procs) { try { [void]$pr.CloseMainWindow() } catch {} }
                # attesa di 3 secondi in tutto: un browser ha decine di processi e prima si aspettava per ognuno
                $sw = [Diagnostics.Stopwatch]::StartNew()
                foreach ($pr in $procs) { $ms = 3000 - $sw.ElapsedMilliseconds; if ($ms -le 0) { break }; try { [void]$pr.WaitForExit([int]$ms) } catch {} }
            }
            $left = @(Get-Process -Name $name -ErrorAction SilentlyContinue)
            if ($left.Count -eq 0) { Write-Event "$name chiuso" 'ok'; [void]$closed.Add(@{ name = $name; path = $path }); $r.done++ }
            else {
                # può chiudersi più tardi: lo segno lo stesso, a fine partita si riapre solo se non è in esecuzione
                Write-Event "$name non si è ancora chiuso: non lo forzo (nessun dato perso)" 'warn'; [void]$closed.Add(@{ name = $name; path = $path }); $r.failed++
            }
        }
        elseif ($p.action -eq 'kill' -and $opts.close) {
            $path = $null; try { $path = $procs[0].Path } catch {}
            try { $procs | Stop-Process -Force -ErrorAction Stop; Start-Sleep -Milliseconds 400 } catch {}
            if (@(Get-Process -Name $name -ErrorAction SilentlyContinue).Count -eq 0) { Write-Event "$name chiuso (forzato)" 'ok'; [void]$closed.Add(@{ name = $name; path = $path }); $r.done++ }
            else { Write-Event "${name}: chiusura non permessa" 'err'; $r.failed++ }
        }
        elseif ($p.action -eq 'lower' -and $opts.lower) {
            $ok = 0
            foreach ($pr in $procs) {
                $e = Set-LowPriority $pr.Id $pr.ProcessName ''
                if ($e) { $ok++; [void]$lowered.Add($e) } else { try { $pr.Refresh(); if ([string]$pr.PriorityClass -in @('BelowNormal', 'Idle')) { $ok++ } } catch {} }
            }
            if ($ok -gt 0) { Write-Event "$name rallentato (priorità bassa)" 'ok'; $r.done++ } else { Write-Event "${name}: priorità non modificabile" 'warn'; $r.failed++ }
        }
    }
    $r.closed = $closed.ToArray(); $r.lowered = $lowered.ToArray()
    $OP.Done = $base + $progN
    if ($opts.ram) {
        $OP.Text = 'Memoria RAM'
        Start-Sleep -Milliseconds 800
        $t = Invoke-TrimRam $prot
        Write-Event ("RAM alleggerita su {0} programmi" -f $t.Count) 'ok'; $r.done++; $OP.Done++
    }
    return $r
}
# Rimette tutto come prima (fine partita, chiusura di Stellar o recupero dopo un arresto improvviso)
function Invoke-Restore($r, $reopen) {
    if (-not $r) { return }
    if ($r.plan) {
        powercfg /setactive $r.plan 2>$null
        if ((Get-ActivePlan) -eq $r.plan) { Write-Event 'Piano energetico ripristinato' 'ok' } else { Write-Event 'Piano energetico: ripristino non riuscito, controlla in Opzioni risparmio energia' 'err' }
    }
    if ($r.gamemode -and ([string]$r.gamemode) -ne 'skip') {
        $k = 'HKCU:\Software\Microsoft\GameBar'
        try {
            if (([string]$r.gamemode) -eq 'absent') { Remove-ItemProperty -LiteralPath $k -Name 'AutoGameModeEnabled' -ErrorAction SilentlyContinue }
            else { [void](Set-RegDword $k 'AutoGameModeEnabled' ([int]$r.gamemode)) }
        } catch {}
    }
    if ($r.dvr) {
        try {
            foreach ($pair in @(@('HKCU:\System\GameConfigStore', 'GameDVR_Enabled', $r.dvr.g), @('HKCU:\Software\Microsoft\Windows\CurrentVersion\GameDVR', 'AppCaptureEnabled', $r.dvr.a))) {
                if (([string]$pair[2]) -eq 'absent') { Remove-ItemProperty -LiteralPath $pair[0] -Name $pair[1] -ErrorAction SilentlyContinue }
                else { [void](Set-RegDword $pair[0] $pair[1] ([int]$pair[2])) }
            }
            Write-Event 'Registrazione Game Bar ripristinata' 'ok'
        } catch {}
    }
    if ((Restore-Priorities $r.lowered) -gt 0) { Write-Event 'Priorità dei programmi rallentati ripristinata' 'ok' }
    $n = Restore-Priorities $r.smart
    if ($n -gt 0) { Write-Event "Priorità normale di nuovo per $n processi rallentati durante il gioco" 'ok' }
    if ($reopen) {
        foreach ($c in @($r.closed)) {
            if ($c.path -and (Test-Path -LiteralPath $c.path) -and -not (Get-Process -Name $c.name -ErrorAction SilentlyContinue)) {
                try {
                    if ($c.name -ieq 'OneDrive') { Start-Process -FilePath $c.path -ArgumentList '/background' } else { Start-Process -FilePath $c.path -WindowStyle Minimized }
                    Write-Event "$($c.name) riaperto" 'ok'
                } catch { Write-Event "$($c.name): non riesco a riaprirlo" 'warn' }
            }
        }
    }
}
function Save-RestoreState($r) { [void](Write-Json $StateFile $r 5) }
function Clear-RestoreState { Remove-Item -LiteralPath $StateFile -Force -ErrorAction SilentlyContinue; Remove-Item -LiteralPath ($StateFile + '.bak') -Force -ErrorAction SilentlyContinue }

function Invoke-TrimRam($skipNames) {
    $skip = @($Protected) + @($AntiCheat) + @($skipNames) | ForEach-Object { ([string]$_).ToLower() }
    $count = 0
    foreach ($p in (Get-Process)) {
        try {
            if ($p.WorkingSet64 -lt 50MB) { continue }
            if ($skip -contains $p.ProcessName.ToLower()) { continue }
            if ([Stellar.Native]::EmptyWorkingSet($p.Handle)) { $count++ }
        } catch {}
    }
    return @{ Count = $count }
}

# ---------------------------------------------------------------- Regolazioni di Windows (si tolgono spegnendo l'interruttore)
$TranspKey = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'
function Get-MouseAccelOff { $m = New-Object int[] 3; [void][Stellar.Native]::SpiArr(3, 0, $m, 0); return ($m[2] -eq 0) }
function Set-MouseAccel($off) {
    $m = $(if ($off) { [int[]](0, 0, 0) } else { [int[]](6, 10, 1) })
    [void][Stellar.Native]::SpiArr(4, 0, $m, 3)
    $ok = ((Get-MouseAccelOff) -eq [bool]$off)
    if ($ok) { Write-Event $(if ($off) { 'Accelerazione del mouse disattivata' } else { 'Accelerazione del mouse ripristinata' }) 'ok' }
    else { Write-Event 'Accelerazione del mouse: modifica non riuscita' 'err' }
    return $ok
}
function Get-AnimOff { $b = $true; [void][Stellar.Native]::SpiBool(0x1042, 0, [ref]$b, 0); return (-not $b) }
function Set-Anim($off) {
    [void][Stellar.Native]::SpiPtr(0x1043, 0, [IntPtr][int](-not $off), 3)
    $ok = ((Get-AnimOff) -eq [bool]$off)
    if ($ok) { Write-Event $(if ($off) { 'Animazioni di Windows ridotte' } else { 'Animazioni di Windows ripristinate' }) 'ok' } else { Write-Event 'Animazioni di Windows: modifica non riuscita' 'err' }
    return $ok
}
function Get-TranspOff { return ((Get-RegValue $TranspKey 'EnableTransparency') -eq 0) }
function Set-Transp($off) {
    try { $ok = Set-RegDword $TranspKey 'EnableTransparency' $(if ($off) { 0 } else { 1 }) } catch { $ok = $false }
    if ($ok) { Write-Event $(if ($off) { 'Trasparenze di Windows disattivate' } else { 'Trasparenze di Windows ripristinate' }) 'ok' } else { Write-Event 'Trasparenze non modificabili' 'err' }
    return $ok
}

# ---------------------------------------------------------------- Hardware
function Get-NvidiaSmi {
    $exe = $null
    try { $exe = (Get-Command nvidia-smi -ErrorAction SilentlyContinue).Source } catch {}
    if (-not $exe) {
        foreach ($c in @((Join-Path $env:ProgramFiles 'NVIDIA Corporation\NVSMI\nvidia-smi.exe'), (Join-Path $env:WINDIR 'System32\nvidia-smi.exe'))) { if (Test-Path $c) { $exe = $c; break } }
    }
    return $exe
}
# Uso della scheda video dai contatori di Windows: una sola lettura per tutti i programmi (prima una per ognuno, molto lenta)
function Read-WindowsGpu($st) {
    try {
        $eng = (New-Object Diagnostics.PerformanceCounterCategory('GPU Engine')).ReadCategory()['Utilization Percentage']
        $sum = 0.0; $now = @{}
        foreach ($n in @($eng.Keys)) {
            if ($n -notlike '*engtype_3d') { continue }
            $now[$n] = $eng[$n].Sample
            if ($st.ContainsKey($n)) { $sum += [Diagnostics.CounterSample]::Calculate($st[$n], $now[$n]) }
        }
        $st.Clear(); foreach ($n in $now.Keys) { $st[$n] = $now[$n] }
        $used = $null
        try {
            $mem = (New-Object Diagnostics.PerformanceCounterCategory('GPU Adapter Memory')).ReadCategory()['Dedicated Usage']
            foreach ($n in @($mem.Keys)) { $v = [double]$mem[$n].RawValue; if ($null -eq $used -or $v -gt $used) { $used = $v } }
        } catch {}
        return @{ Util = [math]::Min(100.0, $sum); Temp = $null; Used = $(if ($null -ne $used) { $used / 1MB } else { $null }); Total = $null; Clock = $null; Src = 'windows' }
    } catch { return $null }
}
function Read-NvidiaGpu($exe) {
    try {
        $o = & $exe --query-gpu=utilization.gpu,temperature.gpu,memory.used,memory.total,clocks.gr,name,driver_version --format=csv,noheader,nounits 2>$null
        $v = ((@($o) | Select-Object -First 1) -split ',\s*')
        if ($v.Count -lt 5) { return $null }
        $num = { param($x) $d = 0.0; if ([double]::TryParse(([string]$x).Trim(), [Globalization.NumberStyles]::Float, [Globalization.CultureInfo]::InvariantCulture, [ref]$d)) { $d } else { $null } }
        return @{ Util = (& $num $v[0]); Temp = (& $num $v[1]); Used = (& $num $v[2]); Total = (& $num $v[3]); Clock = (& $num $v[4])
                  Name = [string]$v[5]; Driver = [string]$v[6]; Src = 'nvidia-smi' }
    } catch { return $null }
}
# Informazioni che non cambiano (lette in background, salvate in cache)
function Get-StaticHwInfo {
    $h = @{ when = (Get-Date).ToUniversalTime().ToString('o') }
    try {
        $c = Get-CimInstance Win32_Processor -ErrorAction Stop | Select-Object -First 1
        $h.cpu = @{ name = ([string]$c.Name).Trim(); cores = [int]$c.NumberOfCores; threads = [int]$c.NumberOfLogicalProcessors; maxMhz = [int]$c.MaxClockSpeed
                    maker = [string]$c.Manufacturer; l3 = [int]$c.L3CacheSize }
    } catch { $h.cpu = $null }
    $gpus = New-Object System.Collections.ArrayList
    try {
        $vram = @{}
        $cls = 'HKLM:\SYSTEM\CurrentControlSet\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}'
        foreach ($k in (Get-ChildItem $cls -ErrorAction SilentlyContinue | Where-Object { $_.PSChildName -match '^\d{4}$' })) {
            try {
                $p = Get-ItemProperty $k.PSPath -ErrorAction Stop
                $q = $p.'HardwareInformation.qwMemorySize'
                if ($p.DriverDesc -and $q) { $vram[[string]$p.DriverDesc] = [double]$q }
            } catch {}
        }
        foreach ($v in (Get-CimInstance Win32_VideoController -ErrorAction Stop)) {
            $mem = $null
            if ($vram.ContainsKey([string]$v.Name)) { $mem = $vram[[string]$v.Name] } elseif ($v.AdapterRAM -gt 0) { $mem = [double]$v.AdapterRAM }
            $dd = $null; try { if ($v.DriverDate) { $dd = ([datetime]$v.DriverDate).ToString('yyyy-MM-dd') } } catch {}
            [void]$gpus.Add(@{ name = [string]$v.Name; driver = [string]$v.DriverVersion; driverDate = $dd; vram = $mem
                               res = $(if ($v.CurrentHorizontalResolution) { "{0} x {1}" -f $v.CurrentHorizontalResolution, $v.CurrentVerticalResolution } else { $null })
                               hz = $(if ($v.CurrentRefreshRate) { [int]$v.CurrentRefreshRate } else { $null }) })
        }
    } catch {}
    $h.gpus = $gpus.ToArray()
    try {
        $mods = @(Get-CimInstance Win32_PhysicalMemory -ErrorAction Stop)
        $slots = $null; try { $slots = [int](@(Get-CimInstance Win32_PhysicalMemoryArray -ErrorAction Stop) | Measure-Object -Property MemoryDevices -Sum).Sum } catch {}
        $ml = New-Object System.Collections.ArrayList
        foreach ($m in $mods) { [void]$ml.Add(@{ size = [double]$m.Capacity; speed = [int]$m.Speed; conf = [int]$m.ConfiguredClockSpeed; maker = ([string]$m.Manufacturer).Trim(); part = ([string]$m.PartNumber).Trim(); slot = [string]$m.DeviceLocator }) }
        $h.ram = @{ total = [double](($mods | Measure-Object -Property Capacity -Sum).Sum); modules = $ml.ToArray(); slots = $slots }
    } catch { $h.ram = $null }
    $disks = New-Object System.Collections.ArrayList
    try {
        $phys = @{}
        try { foreach ($pd in (Get-PhysicalDisk -ErrorAction Stop)) { $phys[[string]$pd.DeviceId] = @{ type = [string]$pd.MediaType; bus = [string]$pd.BusType; name = [string]$pd.FriendlyName } } } catch {}
        foreach ($ld in (Get-CimInstance Win32_LogicalDisk -Filter 'DriveType=3' -ErrorAction Stop)) {
            $t = $null; $bus = $null; $model = $null
            try {
                $num = (Get-Partition -DriveLetter ($ld.DeviceID.Substring(0, 1)) -ErrorAction Stop | Select-Object -First 1).DiskNumber
                if ($phys.ContainsKey([string]$num)) { $t = $phys[[string]$num].type; $bus = $phys[[string]$num].bus; $model = $phys[[string]$num].name }
            } catch {}
            [void]$disks.Add(@{ letter = [string]$ld.DeviceID; label = [string]$ld.VolumeName; size = [double]$ld.Size; free = [double]$ld.FreeSpace; type = $t; bus = $bus; model = $model })
        }
    } catch {}
    $h.disks = $disks.ToArray()
    try {
        $os = Get-CimInstance Win32_OperatingSystem -ErrorAction Stop
        $cs = $null; try { $cs = Get-CimInstance Win32_ComputerSystem -ErrorAction Stop } catch {}
        $dv = Get-RegValue 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' 'DisplayVersion'
        $ubr = Get-RegValue 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' 'UBR'
        $sbKey = 'HKLM:\SYSTEM\CurrentControlSet\Control\SecureBoot\State'
        $sb = Get-RegValue $sbKey 'UEFISecureBootEnabled'
        $h.sys = @{ caption = [string]$os.Caption; build = [string]$os.BuildNumber; ubr = $ubr; display = $dv; arch = [string]$os.OSArchitecture
                    secureBoot = $(if ($null -eq $sb) { $(if (Test-Path $sbKey) { 'off' } else { 'unknown' }) } elseif ($sb -eq 1) { 'on' } else { 'off' })
                    uefi = (Test-Path $sbKey); pcName = [string]$env:COMPUTERNAME
                    maker = $(if ($cs) { ([string]$cs.Manufacturer).Trim() } else { $null }); model = $(if ($cs) { ([string]$cs.Model).Trim() } else { $null })
                    boot = $(try { ([datetime]$os.LastBootUpTime).ToUniversalTime().ToString('o') } catch { $null }) }
    } catch { $h.sys = $null }
    return $h
}
# Servizi utili ai giochi: solo lettura, Stellar non li modifica
$GameServices = @(
    @{ n = 'GamingServices';         d = 'Gaming Services';          w = 'giochi Xbox e Game Pass' },
    @{ n = 'XblAuthManager';         d = 'Xbox Live Auth Manager';   w = 'accesso Xbox Live' },
    @{ n = 'Steam Client Service';   d = 'Steam Client Service';     w = 'installazioni e aggiornamenti Steam' },
    @{ n = 'EasyAntiCheat_EOS';      d = 'Easy Anti-Cheat (Epic)';   w = 'anti-cheat di molti giochi online' },
    @{ n = 'EasyAntiCheat';          d = 'Easy Anti-Cheat';          w = 'anti-cheat di molti giochi online' },
    @{ n = 'BEService';              d = 'BattlEye';                 w = 'anti-cheat' },
    @{ n = 'EABackgroundService';    d = 'EA Background Service';    w = 'app EA e giochi EA' },
    @{ n = 'Audiosrv';               d = 'Audio di Windows';         w = 'suono nei giochi' }
)
function Get-GameServicesState {
    $out = New-Object System.Collections.ArrayList
    foreach ($s in $GameServices) {
        $st = 'assente'; $start = ''
        try { $svc = Get-Service -Name $s.n -ErrorAction Stop; $st = [string]$svc.Status; try { $start = [string]$svc.StartType } catch {} } catch {}
        [void]$out.Add(@{ name = $s.d; what = $s.w; status = $st; start = $start })
    }
    return $out.ToArray()
}
function Get-TopProcesses($n) {
    $all = @(Get-Process | Where-Object { $_.ProcessName -ne 'Idle' } | Group-Object ProcessName | ForEach-Object {
        @{ Name = $_.Name; Mb = [double](($_.Group | Measure-Object WorkingSet64 -Sum).Sum / 1MB); Count = $_.Count }
    } | Sort-Object { $_.Mb } -Descending | Select-Object -First $n)
    return $all
}

# ---------------------------------------------------------------- Strumenti
function Invoke-CleanFolder($dirs, $olderThanHours) {
    $n = 0; $bytes = [double]0; $skipped = 0
    $limit = (Get-Date).AddHours(-$olderThanHours)
    foreach ($d in @($dirs)) {
        if (-not $d -or -not (Test-Path -LiteralPath $d)) { continue }
        foreach ($f in (Get-ChildItem -LiteralPath $d -Force -ErrorAction SilentlyContinue)) {
            try {
                if ($f.LastWriteTime -gt $limit) { $skipped++; continue }
                $size = 0.0
                if ($f.PSIsContainer) { $size = [double]((Get-ChildItem -LiteralPath $f.FullName -Recurse -Force -File -ErrorAction SilentlyContinue | Measure-Object Length -Sum).Sum) } else { $size = [double]$f.Length }
                Remove-Item -LiteralPath $f.FullName -Recurse -Force -ErrorAction Stop
                $n++; $bytes += $size
            } catch { $skipped++ }
        }
    }
    return @{ Count = $n; Bytes = $bytes; Skipped = $skipped }
}
function Test-PingHost($h) {
    $p = New-Object System.Net.NetworkInformation.Ping
    $ok = 0; $sum = 0; $max = 0
    for ($i = 0; $i -lt 4; $i++) {
        try { $r = $p.Send($h, 900); if ($r.Status -eq 'Success') { $ok++; $sum += $r.RoundtripTime; if ($r.RoundtripTime -gt $max) { $max = $r.RoundtripTime } } } catch {}
    }
    if ($ok -eq 0) { return @{ Host = $h; Ok = 0; Avg = $null; Max = $null } }
    return @{ Host = $h; Ok = $ok; Avg = [math]::Round($sum / $ok); Max = $max }
}
function Get-Gateway {
    try {
        foreach ($ni in [Net.NetworkInformation.NetworkInterface]::GetAllNetworkInterfaces()) {
            if ($ni.OperationalStatus -ne 'Up') { continue }
            foreach ($g in $ni.GetIPProperties().GatewayAddresses) { if ($g.Address.AddressFamily -eq 'InterNetwork' -and $g.Address.ToString() -ne '0.0.0.0') { return $g.Address.ToString() } }
        }
    } catch {}
    return $null
}

# ---------------------------------------------------------------- Avvio con Windows
$RunKey = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'
function Set-Autostart($on, $minimized) {
    try {
        if ($on) {
            $vbs = Join-Path $AppDir 'Avvia_Stellar.vbs'
            $cmd = '"' + (Join-Path $env:WINDIR 'System32\wscript.exe') + '" "' + $vbs + '"'
            if ($minimized) { $cmd += ' /min' }
            Set-ItemProperty -LiteralPath $RunKey -Name 'StellarLauncher' -Value $cmd
            return ((Get-RegValue $RunKey 'StellarLauncher') -eq $cmd)
        } else {
            Remove-ItemProperty -LiteralPath $RunKey -Name 'StellarLauncher' -ErrorAction SilentlyContinue
            return ($null -eq (Get-RegValue $RunKey 'StellarLauncher'))
        }
    } catch { return $false }
}
function Get-Autostart { return ($null -ne (Get-RegValue $RunKey 'StellarLauncher')) }

# ---------------------------------------------------------------- Aggiornamenti
# $true solo se la versione online e' PIU' NUOVA di quella installata (mai tornare indietro da soli)
function Test-NewerVersion($remote, $local) {
    $r = $null; $l = $null
    if ([version]::TryParse(([string]$remote).Trim(), [ref]$r) -and [version]::TryParse(([string]$local).Trim(), [ref]$l)) { return ($r -gt $l) }
    return $false
}
function Get-RemoteManifest($base) {
    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        $u = $base + 'update.json?t=' + [DateTime]::UtcNow.Ticks
        $r = Invoke-WebRequest -Uri $u -UseBasicParsing -TimeoutSec 8 -ErrorAction Stop
        return (ConvertFrom-Json -InputObject $r.Content)
    } catch { return $null }
}
function Get-FileSha256($path) {
    $sha = [Security.Cryptography.SHA256]::Create()
    $fs = [IO.File]::OpenRead($path)
    try { return ([BitConverter]::ToString($sha.ComputeHash($fs)).Replace('-', '').ToLower()) } finally { $fs.Dispose() }
}
# Controlla un file scaricato: non vuoto, impronta giusta (se update.json la indica), script leggibile, immagini vere
# Con $strict (scaricamento da Internet) l'impronta deve esserci per forza.
function Test-UpdateFile($path, $name, $manifest, $strict) {
    if (-not (Test-Path -LiteralPath $path)) { return "manca $name" }
    $len = (Get-Item -LiteralPath $path).Length
    if ($len -lt 16) { return "$name è vuoto o incompleto" }
    $exp = $null
    if ($manifest -and $manifest.sha256) { try { $exp = [string]$manifest.sha256.$name } catch {} }
    if ($strict -and -not $exp) { return "manca l'impronta di sicurezza di $name" }
    if ($exp) {
        if ((Get-FileSha256 $path) -ne $exp.ToLower()) { return "$name non corrisponde all'impronta attesa (download incompleto o modificato)" }
    }
    if ($name -like '*.ps1') {
        $errs = $null; $tok = $null
        [void][System.Management.Automation.Language.Parser]::ParseFile($path, [ref]$tok, [ref]$errs)
        if ($errs.Count -gt 0) { return "$name contiene errori" }
    }
    if ($name -like '*.png') { $b = [IO.File]::ReadAllBytes($path); if ($b[0] -ne 0x89 -or $b[1] -ne 0x50) { return "$name non è un'immagine valida" } }
    if ($name -like '*.ico') { $b = [IO.File]::ReadAllBytes($path); if ($b[0] -ne 0 -or $b[2] -ne 1) { return "$name non è un'icona valida" } }
    return $null
}
# Scarica tutti i file in una cartella temporanea e li verifica (background). Non tocca ancora il programma.
function Invoke-DownloadUpdate($base, $manifest) {
    $files = @($manifest.files)
    if ($files.Count -eq 0) { return @{ Ok = $false; Error = 'aggiornamento senza file' } }
    $tmp = Join-Path $env:TEMP ('stellar_upd_' + [guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Force -Path $tmp | Out-Null
    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        foreach ($name in $files) {
            if ($name -notmatch '^[A-Za-z0-9_\-]+\.(ps1|png|ico|vbs)$') { throw "nome file non ammesso: $name" }
            $dest = Join-Path $tmp $name
            Invoke-WebRequest -Uri ($base + $name + '?t=' + [DateTime]::UtcNow.Ticks) -OutFile $dest -UseBasicParsing -TimeoutSec 60 -ErrorAction Stop
            $e = Test-UpdateFile $dest $name $manifest $true
            if ($e) { throw $e }
        }
        # salvo anche l'elenco delle impronte: serve al controllo dei file del programma
        [IO.File]::WriteAllText((Join-Path $tmp 'update.json'), (ConvertTo-Json -InputObject $manifest -Depth 5), (New-Object Text.UTF8Encoding $false))
        return @{ Ok = $true; Dir = $tmp; Files = $files; Version = [string]$manifest.version }
    } catch {
        Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue
        return @{ Ok = $false; Error = [string]$_ }
    }
}
# Confronta i file installati con le impronte di update.json.
# 'ok' = tutto a posto, 'changed' = file mancanti o diversi, 'unknown' = impronte di un'altra versione
function Test-Installation($dir, $manifest, $version) {
    if (-not $manifest -or -not $manifest.sha256 -or ([string]$manifest.version) -ne $version) { return @{ State = 'unknown'; Bad = @() } }
    $bad = @()
    foreach ($n in @($manifest.files)) {
        $f = Join-Path $dir $n
        $exp = [string]$manifest.sha256.$n
        if (-not (Test-Path -LiteralPath $f)) { $bad += $n; continue }
        if ($exp -and (Get-FileSha256 $f) -ne $exp.ToLower()) { $bad += $n }
    }
    return @{ State = $(if ($bad.Count) { 'changed' } else { 'ok' }); Bad = $bad }
}
function Invoke-IntegrityCheck($dir, $version, $base) {
    $m = $null
    try { $m = ConvertFrom-Json -InputObject ([IO.File]::ReadAllText((Join-Path $dir 'update.json'), [Text.Encoding]::UTF8)) } catch {}
    $r = Test-Installation $dir $m $version
    if ($r.State -eq 'unknown' -and $base) { $r = Test-Installation $dir (Get-RemoteManifest $base) $version }
    return $r
}
$UpdBackupRoot = Join-Path $AppDir 'backup'
# Copia i file verificati nella cartella del programma, dopo aver salvato una copia di quelli attuali.
# Se una copia fallisce a meta', rimette subito tutti i file di prima.
function Install-UpdateFiles($srcDir, $files, $fromVersion) {
    $stamp = (Get-Date).ToString('yyyyMMdd_HHmmss')
    $bk = Join-Path $UpdBackupRoot ("{0}_{1}" -f $fromVersion, $stamp)
    try {
        New-Item -ItemType Directory -Force -Path $bk | Out-Null
        $mine = @(Get-ChildItem -LiteralPath $AppDir -File -ErrorAction SilentlyContinue | Where-Object { $_.Extension -match '^\.(ps1|png|ico|vbs|json)$' })
        foreach ($f in $mine) { Copy-Item -LiteralPath $f.FullName (Join-Path $bk $f.Name) -Force -ErrorAction Stop }
        Set-Content -LiteralPath (Join-Path $bk 'versione.txt') -Value $fromVersion -Encoding UTF8
    } catch { return @{ Ok = $false; Error = "copia di sicurezza non riuscita: $_" } }
    try {
        foreach ($name in $files) { Copy-Item -LiteralPath (Join-Path $srcDir $name) (Join-Path $AppDir $name) -Force -ErrorAction Stop }
        $um = Join-Path $srcDir 'update.json'
        if (Test-Path -LiteralPath $um) { Copy-Item -LiteralPath $um (Join-Path $AppDir 'update.json') -Force -ErrorAction SilentlyContinue }
    } catch {
        foreach ($f in (Get-ChildItem -LiteralPath $bk -File -ErrorAction SilentlyContinue)) { if ($f.Name -ne 'versione.txt') { Copy-Item -LiteralPath $f.FullName (Join-Path $AppDir $f.Name) -Force -ErrorAction SilentlyContinue } }
        return @{ Ok = $false; Error = "copia interrotta, ripristinati i file di prima ($_)" }
    }
    # tengo solo le ultime 3 copie
    @(Get-ChildItem -LiteralPath $UpdBackupRoot -Directory -ErrorAction SilentlyContinue | Sort-Object Name -Descending | Select-Object -Skip 3) |
        ForEach-Object { Remove-Item -LiteralPath $_.FullName -Recurse -Force -ErrorAction SilentlyContinue }
    return @{ Ok = $true; Backup = $bk }
}
function Get-UpdateBackups {
    return @(Get-ChildItem -LiteralPath $UpdBackupRoot -Directory -ErrorAction SilentlyContinue | Sort-Object Name -Descending | ForEach-Object {
        $v = $null; $vf = Join-Path $_.FullName 'versione.txt'
        if (Test-Path -LiteralPath $vf) { $v = ([IO.File]::ReadAllText($vf)).Trim() }
        @{ Dir = $_.FullName; Version = $v; Date = $_.CreationTime }
    })
}
function Restore-UpdateBackup($dir) {
    try {
        foreach ($f in (Get-ChildItem -LiteralPath $dir -File -ErrorAction Stop)) { if ($f.Name -ne 'versione.txt') { Copy-Item -LiteralPath $f.FullName (Join-Path $AppDir $f.Name) -Force -ErrorAction Stop } }
        return $true
    } catch { return $false }
}
# "Aggiorna da Download": cerca nella cartella Download lo ZIP di GitHub o un file Stellar_Launcher*.ps1
function Find-DownloadUpdate {
    $dl = Join-Path $env:USERPROFILE 'Downloads'
    $c = @(Get-ChildItem -LiteralPath $dl -File -ErrorAction SilentlyContinue | Where-Object { $_.Name -match '^(?i)(stellar.*\.zip|Stellar_Launcher.*\.ps1)$' } |
           Sort-Object LastWriteTime -Descending | Select-Object -First 1)
    if ($c.Count -eq 0) { return $null }
    return $c[0]
}
function Expand-DownloadUpdate($file) {
    $tmp = Join-Path $env:TEMP ('stellar_dl_' + [guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Force -Path $tmp | Out-Null
    try {
        if ($file.Extension -ieq '.zip') {
            Expand-Archive -LiteralPath $file.FullName -DestinationPath $tmp -Force
            $main = Get-ChildItem -LiteralPath $tmp -Recurse -Filter 'Stellar_Launcher.ps1' -File | Select-Object -First 1
            if (-not $main) { throw 'nello ZIP non c''è Stellar_Launcher.ps1' }
            $dir = $main.DirectoryName
            $m = $null; $uj = Join-Path $dir 'update.json'
            if (Test-Path -LiteralPath $uj) { $m = ConvertFrom-Json -InputObject ([IO.File]::ReadAllText($uj)) }
            $files = $(if ($m -and $m.files) { @($m.files) } else { @(Get-ChildItem -LiteralPath $dir -File | Where-Object { $_.Name -match '^[A-Za-z0-9_\-]+\.(ps1|png|ico|vbs)$' } | ForEach-Object { $_.Name }) })
            foreach ($n in $files) { $e = Test-UpdateFile (Join-Path $dir $n) $n $m; if ($e) { throw $e } }
            return @{ Ok = $true; Dir = $dir; Files = $files; Version = $(if ($m) { [string]$m.version } else { '?' }); Tmp = $tmp }
        } else {
            $e = Test-UpdateFile $file.FullName 'Stellar_Launcher.ps1' $null
            if ($e) { throw $e }
            if (-not ([IO.File]::ReadAllText($file.FullName) -match 'Stellar Launcher')) { throw 'il file non sembra Stellar Launcher' }
            Copy-Item -LiteralPath $file.FullName (Join-Path $tmp 'Stellar_Launcher.ps1')
            $ver = [regex]::Match([IO.File]::ReadAllText($file.FullName), '\$AppVersion\s*=\s*"([^"]+)"').Groups[1].Value
            return @{ Ok = $true; Dir = $tmp; Files = @('Stellar_Launcher.ps1'); Version = $(if ($ver) { $ver } else { '?' }); Tmp = $tmp }
        }
    } catch {
        Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue
        return @{ Ok = $false; Error = [string]$_ }
    }
}

# ---------------------------------------------------------------- FPS (tramite PresentMon, strumento gratuito di Intel)
function Find-PresentMon($configured) {
    if ($configured -and (Test-Path -LiteralPath $configured)) { return $configured }
    $c = @(Get-ChildItem -LiteralPath $AppDir -Filter 'PresentMon*.exe' -File -ErrorAction SilentlyContinue | Select-Object -First 1)
    if ($c.Count -gt 0) { return $c[0].FullName }
    return $null
}
# Legge le righe nuove del file CSV di PresentMon e aggiorna le statistiche
function Read-FpsCsv($st) {
    if (-not $st -or -not (Test-Path -LiteralPath $st.File)) { return $false }
    try {
        $fs = New-Object IO.FileStream($st.File, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::ReadWrite)
        try {
            if ($fs.Length -lt $st.Pos) { $st.Pos = 0 }
            [void]$fs.Seek($st.Pos, [IO.SeekOrigin]::Begin)
            $sr = New-Object IO.StreamReader($fs)
            $txt = $sr.ReadToEnd()
            $st.Pos = $fs.Position
        } finally { $fs.Dispose() }
    } catch { return $false }
    if (-not $txt) { return $false }
    $txt = $st.Rest + $txt
    $lines = $txt -split "`n"
    $st.Rest = $lines[-1]
    for ($i = 0; $i -lt $lines.Count - 1; $i++) {
        $ln = $lines[$i].TrimEnd("`r")
        if (-not $ln) { continue }
        $cols = $ln.Split(',')
        if ($st.Col -lt 0) {
            for ($c = 0; $c -lt $cols.Count; $c++) { if ($cols[$c] -eq 'MsBetweenPresents' -or $cols[$c] -eq 'FrameTime') { $st.Col = $c; break } }
            continue
        }
        if ($cols.Count -le $st.Col) { continue }
        $v = 0.0
        if ([double]::TryParse($cols[$st.Col], [Globalization.NumberStyles]::Float, [Globalization.CultureInfo]::InvariantCulture, [ref]$v) -and $v -gt 0 -and $v -lt 5000) {
            $st.Frames.Add($v)
            $st.SumAll += $v; $st.CountAll++
        }
    }
    while ($st.Frames.Count -gt 3000) { $st.Frames.RemoveAt(0) }
    return $true
}
function Get-FpsNow($st) {
    if (-not $st -or $st.Frames.Count -lt 5) { return $null }
    $sum = 0.0; $n = 0
    for ($i = $st.Frames.Count - 1; $i -ge 0; $i--) { $sum += $st.Frames[$i]; $n++; if ($sum -ge 1000) { break } }
    $fps = 1000.0 * $n / $sum
    $sorted = @($st.Frames | Sort-Object)
    $p99 = $sorted[[int][math]::Floor(($sorted.Count - 1) * 0.99)]
    $avgFt = ($st.Frames | Measure-Object -Average).Average
    $avgAll = $(if ($st.SumAll -gt 0) { 1000.0 * $st.CountAll / $st.SumAll } else { $null })
    return @{ Fps = $fps; Low = (1000.0 / $p99); FrameTime = $avgFt; Avg = $avgAll }
}
function New-FpsState($file) {
    return @{ File = $file; Pos = [long]0; Rest = ''; Col = -1; Frames = (New-Object System.Collections.Generic.List[double]); SumAll = 0.0; CountAll = 0 }
}

# ---------------------------------------------------------------- MOTORE PRESTAZIONI
# Misura CPU e RAM di ogni programma. Tutto resta su questo PC: niente viene scritto su disco o inviato.
function New-LoadState { return @{ T = [long]0; Prev = @{}; Denied = @{}; Round = 0 } }
function Measure-ProcessLoad($st) {
    $now = [Diagnostics.Stopwatch]::GetTimestamp()
    $sec = $(if ($st.T) { ($now - $st.T) / [double][Diagnostics.Stopwatch]::Frequency } else { 0 })
    $cores = [math]::Max(1, [Environment]::ProcessorCount)
    # i processi di sistema non si lasciano leggere: me li ricordo, così non spreco tempo a riprovare ogni volta
    $st.Round++
    if ($st.Round % 60 -eq 0) { $st.Denied = @{} }
    $cur = @{}
    $rows = New-Object System.Collections.ArrayList
    foreach ($p in [Diagnostics.Process]::GetProcesses()) {
        try {
            $id = $p.Id
            if ($id -le 4) { continue }
            $pct = $null
            if (-not $st.Denied.ContainsKey($id)) {
                try {
                    $t = $p.TotalProcessorTime.TotalSeconds
                    $cur[$id] = $t
                    if ($sec -gt 0 -and $st.Prev.ContainsKey($id) -and $t -ge $st.Prev[$id]) { $pct = [math]::Min(100.0, 100.0 * ($t - $st.Prev[$id]) / $sec / $cores) }
                } catch { $st.Denied[$id] = $true }
            }
            [void]$rows.Add(@{ Id = $id; Name = $p.ProcessName; Mb = $p.WorkingSet64 / 1MB; Cpu = $pct; Sess = $p.SessionId })
        } catch {} finally { $p.Dispose() }
    }
    $st.T = $now; $st.Prev = $cur
    return , $rows.ToArray()
}
# Somma i processi con lo stesso nome (un browser ne apre decine)
# e dice se gira nella sessione dell'utente (User) o se è un servizio di Windows
function Group-ProcessLoad($rows, $session) {
    $h = @{}
    foreach ($r in @($rows)) {
        if (-not $h.ContainsKey($r.Name)) { $h[$r.Name] = @{ Name = $r.Name; Cpu = 0.0; Mb = 0.0; Count = 0; User = $true } }
        $x = $h[$r.Name]; $x.Mb += $r.Mb; $x.Count++
        if ($null -ne $r.Cpu) { $x.Cpu += $r.Cpu }
        if ($null -ne $session -and $r.Sess -ne $session) { $x.User = $false }
    }
    return , @($h.Values)
}
# Sceglie i programmi che disturbano il gioco: sopra il limite di CPU per due misure di fila,
# aperti dall'utente (non servizi di Windows) e non presenti nell'elenco da non toccare.
function Select-NoisyProcess($rows, $hits, $limit, $skip, $session) {
    $out = @(); $seen = @{}
    foreach ($r in @($rows)) {
        if ($null -eq $r.Cpu -or $r.Cpu -lt $limit -or $r.Sess -ne $session) { continue }
        if ($skip -contains $r.Name.ToLower()) { continue }
        $seen[$r.Id] = $true
        $hits[$r.Id] = 1 + $(if ($hits.ContainsKey($r.Id)) { $hits[$r.Id] } else { 0 })
        if ($hits[$r.Id] -ge 2) { $out += $r }
    }
    foreach ($k in @($hits.Keys)) { if (-not $seen.ContainsKey($k)) { $hits.Remove($k) } }
    return , $out
}
# Abbassa la priorità di un processo e ricorda com'era. $null se non serve o non si può.
function Set-LowPriority($id, $name, $gameDir) {
    try {
        $p = Get-Process -Id $id -ErrorAction Stop
        if ($p.ProcessName -ne $name) { return $null }
        if ($gameDir) {
            $path = $null; try { $path = $p.Path } catch {}
            if (-not $path -or $path.StartsWith(($gameDir.TrimEnd('\') + '\'), [StringComparison]::OrdinalIgnoreCase)) { return $null }
        }
        $old = [string]$p.PriorityClass
        if ($old -notin @('Normal', 'AboveNormal')) { return $null }
        $e = @{ id = $id; name = $name; prio = $old; start = $p.StartTime.ToUniversalTime().Ticks.ToString() }
        $p.PriorityClass = 'BelowNormal'; $p.Refresh()
        if ([string]$p.PriorityClass -ne 'BelowNormal') { return $null }
        return $e
    } catch { return $null }
}
function Restore-Priorities($list) {
    $n = 0
    foreach ($e in @($list)) {
        if (-not $e -or -not $e.id) { continue }
        try {
            $p = Get-Process -Id ([int]$e.id) -ErrorAction Stop
            # stesso numero ma programma diverso: non lo tocco
            if ($p.ProcessName -ne $e.name -or $p.StartTime.ToUniversalTime().Ticks.ToString() -ne [string]$e.start) { continue }
            $p.PriorityClass = [string]$e.prio; $n++
        } catch {}
    }
    return $n
}
# Ciclo del motore (background). Mode: 'off' fermo, 'watch' pagina Prestazioni aperta, 'game' durante la partita.
function Invoke-EngineLoop($EN) {
    $st = New-LoadState; $hits = @{}; $mode = 'off'
    while ($EN.Run) {
        $m = [string]$EN.Mode
        if ($m -eq 'off') { $mode = 'off'; Start-Sleep -Milliseconds 700; continue }
        if ($m -ne $mode) {
            $mode = $m; $hits = @{}; $st = New-LoadState
            [void](Measure-ProcessLoad $st)
            Start-Sleep -Milliseconds 900
        }
        $rows = Measure-ProcessLoad $st
        $me = @($rows | Where-Object { $_.Id -eq $EN.MyPid })
        if ($me.Count) { $EN.Own = @{ Cpu = $me[0].Cpu; Mb = $me[0].Mb } }
        if ($m -eq 'watch') { $EN.List = Group-ProcessLoad $rows $EN.Session; $EN.Stamp = [long]$EN.Stamp + 1 }
        elseif ($EN.Smart) {
            $skip = @($EN.Skip)
            $noisy = Select-NoisyProcess $rows $hits ([double]$EN.Limit) $skip $EN.Session
            foreach ($x in @($noisy)) {
                if (-not $x -or $x.Id -eq $EN.GamePid -or $x.Id -eq $EN.MyPid) { continue }
                # il blocco evita che un processo venga rallentato mentre la fine partita sta già ripristinando
                [Threading.Monitor]::Enter($EN.Lock)
                try {
                    if ($EN.Mode -eq 'game') {
                        $e = Set-LowPriority $x.Id $x.Name $EN.GameDir
                        if ($e) { [void]$EN.Lowered.Add($e); Write-Event ("{0} usava il {1:N0}% del processore: rallentato fino a fine partita" -f $x.Name, $x.Cpu) 'ok' }
                    }
                } finally { [Threading.Monitor]::Exit($EN.Lock) }
                $hits.Remove($x.Id)
            }
        }
        $wait = $(if ($m -eq 'game') { 10000 } else { 2000 })
        for ($i = 0; $i -lt $wait -and $EN.Run -and $EN.Mode -eq $m; $i += 500) { Start-Sleep -Milliseconds 500 }
    }
    'fine'
}

# ---------------------------------------------------------------- BACKUP AUTOMATICO
# Per i percorsi di rete (\\server\cartella) controllo prima se il server risponde:
# Windows da solo può restare bloccato anche 20 secondi su un server spento.
function Test-PathHost($path, $ms) {
    $m = [regex]::Match([string]$path, '^\\\\([^\\]+)\\')
    if (-not $m.Success) { return $true }
    $c = New-Object Net.Sockets.TcpClient
    try {
        $h = $c.BeginConnect($m.Groups[1].Value, 445, $null, $null)
        if (-not $h.AsyncWaitHandle.WaitOne($ms)) { return $false }
        $c.EndConnect($h)
        return $true
    } catch { return $false } finally { $c.Close() }
}
function Get-PcFolder { $n = ([string]$env:COMPUTERNAME) -replace '[^A-Za-z0-9_\-]', '_'; if ($n) { return $n } else { return 'PC' } }
# Copia i dati in <cartella>\<nome del PC>\Stellar_<data>. La copia prende il nome definitivo solo quando è completa e riletta.
function Invoke-AutoBackup($root, $version, $keep) {
    if (-not (Test-PathHost $root 1500)) { return @{ Ok = $false; Offline = $true; Error = 'il server non risponde' } }
    $base = Join-Path $root (Get-PcFolder)
    $name = 'Stellar_' + (Get-Date).ToString('yyyyMMdd_HHmmss')
    $tmp = Join-Path $base ('in_corso_' + $name)
    try {
        New-Item -ItemType Directory -Force -Path $tmp -ErrorAction Stop | Out-Null
        $n = 0
        foreach ($f in (Get-ChildItem -LiteralPath $DataDir -File -Filter '*.json' -ErrorAction Stop)) {
            if ($f.Extension -ne '.json' -or $f.Name -eq 'state.json') { continue }
            $to = Join-Path $tmp $f.Name
            Copy-Item -LiteralPath $f.FullName $to -Force -ErrorAction Stop
            $null = ConvertFrom-Json -InputObject ([IO.File]::ReadAllText($to, [Text.Encoding]::UTF8)) -ErrorAction Stop
            $n++
        }
        if (-not (Test-Path -LiteralPath (Join-Path $tmp 'settings.json'))) { throw 'manca settings.json' }
        [IO.File]::WriteAllText((Join-Path $tmp 'versione.txt'), $version)
        Rename-Item -LiteralPath $tmp -NewName $name -ErrorAction Stop
        @(Get-ChildItem -LiteralPath $base -Directory -ErrorAction SilentlyContinue | Where-Object { $_.Name -match '^Stellar_\d{8}_\d{6}$' } | Sort-Object Name -Descending | Select-Object -Skip $keep) |
            ForEach-Object { Remove-Item -LiteralPath $_.FullName -Recurse -Force -ErrorAction SilentlyContinue }
        return @{ Ok = $true; Dir = (Join-Path $base $name); Count = $n }
    } catch {
        $err = [string]$_
        Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue
        return @{ Ok = $false; Offline = $false; Error = $err }
    }
}

# ---------------------------------------------------------------- RAPPORTO ERRORI (si crea solo su richiesta, non parte da solo)
function Hide-PrivateText($text, $names) {
    $t = [string]$text
    if ($env:USERPROFILE) { $t = $t -replace [regex]::Escape($env:USERPROFILE), '%USERPROFILE%' }
    $t = $t -replace '\\\\[^\\\s]+\\', '\\server\'
    $t = $t -replace '\b\d{1,3}\.\d{1,3}\.\d{1,3}\.\d{1,3}\b', 'x.x.x.x'
    foreach ($n in @($names)) { if ($n -and ([string]$n).Length -ge 3) { $t = $t -replace ('(?i)' + [regex]::Escape([string]$n)), '***' } }
    return $t
}
function New-ErrorReport($version, $names) {
    $dir = Join-Path $DataDir 'rapporti'
    New-Item -ItemType Directory -Force -Path $dir | Out-Null
    $log = ''
    try { $log = (@(Get-Content -LiteralPath $LogFile -Encoding UTF8 -Tail 300 -ErrorAction Stop) -join "`r`n") } catch { $log = 'registro non disponibile' }
    $txt = "Rapporto di Stellar Launcher $version`r`nCreato il {0}`r`nWindows {1}, PowerShell {2}`r`n`r`nNomi, indirizzi di rete e cartelle personali sono stati nascosti. Rileggilo prima di mandarlo a qualcuno.`r`n`r`n" -f (Get-Date).ToString('dd/MM/yyyy HH:mm'), [Environment]::OSVersion.Version, $PSVersionTable.PSVersion
    $f = Join-Path $dir ('rapporto_' + (Get-Date).ToString('yyyyMMdd_HHmmss') + '.txt')
    [IO.File]::WriteAllText($f, $txt + (Hide-PrivateText $log $names), (New-Object Text.UTF8Encoding $true))
    return $f
}

# ---------------------------------------------------------------- RETE: lettura di JSON e novità di Stellar
function Get-WebJson($uri, $method, $body, $token) {
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    $a = @{ Uri = $uri; UseBasicParsing = $true; TimeoutSec = 10; ErrorAction = 'Stop'; UserAgent = 'StellarLauncher (https://github.com/Pietrothegamer/stellar, 3.6)' }
    if ($method) { $a.Method = $method }
    if ($body) { $a.Body = $body; $a.ContentType = 'application/x-www-form-urlencoded' }
    if ($token) { $a.Headers = @{ Authorization = "Bearer $token" } }
    $r = Invoke-WebRequest @a
    # PowerShell 5.1 sbaglia gli accenti se il server non indica la codifica: leggo i byte come UTF-8
    $t = [Text.Encoding]::UTF8.GetString($r.RawContentStream.ToArray())
    if (-not $t.Trim()) { return $null }
    return (ConvertFrom-Json -InputObject $t)
}
# Accetta solo dati nel formato previsto e indirizzi di Discord o GitHub
function Convert-OnlineConfig($o) {
    $c = @{ clientId = ''; guildId = ''; invite = ''; news = @() }
    if (-not $o) { return $c }
    if ($o.discord) {
        if ([string]$o.discord.clientId -match '^\d{17,20}$') { $c.clientId = [string]$o.discord.clientId }
        if ([string]$o.discord.guildId -match '^\d{17,20}$') { $c.guildId = [string]$o.discord.guildId }
        if ([string]$o.discord.invite -match '^https://(discord\.gg|discord\.com/invite)/[A-Za-z0-9\-]+$') { $c.invite = [string]$o.discord.invite }
    }
    $l = @()
    foreach ($n in @($o.news)) {
        if (-not $n -or -not $n.title -or [string]$n.date -notmatch '^\d{4}-\d{2}-\d{2}$') { continue }
        $t = [string]$n.title; $x = [string]$n.text
        $u = $(if ([string]$n.url -match '^https://(github\.com|discord\.gg|discord\.com)/') { [string]$n.url } else { '' })
        $l += @{ date = [string]$n.date; title = $t.Substring(0, [math]::Min(90, $t.Length)); text = $x.Substring(0, [math]::Min(500, $x.Length)); url = $u }
    }
    $c.news = @($l | Sort-Object { $_.date } -Descending | Select-Object -First 10)
    return $c
}
function Get-OnlineConfig($base) {
    try {
        $o = Get-WebJson ($base + 'stellar_online.json?t=' + [DateTime]::UtcNow.Ticks)
        if ($o) { [void](Write-Json $OnlineFile $o 6); return (Convert-OnlineConfig $o) }
    } catch { Write-Log "Novità di Stellar non raggiungibili: $_" 'info' }
    return $null
}

# ---------------------------------------------------------------- DISCORD (solo API ufficiali, nessuna password e nessun token salvato)
$DiscordPort = 47835
function ConvertTo-Base64Url($bytes) { return [Convert]::ToBase64String($bytes).TrimEnd('=').Replace('+', '-').Replace('/', '_') }
function New-RandomText($n) {
    $b = New-Object byte[] $n
    $g = [Security.Cryptography.RandomNumberGenerator]::Create()
    try { $g.GetBytes($b) } finally { $g.Dispose() }
    return (ConvertTo-Base64Url $b)
}
function Get-PkceChallenge($verifier) {
    $sha = [Security.Cryptography.SHA256]::Create()
    try { return (ConvertTo-Base64Url ($sha.ComputeHash([Text.Encoding]::ASCII.GetBytes($verifier)))) } finally { $sha.Dispose() }
}
# Legge "GET /discord?code=...&state=..." e restituisce i parametri
function Read-CallbackQuery($line) {
    $h = @{}
    $m = [regex]::Match([string]$line, '^GET /discord\?(\S+) HTTP/')
    if (-not $m.Success) { return $null }
    foreach ($p in $m.Groups[1].Value.Split('&')) { $kv = $p -split '=', 2; if (@($kv).Count -eq 2) { $h[$kv[0]] = [Uri]::UnescapeDataString($kv[1].Replace('+', ' ')) } }
    return $h
}
# Aspetta la risposta di Discord su 127.0.0.1 (raggiungibile solo da questo PC)
function Wait-DiscordCallback($listener, $state, $seconds, $DC) {
    $end = (Get-Date).AddSeconds($seconds)
    while ((Get-Date) -lt $end -and $DC.Run -and -not $DC.CancelLogin) {
        if (-not $listener.Pending()) { Start-Sleep -Milliseconds 200; continue }
        $c = $listener.AcceptTcpClient()
        try {
            $c.ReceiveTimeout = 3000; $c.SendTimeout = 3000
            $ns = $c.GetStream()
            $rd = New-Object IO.StreamReader($ns, [Text.Encoding]::ASCII)
            $q = Read-CallbackQuery ($rd.ReadLine())
            while ($true) { $l = $rd.ReadLine(); if ([string]::IsNullOrEmpty($l)) { break } }
            $good = ($q -and $q.state -ceq $state)
            $msg = $(if (-not $good) { 'Pagina non valida.' } elseif ($q.code) { 'Fatto! Puoi chiudere questa pagina e tornare su Stellar.' } else { 'Collegamento annullato. Puoi chiudere questa pagina.' })
            $html = "<!doctype html><html lang=`"it`"><meta charset=`"utf-8`"><title>Stellar Launcher</title><body style=`"background:#080611;color:#fff;font-family:Segoe UI,sans-serif;display:grid;place-items:center;height:90vh`"><h2>$msg</h2></body></html>"
            $body = [Text.Encoding]::UTF8.GetBytes($html)
            $head = [Text.Encoding]::ASCII.GetBytes("HTTP/1.1 $(if ($good) { '200 OK' } else { '404 Not Found' })`r`nContent-Type: text/html; charset=utf-8`r`nContent-Length: $($body.Length)`r`nConnection: close`r`n`r`n")
            $ns.Write($head, 0, $head.Length); $ns.Write($body, 0, $body.Length); $ns.Flush()
            if ($good) { return $q }
        } catch {} finally { $c.Close() }
    }
    return $null
}
# Accesso ufficiale (OAuth2 con PKCE): si apre la pagina di Discord nel browser, Stellar legge solo nome e immagine
# e subito dopo restituisce il permesso. La password la vede solo Discord.
function Invoke-DiscordLogin($clientId, $port, $DC) {
    $redir = "http://127.0.0.1:$port/discord"
    $listener = New-Object Net.Sockets.TcpListener([Net.IPAddress]::Loopback, $port)
    try { $listener.Server.ExclusiveAddressUse = $true; $listener.Start() } catch { return @{ Ok = $false; Error = "la porta $port di questo PC è occupata da un altro programma" } }
    try {
        $verifier = New-RandomText 48; $state = New-RandomText 24
        $u = 'https://discord.com/oauth2/authorize?response_type=code&client_id={0}&scope=identify&state={1}&redirect_uri={2}&code_challenge={3}&code_challenge_method=S256' -f $clientId, $state, [Uri]::EscapeDataString($redir), (Get-PkceChallenge $verifier)
        Start-Process $u
        $q = Wait-DiscordCallback $listener $state 180 $DC
        if ($DC.CancelLogin) { return @{ Ok = $false; Error = 'annullato' } }
        if (-not $q) { return @{ Ok = $false; Error = 'nessuna risposta entro 3 minuti' } }
        if (-not $q.code) { return @{ Ok = $false; Error = 'annullato' } }
        $tk = Get-WebJson 'https://discord.com/api/oauth2/token' 'POST' @{ grant_type = 'authorization_code'; code = $q.code; redirect_uri = $redir; client_id = $clientId; code_verifier = $verifier }
        if (-not $tk -or -not $tk.access_token) { return @{ Ok = $false; Error = 'Discord non ha confermato l''accesso' } }
        try { $me = Get-WebJson 'https://discord.com/api/v10/users/@me' $null $null ([string]$tk.access_token) }
        finally { try { [void](Get-WebJson 'https://discord.com/api/oauth2/token/revoke' 'POST' @{ token = [string]$tk.access_token; token_type_hint = 'access_token'; client_id = $clientId }) } catch { Write-Log 'Discord: permesso non revocato subito, scade da solo' 'info' } }
        return @{ Ok = $true; Id = [string]$me.id; Name = [string]$(if ($me.global_name) { $me.global_name } else { $me.username }); Avatar = [string]$me.avatar }
    } catch { return @{ Ok = $false; Error = [string]$_.Exception.Message } } finally { $listener.Stop() }
}
# Widget pubblico del server: lo attiva chi gestisce il server Discord, non serve nessun accesso
function Get-DiscordWidget($guildId) {
    try {
        $w = Get-WebJson "https://discord.com/api/guilds/$guildId/widget.json"
        $m = @(@($w.members) | Where-Object { $_ } | Select-Object -First 24 | ForEach-Object { @{ name = [string]$_.username; status = [string]$_.status; game = [string]$(if ($_.game) { $_.game.name } else { '' }) } })
        return @{ Ok = $true; Name = [string]$w.name; Online = [int]$w.presence_count; Members = $m; Invite = [string]$w.instant_invite }
    } catch {
        $code = 0; try { $code = [int]$_.Exception.Response.StatusCode } catch {}
        return @{ Ok = $false; Error = $(if ($code -eq 403) { 'Il widget del server è spento: si attiva in Discord, Impostazioni server, Widget.' } else { 'Discord non risponde in questo momento.' }) }
    }
}
# --- Stato "sta giocando a...": canale locale ufficiale verso l'app Discord aperta sul PC
function New-DiscordActivity($game, $startUnix, $showGame) {
    $a = @{ details = 'Nel launcher'; state = 'Sceglie a cosa giocare'; instance = $false }
    if ($game) {
        $n = $(if ($showGame) { [string]$game } else { 'In partita' })
        if ($n.Length -gt 120) { $n = $n.Substring(0, 120) }
        if ($n.Length -lt 2) { $n = "$n " }
        $a.details = $n; $a.state = 'Avviato con Stellar'
        if ($startUnix) { $a.timestamps = @{ start = [long]$startUnix } }
    }
    return $a
}
function ConvertTo-DiscordFrame([int]$op, $obj) {
    $j = [Text.Encoding]::UTF8.GetBytes((ConvertTo-Json -InputObject $obj -Depth 8 -Compress))
    $b = New-Object byte[] (8 + $j.Length)
    [BitConverter]::GetBytes($op).CopyTo($b, 0); [BitConverter]::GetBytes([int]$j.Length).CopyTo($b, 4); $j.CopyTo($b, 8)
    return , $b
}
function Send-DiscordFrame($pipe, [int]$op, $obj) {
    $b = ConvertTo-DiscordFrame $op $obj
    if (-not $pipe.WriteAsync($b, 0, $b.Length).Wait(3000)) { throw 'Discord non risponde' }
}
# $rd: @{ Pipe; Buf; Need; Got; Task; Op }. Restituisce un messaggio completo oppure $null se non c'è ancora.
function New-DiscordReader($pipe) { return @{ Pipe = $pipe; Buf = (New-Object byte[] 8); Got = 0; Task = $null; Op = -1 } }
function Read-DiscordFrame($rd, $ms) {
    $end = (Get-Date).AddMilliseconds($ms)
    while ($true) {
        if (-not $rd.Task) { $rd.Task = $rd.Pipe.ReadAsync($rd.Buf, $rd.Got, $rd.Buf.Length - $rd.Got) }
        $left = [int][math]::Max(0, ($end - (Get-Date)).TotalMilliseconds)
        if (-not $rd.Task.Wait($left)) { return $null }
        $n = $rd.Task.Result; $rd.Task = $null
        if ($n -le 0) { throw 'Discord chiuso' }
        $rd.Got += $n
        if ($rd.Got -lt $rd.Buf.Length) { continue }
        if ($rd.Op -lt 0) {
            $op = [BitConverter]::ToInt32($rd.Buf, 0); $len = [BitConverter]::ToInt32($rd.Buf, 4)
            if ($op -lt 0 -or $op -gt 4 -or $len -lt 0 -or $len -gt 1MB) { throw 'risposta di Discord non valida' }
            $rd.Op = $op; $rd.Got = 0
            if ($len -gt 0) { $rd.Buf = New-Object byte[] $len; continue }
            $rd.Buf = New-Object byte[] 0
        }
        $txt = [Text.Encoding]::UTF8.GetString($rd.Buf)
        $f = @{ Op = $rd.Op; Data = $(if ($txt) { ConvertFrom-Json -InputObject $txt } else { $null }) }
        $rd.Op = -1; $rd.Got = 0; $rd.Buf = New-Object byte[] 8
        return $f
    }
}
# $DC (condiviso con la finestra): Run, On, ClientId, Activity, Ver, Status ('off', 'wait', 'ok', 'refused')
function Invoke-DiscordLoop($DC) {
    $pipe = $null; $rd = $null; $sent = -1; $next = [datetime]::MinValue; $idUsed = ''
    while ($DC.Run) {
        try {
            if (-not $DC.On -or -not $DC.ClientId) {
                if ($pipe) { $pipe.Dispose(); $pipe = $null }
                $DC.Status = 'off'; $next = [datetime]::MinValue
                Start-Sleep -Milliseconds 700; continue
            }
            if (-not $pipe) {
                if ((Get-Date) -lt $next) { Start-Sleep -Milliseconds 700; continue }
                $next = (Get-Date).AddSeconds(20)
                foreach ($i in 0..9) {
                    $p = New-Object IO.Pipes.NamedPipeClientStream('.', "discord-ipc-$i", [IO.Pipes.PipeDirection]::InOut, [IO.Pipes.PipeOptions]::Asynchronous)
                    try { $p.Connect(60); $pipe = $p; break } catch { $p.Dispose() }
                }
                if (-not $pipe) { $DC.Status = 'wait'; continue }
                $idUsed = [string]$DC.ClientId
                $rd = New-DiscordReader $pipe
                Send-DiscordFrame $pipe 0 @{ v = 1; client_id = $idUsed }
                $f = Read-DiscordFrame $rd 5000
                if (-not $f -or $f.Op -ne 1 -or $f.Data.evt -ne 'READY') {
                    Write-Log ("Discord ha rifiutato il collegamento: {0}" -f $(if ($f -and $f.Data) { $f.Data.message } else { 'nessuna risposta' })) 'warn'
                    $pipe.Dispose(); $pipe = $null; $DC.Status = 'refused'; $next = (Get-Date).AddSeconds(60); continue
                }
                $DC.Status = 'ok'; $sent = -1
            }
            if ($sent -ne $DC.Ver) {
                $v = $DC.Ver
                Send-DiscordFrame $pipe 1 @{ cmd = 'SET_ACTIVITY'; args = @{ pid = $DC.Pid; activity = $DC.Activity }; nonce = [guid]::NewGuid().ToString() }
                $sent = $v
            }
            $f = Read-DiscordFrame $rd 700
            if ($f) {
                if ($f.Op -eq 3) { Send-DiscordFrame $pipe 4 $f.Data }
                elseif ($f.Op -eq 2) { throw 'Discord ha chiuso il collegamento' }
                elseif ($f.Data -and $f.Data.evt -eq 'ERROR') { Write-Log ("Discord: {0}" -f $f.Data.data.message) 'warn' }
            }
        } catch {
            if ($pipe) { try { $pipe.Dispose() } catch {}; $pipe = $null }
            $DC.Status = 'wait'; $next = (Get-Date).AddSeconds(20)
        }
    }
    if ($pipe) { try { $pipe.Dispose() } catch {} }
    'fine'
}
