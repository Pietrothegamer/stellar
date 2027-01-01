# Apre davvero Stellar su Windows, visita tutte le pagine, prova una partita finta e salva le immagini.
# Uso: powershell -File tests\prova_finestra.ps1 -Out cartella
param([string]$Out = (Join-Path $env:TEMP 'stellar_prova'), [string]$Theme = 'viola')
$tRoot = Split-Path $PSScriptRoot
New-Item -ItemType Directory -Force -Path $Out | Out-Null
$env:APPDATA = Join-Path $Out 'appdata'
$tData = Join-Path $env:APPDATA 'StellarLauncher'
New-Item -ItemType Directory -Force -Path $tData | Out-Null
$tRes = Join-Path $Out 'esito.txt'
[IO.File]::WriteAllText($tRes, "incompleto`r`n")
# due programmi finti: un gioco che non fa niente e un programma che occupa il processore
$tGame = Join-Path $Out 'gioco'; New-Item -ItemType Directory -Force -Path $tGame | Out-Null
Add-Type -TypeDefinition 'public class G { public static void Main() { System.Threading.Thread.Sleep(600000); } }' -OutputAssembly (Join-Path $tGame 'giocofinto.exe') -OutputType ConsoleApplication
Add-Type -TypeDefinition 'public class H { public static void Main() { var t = System.Diagnostics.Stopwatch.StartNew(); while (t.Elapsed.TotalMinutes < 5) { } } }' -OutputAssembly (Join-Path $Out 'disturbo.exe') -OutputType ConsoleApplication
$tHog = $null
# Steam finto con 9 giochi installati e uno mai finito di scaricare; due giochi a mano, di cui uno senza più il file
. (Join-Path $PSScriptRoot 'finto_steam.ps1')
$tSteam = New-FakeSteam (Join-Path $Out 'steam') 9 133 (Join-Path $tData 'steam_names.json')
$tExe = Join-Path $tGame 'giocofinto.exe'
$tNow = (Get-Date).ToUniversalTime()
[IO.File]::WriteAllText((Join-Path $tData 'settings.json'), (ConvertTo-Json @{ opt = @{ close = $false; ram = $false; dvr = $false; power = $false }; profile = 'custom'; theme = $Theme; minimizeOnGame = $false; favs = @('steam:9003', 'steam:9005'); steamLinked = $true } -Depth 5))
[IO.File]::WriteAllText((Join-Path $tData 'library.json'), (ConvertTo-Json @{ scanned = @(@{ Id = 'steam:777'; Name = 'Gioco disinstallato'; Source = 'Steam'; Launch = 'steam://rungameid/777'; Process = ''; Dir = 'C:\non\esiste' })
    manual = @(@{ Id = 'manual:prova'; Name = 'Gioco di prova'; Source = 'Manuale'; Launch = $tExe; Process = 'giocofinto'; Dir = $tGame; Exe = $tExe }, @{ Id = 'manual:sparito'; Name = 'Gioco sparito'; Source = 'Manuale'; Launch = 'C:\non\esiste\x.exe'; Process = 'x'; Dir = '' }) } -Depth 5))
[IO.File]::WriteAllText((Join-Path $tData 'stats.json'), (ConvertTo-Json @{ total = 90000; games = @{ 'steam:2807960' = 60000; 'steam:9002' = 30000; 'steam:777' = 3600 }; last = @{ 'steam:2807960' = $tNow.AddHours(-20).ToString('o'); 'steam:9002' = $tNow.AddDays(-3).ToString('o') } }))
function T-Click($b) { $b.RaiseEvent((New-Object Windows.RoutedEventArgs ([Windows.Controls.Primitives.ButtonBase]::ClickEvent))) }
function T-Title { return (@($heroTitle.Children | ForEach-Object { $_.Text }) -join ' ') }
$script:tErr = New-Object System.Collections.ArrayList
$script:tNote = New-Object System.Collections.ArrayList
function T-Check($name, $ok) { [void]$script:tNote.Add($(if ($ok) { "ok      $name" } else { "ERRORE  $name" })); if (-not $ok) { [void]$script:tErr.Add($name) } }
function T-Shot($name) {
    $win.UpdateLayout()
    $el = $win.Content
    $bmp = New-Object Windows.Media.Imaging.RenderTargetBitmap ([int]$el.ActualWidth), ([int]$el.ActualHeight), 96, 96, ([Windows.Media.PixelFormats]::Pbgra32)
    $bmp.Render($el)
    $enc = New-Object Windows.Media.Imaging.PngBitmapEncoder
    $enc.Frames.Add([Windows.Media.Imaging.BitmapFrame]::Create($bmp))
    $fs = [IO.File]::Create((Join-Path $Out "$name.png")); try { $enc.Save($fs) } finally { $fs.Dispose() }
}
$script:tSteps = New-Object System.Collections.Queue
function T-Add($wait, [scriptblock]$do) { $script:tSteps.Enqueue(@{ Wait = $wait; Do = $do }) }
Add-Type -TypeDefinition @'
using System; using System.Runtime.InteropServices;
public static class TBar {
  [StructLayout(LayoutKind.Sequential, Pack = 4)] public struct K { public Guid F; public uint P; }
  [StructLayout(LayoutKind.Sequential)] public struct V { public ushort T, A, B, C; public IntPtr P, Q; }
  [ComImport, Guid("886D8EEB-8CF2-4446-8D02-CDBA1DBDCF99"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
  interface IS { void C(out uint n); void A(uint i, out K k); void G(ref K k, out V v); }
  [DllImport("shell32.dll", PreserveSig = false)] static extern void SHGetPropertyStoreForWindow(IntPtr h, ref Guid i, out IS s);
  public static string Get(IntPtr h, uint p) { var g = typeof(IS).GUID; IS s; SHGetPropertyStoreForWindow(h, ref g, out s); var k = new K(); k.F = new Guid("9F4C2855-9F79-4B39-A8D0-E1D42DE1D5F3"); k.P = p; V v; s.G(ref k, out v); return v.T == 31 ? Marshal.PtrToStringUni(v.P) : ""; }
}
'@
T-Add 9 { $h = (New-Object Windows.Interop.WindowInteropHelper $win).Handle
    T-Check 'barra delle applicazioni: identita di Stellar' ([TBar]::Get($h, 5) -eq 'Pietrothegamer.StellarLauncher' -and [TBar]::Get($h, 2) -like '*wscript.exe" "*Avvia_Stellar.vbs"' -and [TBar]::Get($h, 3) -like '*Stellar.ico,0') }
T-Add 1 { T-Check 'finestra aperta' $script:opened; T-Check 'suggerimenti con durata normale' ([Windows.Controls.ToolTipService]::GetShowDuration($btnScan) -eq 30000 -and [Windows.Controls.ToolTipService]::GetShowDuration($coverSize) -eq 30000); T-Check 'nessuna parte fallita all''avvio' ($script:startErrors -eq 0); T-Shot '01_home'
    T-Check "pulsante principale AVVIA GIOCO ($($lblStartText.Text))" ($lblStartText.Text -eq 'AVVIA GIOCO' -and $btnStart.IsEnabled)
    T-Check "in evidenza l'ultimo gioco giocato ($($script:selected.Name))" ($script:selected.Id -eq 'steam:2807960')
    [void]$script:tNote.Add("        finestra attiva: $($win.IsActive), titoli in movimento: $($titleTimer.IsEnabled), scheda video: $(-not $script:softRender)")
    $script:tT1 = T-Title; if (-not $titleTimer.IsEnabled) { Step-HeroTitle } }
T-Add 8 { $t2 = T-Title; T-Check "titolo cambiato da solo: '$script:tT1' poi '$t2'" ($t2 -and $t2 -ne $script:tT1); T-Shot '01_home_titolo2'
    $script:cfg.titles = $false; Update-Motion; T-Check 'titoli disattivabili' (-not $titleTimer.IsEnabled -and $heroTitle.Children.Count -gt 0); $script:cfg.titles = $true; Update-Motion
    $ids = @($script:Library | ForEach-Object { $_.Id })
    T-Check "libreria: solo installati ($($ids.Count))" ($ids.Count -eq 10 -and $ids -notcontains 'steam:777' -and $ids -notcontains 'steam:9999' -and $ids -notcontains 'manual:sparito')
    $script:cfg.titles = $false; $script:cfg.titles = $true }
# finestra di scelta: si apre, mostra solo i giochi installati e non avvia niente da sola
T-Add 1 { T-Click $btnStart }
T-Add 3 { T-Check 'la finestra AVVIA GIOCO è aperta e nessun gioco è partito' ($launchLayer.Visibility -eq 'Visible' -and $script:state -eq 'ready' -and -not (Get-Process giocofinto -ErrorAction SilentlyContinue))
    T-Check "schede dei giochi installati ($($wpLaunch.Children.Count))" ($wpLaunch.Children.Count -eq 10); T-Check 'nessuna modalità prima della scelta' ($launchInfo.Visibility -ne 'Visible'); T-Shot '01_scelta'
    T-Click (@($wpLaunch.Children | Where-Object { $_.Tag.Id -eq 'steam:2807960' })[0]) }
T-Add 2 { T-Check 'informazioni del gioco e due modalità' ($launchInfo.Visibility -eq 'Visible' -and $lName.Text -eq 'Battlefield 6' -and $btnLOpt.IsEnabled -and $script:state -eq 'ready'); T-Shot '01_scelta_gioco'
    $txtLaunchSearch.Text = 'prova' }
T-Add 2 { T-Check 'ricerca nella finestra' ($wpLaunch.Children.Count -eq 1); T-Click $wpLaunch.Children[0]; T-Click $btnLPlain }
T-Add 9 { T-Check 'avvio normale: partita in corso senza ottimizzazioni' ($script:state -eq 'game' -and -not $script:optimized -and -not $script:restore -and $launchLayer.Visibility -ne 'Visible'); T-Check 'cronometro della sessione' ($lblSession.Text -ne '00:00:00'); Get-Process giocofinto -ErrorAction SilentlyContinue | Stop-Process -Force }
T-Add 7 { T-Check 'avvio normale: ore registrate' ($script:state -eq 'ready' -and @($script:sessions).Count -eq 1 -and -not $script:sessions[0].opt -and [double]$script:stats.games['manual:prova'] -gt 1) }
# un gioco disinstallato mentre Stellar è aperto
T-Add 1 { Show-Page 'Lib' }
T-Add 2 { T-Shot '10_Lib'; $n = @($wpGames.Children | Where-Object { $_ -is [Windows.Controls.TextBlock] } | ForEach-Object { $_.Text }); T-Check "sezioni ($($n -join ', '))" (($n -join '|') -eq 'Recenti|Preferiti|Tutti i giochi')
    Remove-FakeGame $tSteam 9004; Start-Scan $false }
T-Add 4 { T-Check 'disinstallato: sparito dalla libreria' (-not (Find-Game 'steam:9004') -and @($script:Library).Count -eq 9 -and @($wpGames.Children | Where-Object { $_.Tag -and $_.Tag.Id -eq 'steam:9004' }).Count -eq 0)
    $script:cfg.sort = 'hours'; Render-Library; T-Check 'ordine per ore giocate' ($wpGames.Children[0].Tag.Id -eq 'steam:2807960'); $script:cfg.sort = 'name'
    $txtSearch.Text = 'cometa'; }
T-Add 2 { T-Check 'ricerca in libreria' ($wpGames.Children.Count -eq 1); $txtSearch.Text = ''; $script:cfg.view = 'list'; Render-Library }
T-Add 2 { T-Shot '10_Lib_elenco'; $script:cfg.view = 'grid'; Render-Library; Open-Detail (Find-Game 'steam:9002') }
T-Add 2 { T-Shot '10_Lib_dettaglio'; Save-Cover $script:libSel (Join-Path $tSteam 'appcache\librarycache\9001\library_600x900.jpg'); T-Check 'copertina scelta a mano' ((Get-CoverArt $script:libSel).Src -like '*copertine*_v.jpg'); Close-Detail; Show-Dialog 'Uno' 'x' 'ok'; Close-Dialog; Show-Dialog 'Due' 'y' 'ok' }
T-Add 1 { T-Check 'una finestra riaperta subito non si chiude' ($dlgLayer.Visibility -eq 'Visible' -and $dlgTitle.Text -eq 'Due'); Close-Dialog; T-Check 'dettaglio chiuso' ($detailLayer.Visibility -ne 'Visible') }
T-Add 1 { Show-Page 'Perf' }
T-Add 7 { T-Check 'elenco dei programmi pieno' (@($script:EN.List).Count -gt 5 -and $script:perfRows[0].Row.Visibility -eq 'Visible'); T-Check 'consumo di Stellar misurato' ($lblPerfOwn.Text -match 'MB'); T-Shot '02_prestazioni'
    $svc = @(Get-Process | Where-Object { $_.SessionId -ne $script:EN.Session } | ForEach-Object { $_.ProcessName })
    $bad = @($script:perfRows | Where-Object { $_.Row.Visibility -eq 'Visible' -and $_.Btn.Visibility -eq 'Visible' -and ($svc -contains $_.Btn.Tag -or -not (Test-CanSlow $_.Btn.Tag)) } | ForEach-Object { $_.Btn.Tag })
    T-Check "Rallenta in gioco assente sui servizi di Windows ($($bad -join ', '))" ($bad.Count -eq 0)
    $n = @($script:cfg.programs).Count; Add-SlowProgram 'MpDefenderCoreService'; T-Check 'Defender non si può aggiungere' (@($script:cfg.programs).Count -eq $n) }
T-Add 1 { $script:perfSort = 'Mb'; $script:perfStamp = -1; Build-PerfSort; Update-PerfPage; $script:turboSwitch.IsChecked = $true; Start-Turbo }
T-Add 6 { T-Check 'prestazioni elevate attive' ([bool]$script:turbo -and (Test-Path $StateFile)); T-Shot '03_prestazioni_attive' }
T-Add 1 { Stop-Turbo; T-Check 'prestazioni elevate spente' (-not $script:turbo -and -not (Test-Path $StateFile)) }
T-Add 1 { Show-Page 'Disc' }
T-Add 5 { T-Check 'motore fermo fuori dalla pagina' ($script:EN.Mode -eq 'off'); T-Shot '04_discord' }
# aspetto della pagina con un account e un server collegati (dati finti, niente rete)
T-Add 1 { $script:online.clientId = '123456789012345678'; $script:online.invite = 'https://discord.gg/prova'; $script:cfg.discord.id = 'x'; $script:cfg.discord.name = 'Giocatore di prova'; Render-Discord; Load-Widget }
T-Add 1 { T-Shot '05_discord_collegato'; $script:online.clientId = ''; $script:cfg.discord.id = ''; $script:cfg.discord.name = '' }
T-Add 1 { $script:cfg.discord.presence = $true; Update-Presence }
T-Add 1 { Show-Page 'Set'; T-Check 'cartella non valida rifiutata' (-not (Set-AutoDir 'pippo')); T-Check 'cartella valida accettata' (Set-AutoDir (Join-Path $Out 'server')); $script:cfg.autoBackup.on = $true; Run-AutoBackup $true; Check-Integrity $true }
T-Add 6 {
    T-Check 'backup automatico fatto' (@(Get-AutoBackups).Count -eq 1 -and [bool]$script:cfg.autoBackup.last)
    T-Check "file integri ($($lblIntegrity.Text))" ($lblIntegrity.Text -like 'Tutti i file*')
    T-Shot '06_impostazioni'; $pgSet.ScrollToVerticalOffset([math]::Max(0, $pgSet.ScrollableHeight - 720))
}
T-Add 1 { T-Shot '07_impostazioni_backup'; $pgSet.ScrollToEnd() }
T-Add 1 { T-Shot '08_impostazioni_fine'; Show-RestoreBackup }
T-Add 1 { T-Check 'il backup automatico si può ripristinare' ($dlgBody.Children.Count -ge 2); T-Shot '09_ripristino'; Close-Dialog }
foreach ($k in 'Opt', 'Tools', 'Pc', 'Fps', 'Cloud') { $kk = $k; T-Add 1 ([scriptblock]::Create("Show-Page '$kk'")); T-Add 3 ([scriptblock]::Create("T-Shot '10_$kk'")) }
T-Add 1 {
    $script:tHog = Start-Process (Join-Path $Out 'disturbo.exe') -WindowStyle Hidden -PassThru
    $script:tHog.PriorityClass = 'Normal'   # su GitHub i programmi partono già con priorità bassa
    Show-Page 'Home'; Open-Launch (Find-Game 'manual:prova'); T-Click $btnLOpt
}
T-Add 32 {
    T-Check 'avvio ottimizzato: partita rilevata' ($script:state -eq 'game' -and $script:optimized)
    T-Check 'titoli fermi durante il gioco' (-not $titleTimer.IsEnabled)
    T-Check 'motore attivo in partita' ($script:EN.Mode -eq 'game')
    $script:tHog.Refresh()
    T-Check "programma di disturbo rallentato ($($script:tHog.PriorityClass))" ([string]$script:tHog.PriorityClass -eq 'BelowNormal')
    $j = ConvertTo-Hash (Read-Json $StateFile)
    T-Check 'ripristino salvato su disco' (@(@($j.restore.smart) | Where-Object { $_.name -eq 'disturbo' }).Count -eq 1)
    T-Shot '11_in_gioco'
    Get-Process giocofinto -ErrorAction SilentlyContinue | Stop-Process -Force
}
T-Add 8 {
    $script:tHog.Refresh()
    T-Check 'partita finita' ($script:state -eq 'ready')
    T-Check "priorità ripristinata ($($script:tHog.PriorityClass))" ([string]$script:tHog.PriorityClass -eq 'Normal')
    T-Check 'sessione registrata' (@($script:sessions).Count -eq 2 -and $script:sessions[1].opt)
    T-Shot '12_fine_partita'
    $script:tHog.Kill()
}
T-Add 1 { Apply-WindowMode 'compact'; Show-Page 'Home' }
T-Add 2 { T-Shot '13_compatta_home'; Show-Page 'Perf' }
T-Add 3 { T-Check 'la barra laterale entra nella finestra compatta' ($navPanel.ActualHeight + $profileBox.ActualHeight -le $sideBody.ActualHeight); T-Shot '13_compatta' }
# PC senza giochi installati ma con 133 giochi Steam acquistati
T-Add 1 { Apply-WindowMode 'normal'; $script:lib.scanned = @(); $script:lib.manual = @(); Rebuild-Library; Sync-Selection; $script:cfg.filter = 'all'; Show-Page 'Lib'; Render-Library }
T-Add 2 { T-Shot '14_vuota'; $script:tBtn = @($wpGames.Children[0].Children | Where-Object { $_ -is [Windows.Controls.StackPanel] })[0].Children[0]
    T-Check "nessun installato: messaggio e pulsante '$($script:tBtn.Content)'" ($wpGames.Children.Count -eq 1 -and $script:tBtn.Content -eq 'Vedi i giochi da installare')
    $w = @($wpFilters.Children[0].TranslatePoint((New-Object Windows.Point 0, 0), $pgLib).Y, $btnSteamLink.TranslatePoint((New-Object Windows.Point 0, 0), $pgLib).Y, $sName.TranslatePoint((New-Object Windows.Point 0, 0), $pgLib).Y)
    T-Check 'barra in alto su una riga sola' ([math]::Abs($w[1] - $w[2]) -lt 2 -and $w[0] -gt $w[1] -and $btnSteamLink.TranslatePoint((New-Object Windows.Point $btnSteamLink.ActualWidth, 0), $pgLib).X -le $pgLib.ActualWidth + 1)
    T-Click $script:tBtn }
T-Add 1 { $zzc = @($wpGames.Children | Where-Object { $_ -is [Windows.Controls.Button] }); $zzn = @($zzc | Where-Object { [math]::Abs($_.TranslatePoint((New-Object Windows.Point 0, 0), $wpGames).Y - $zzc[0].TranslatePoint((New-Object Windows.Point 0, 0), $wpGames).Y) -lt 2 }).Count; $zzl = $zzn * ($zzc[0].ActualWidth + $zzc[0].Margin.Left + $zzc[0].Margin.Right); $zzv = $svLib.ActualWidth - 24 - $zzl
    T-Check "copertine: riga piena, $zzn per riga, avanzano $([int]$zzv)" ($zzv -ge 0 -and $zzv -le $zzn); $zzg = $zzc[0].Content.Children[0]; T-Check 'copertine in proporzione 2 a 3' ([math]::Abs($zzg.Height / $zzg.Width - 1.5) -lt 0.01) }
T-Add 1 { T-Click $btnSteamLink }
T-Add 2 { T-Check "Collega negozi: 6 righe ($($script:storeRows.Count))" ($dlgLayer.Visibility -eq 'Visible' -and $dlgBody.Children.Count -eq 6 -and @(@('Steam', 'Epic', 'GOG', 'Xbox', 'EA', 'Ubisoft') | Where-Object { -not $script:storeRows.ContainsKey($_) -or -not $script:storeRows[$_].Button.Content }).Count -eq 0)
    T-Check 'Collega negozi: la finestra non ha bisogno di scorrere' ($dlgCard.ActualHeight -lt 620); T-Shot '14_negozi'; Close-Dialog }
T-Add 1 { $script:zzw = $wpGames.Children[0].Content.Width; $sldCover.Value = 240 }
T-Add 2 { $zza = $wpGames.Children[0].Content.Width; T-Check "cursore delle copertine: da $($script:zzw) a $zza" ($zza -ge 240 -and $zza -gt $script:zzw -and $script:cfg.coverSize -eq 240); T-Shot '14_copertine_grandi'; $sldCover.Value = 160 }
T-Add 1 { $zzk = $script:cfg.anim; $script:cfg.anim = $false; Set-Ring $ringGpu 100; $zz1 = $ringGpu.StrokeDashOffset; Set-Ring $ringGpu 0; $zz0 = $ringGpu.StrokeDashOffset; $script:cfg.anim = $zzk; T-Check "cerchio pieno e vuoto ($zz1, $zz0)" ([math]::Abs($zz1) -lt 0.1 -and [math]::Abs($zz0 - 42.41) -lt 0.1); T-Check 'stelle dello sfondo disegnate' ($starsA.Data -and $starsB.Data) }
T-Add 3 { T-Check 'copertina verticale con il nome nuovo di Steam' ((Get-CoverArt (@($script:Owned | Where-Object { $_.Id -eq 'steam:20002' })[0])).Kind -eq 'portrait'); T-Check "da installare: 133 giochi, schede create poche alla volta ($($wpGames.Children.Count))" ($script:cfg.filter -eq 'todo' -and @($script:Owned).Count -eq 133 -and $script:libShown -eq 133 -and $wpGames.Children.Count -lt 80); T-Shot '14_da_installare'
    for ($i = 0; $i -lt 12; $i++) { $svLib.ScrollToEnd(); $win.UpdateLayout(); [Windows.Threading.Dispatcher]::CurrentDispatcher.Invoke([Action]{ }, 'Background') }
    T-Check "scorrendo compaiono tutti ($($wpGames.Children.Count))" ($wpGames.Children.Count -eq 133); Open-Detail $script:Owned[0] }
T-Add 2 { T-Check 'dettaglio: si installa, non si avvia' ($btnDInstall.Visibility -eq 'Visible' -and $btnDStart.Visibility -ne 'Visible' -and $btnDPlain.Visibility -ne 'Visible'); T-Shot '14_dettaglio_da_installare'
    Close-Detail; Start-Game $script:Owned[0] $false; T-Check 'un gioco non installato non parte' ($script:state -eq 'ready'); Open-Launch $null }
T-Add 2 { T-Check 'AVVIA GIOCO: solo installati, quindi vuota' ($wpLaunch.Children.Count -eq 0 -and $launchEmpty.Visibility -eq 'Visible'); T-Shot '14_scelta_vuota'; Close-Launch }
T-Add 1 {
    $f = New-ErrorReport $AppVersion @($env:USERNAME, $env:COMPUTERNAME)
    T-Check 'rapporto errori senza nome utente' (-not ([IO.File]::ReadAllText($f)).Contains($env:USERPROFILE))
    T-Check 'copia giornaliera presente' (@(Get-ChildItem $SnapDir -Directory).Count -eq 1)
    $log = @(Get-Content -LiteralPath $LogFile -Encoding UTF8)
    foreach ($x in @($log | Where-Object { $_ -match '\[(ERR|FATAL)\]' })) { [void]$script:tErr.Add($x) }
    # errori scritti dai lavori in background: [nome] messaggio
    foreach ($x in @($log | Where-Object { $_ -match '\[WARN\] \[[a-z\-]+\]' })) { [void]$script:tNote.Add("avviso  $x") }
    $txt = ($script:tNote -join "`r`n") + "`r`n`r`n" + $(if ($script:tErr.Count) { "NON SUPERATA`r`n" + ($script:tErr -join "`r`n") } else { 'SUPERATA' }) + "`r`n"
    [IO.File]::WriteAllText($tRes, $txt, (New-Object Text.UTF8Encoding $true))
    Remove-FakeSteam
    $script:skipCloseAsk = $true; $win.Close()
}
# Se la finestra non risponde per 75 secondi scrive dove si e' fermata e chiude la prova
Add-Type -TypeDefinition @'
using System; using System.Diagnostics; using System.IO; using System.Threading;
public static class TWatch {
  public static long Beat = DateTime.UtcNow.Ticks;
  public static void Touch() { Interlocked.Exchange(ref Beat, DateTime.UtcNow.Ticks); }
  public static void Start(string file) {
    Thread main = Thread.CurrentThread;
    Thread w = new Thread(() => {
      while (true) {
        Thread.Sleep(2000);
        if (new TimeSpan(DateTime.UtcNow.Ticks - Interlocked.Read(ref Beat)).TotalSeconds < 75) continue;
        File.WriteAllText(file, "bloccata");
        for (int i = 0; i < 3; i++) {
          string s = "";
#pragma warning disable 618
          try { main.Suspend(); try { s = new StackTrace(main, false).ToString(); } finally { main.Resume(); } } catch (Exception e) { s = e.Message; }
#pragma warning restore 618
          File.AppendAllText(file, "\r\n=== " + i + "\r\n" + s); Thread.Sleep(1500);
        }
        Process.GetCurrentProcess().Kill();
      }
    });
    w.IsBackground = true; w.Start();
  }
}
'@
Add-Type -AssemblyName PresentationFramework, WindowsBase
$tTimer = New-Object Windows.Threading.DispatcherTimer
$tTimer.Interval = [TimeSpan]::FromSeconds(1)
$script:tLeft = -1
$tTimer.Add_Tick({
    [TWatch]::Touch()
    if ($script:tSteps.Count -eq 0) { $tTimer.Stop(); return }
    if ($script:tLeft -lt 0) { $script:tLeft = $script:tSteps.Peek().Wait }
    $script:tLeft--
    if ($script:tLeft -gt 0) { return }
    $script:tLeft = -1
    $st = $script:tSteps.Dequeue()
    [IO.File]::WriteAllText((Join-Path $Out 'passo.txt'), ([string]$st.Do).Trim())   # se la finestra si blocca si vede dove
    try { & $st.Do } catch { [void]$script:tErr.Add("$_ $($_.ScriptStackTrace)") }
})
$tTimer.Start()
[TWatch]::Start((Join-Path $Out 'stallo.txt'))
. (Join-Path $tRoot 'Stellar_Launcher.ps1')
