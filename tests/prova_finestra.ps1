# Apre davvero Stellar su Windows, visita tutte le pagine, prova una partita finta e salva le immagini.
# Uso: powershell -File tests\prova_finestra.ps1 -Out cartella
param([string]$Out = (Join-Path $env:TEMP 'stellar_prova'))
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
T-Add 9 { T-Check 'finestra aperta' $script:opened; T-Check 'nessuna parte fallita all''avvio' ($script:startErrors -eq 0); T-Shot '01_home' }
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
# Steam finto: tre giochi acquistati e nessuno installato, il quarto va cercato davvero nel negozio
$tKey = 'HKCU:\Software\Valve\Steam'; $tSteam = $false
if (-not (Test-Path $tKey) -and -not (Test-Path "${env:ProgramFiles(x86)}\Steam")) {
    $tSteam = $true; $sr = Join-Path $Out 'steam'
    New-Item -ItemType Directory -Force -Path (Join-Path $sr 'config'), (Join-Path $sr 'userdata\12345\config') | Out-Null
    [IO.File]::WriteAllText((Join-Path $sr 'config\loginusers.vdf'), '"users" { "76561197960278073" { "PersonaName" "Prova" "MostRecent" "1" } }')
    [IO.File]::WriteAllText((Join-Path $sr 'userdata\12345\config\localconfig.vdf'), '"UserLocalConfigStore" { "Software" { "Valve" { "Steam" { "apps" { "101" { "Playtime" "90" } "102" { } "103" { } "620" { } } } } } }')
    New-Item -Path $tKey -Force | Out-Null; Set-ItemProperty $tKey SteamPath $sr
    T-Add 1 { foreach ($x in 101, 102, 103) { $script:details["$x"] = @{ name = "Gioco di prova $x"; type = 'game'; header = ''; bg = ''; desc = '' } }; Show-Page 'Lib'; Connect-Steam }
    T-Add 12 {
        $o = @($script:Library | Where-Object { $_.Name -like 'Gioco di prova 10*' })
        T-Check "giochi Steam non installati in libreria da soli ($($o.Count))" ($o.Count -eq 3 -and @($o | Where-Object { Is-Installed $_ }).Count -eq 0)
        [void]$script:tNote.Add("        negozio Steam: 620 = $($script:details['620'].name), $($lblLibInfo.Text)")
        T-Shot '10_Lib_steam'; Get-SteamOwned
    }
    T-Add 2 { T-Check 'filtro Da installare' ($wpGames.Children.Count -ge 4 -and $script:cfg.filter -eq 'todo'); $script:cfg.filter = 'all'; Remove-Item $tKey -Recurse }
}
foreach ($k in 'Lib', 'Opt', 'Tools', 'Pc', 'Fps', 'Cloud') { $kk = $k; T-Add 1 ([scriptblock]::Create("Show-Page '$kk'")); T-Add 3 ([scriptblock]::Create("T-Shot '10_$kk'")) }
T-Add 1 {
    $script:tHog = Start-Process (Join-Path $Out 'disturbo.exe') -WindowStyle Hidden -PassThru
    $script:tHog.PriorityClass = 'Normal'   # su GitHub i programmi partono già con priorità bassa
    $script:cfg.minimizeOnGame = $false; $script:cfg.opt.close = $false; $script:cfg.opt.ram = $false; $script:cfg.opt.dvr = $false; $script:cfg.opt.power = $false; $script:cfg.profile = 'custom'
    $g = [pscustomobject]@{ Id = 'manual:prova'; Name = 'Gioco di prova'; Source = 'Manuale'; Launch = (Join-Path $tGame 'giocofinto.exe'); Process = 'giocofinto'; Dir = $tGame }
    Start-Game $g $true
}
T-Add 32 {
    T-Check 'partita rilevata' ($script:state -eq 'game')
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
    T-Check 'sessione registrata' (@($script:sessions).Count -eq 1)
    T-Shot '12_fine_partita'
    $script:tHog.Kill()
}
T-Add 1 { Apply-WindowMode 'compact'; Show-Page 'Perf' }
T-Add 3 { T-Check 'la barra laterale entra nella finestra compatta' ($navPanel.ActualHeight + $profileBox.ActualHeight -le $sideBody.ActualHeight); T-Shot '13_compatta' }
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
    $script:skipCloseAsk = $true; $win.Close()
}
Add-Type -AssemblyName PresentationFramework, WindowsBase
$tTimer = New-Object Windows.Threading.DispatcherTimer
$tTimer.Interval = [TimeSpan]::FromSeconds(1)
$script:tLeft = -1
$tTimer.Add_Tick({
    if ($script:tSteps.Count -eq 0) { $tTimer.Stop(); return }
    if ($script:tLeft -lt 0) { $script:tLeft = $script:tSteps.Peek().Wait }
    $script:tLeft--
    if ($script:tLeft -gt 0) { return }
    $script:tLeft = -1
    $st = $script:tSteps.Dequeue()
    try { & $st.Do } catch { [void]$script:tErr.Add("$_ $($_.ScriptStackTrace)") }
})
$tTimer.Start()
. (Join-Path $tRoot 'Stellar_Launcher.ps1')
