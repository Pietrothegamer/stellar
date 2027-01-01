# Stellar Launcher - libreria giochi + ottimizzazione automatica (versione 3.6.1)
# File principale: collega l'interfaccia (Stellar_UI.ps1) al motore (Stellar_Core.ps1).
param([switch]$Minimized, [switch]$Restart)

$script:swStart = [Diagnostics.Stopwatch]::StartNew()
$AppVersion = "3.6.1"
$AppDir     = $PSScriptRoot
$ErrorActionPreference = 'Continue'
Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase, System.Windows.Forms, System.Drawing, Microsoft.VisualBasic

# Errore grave all'avvio: lo spiego e propongo di tornare alla versione precedente
function Show-Fatal($err) {
    $msg = [string]$err
    try { if ($err.InvocationInfo -and $err.InvocationInfo.ScriptLineNumber) { $msg += " (riga $($err.InvocationInfo.ScriptLineNumber) di $([IO.Path]::GetFileName($err.InvocationInfo.ScriptName)))" } } catch {}
    try {
        $dd = Join-Path $env:APPDATA 'StellarLauncher'
        if (-not (Test-Path $dd)) { New-Item -ItemType Directory -Force -Path $dd | Out-Null }
        [IO.File]::AppendAllText((Join-Path $dd 'stellar.log'), ("{0:yyyy-MM-dd HH:mm:ss} [FATAL] {1}`r`n{2}`r`n" -f (Get-Date), $msg, $err.ScriptStackTrace), [Text.Encoding]::UTF8)
    } catch {}
    $bkRoot = Join-Path $AppDir 'backup'
    $bk = @(Get-ChildItem -LiteralPath $bkRoot -Directory -ErrorAction SilentlyContinue | Sort-Object Name -Descending | Select-Object -First 1)
    $old = Join-Path $AppDir 'Stellar_Launcher.ps1.bak'
    $text = "Stellar Launcher non riesce ad aprirsi.`r`n`r`nDettaglio: $msg"
    if ($bk.Count -gt 0 -or (Test-Path $old)) {
        $text += "`r`n`r`nVuoi tornare alla versione precedente? I tuoi dati (giochi, ore, impostazioni) restano dove sono."
        $r = [Windows.MessageBox]::Show($text, 'Stellar Launcher', 'YesNo', 'Error')
        if ($r -eq 'Yes') {
            try {
                if ($bk.Count -gt 0) {
                    foreach ($f in (Get-ChildItem -LiteralPath $bk[0].FullName -File)) { if ($f.Name -ne 'versione.txt') { Copy-Item -LiteralPath $f.FullName (Join-Path $AppDir $f.Name) -Force } }
                } else { Copy-Item -LiteralPath $old (Join-Path $AppDir 'Stellar_Launcher.ps1') -Force }
                Start-Process wscript.exe ('"' + (Join-Path $AppDir 'Avvia_Stellar.vbs') + '"')
            } catch { [void][Windows.MessageBox]::Show("Ripristino non riuscito: $_", 'Stellar Launcher') }
        }
    } else {
        [void][Windows.MessageBox]::Show($text + "`r`n`r`nIl registro è in %APPDATA%\StellarLauncher\stellar.log", 'Stellar Launcher', 'OK', 'Error')
    }
}

try {
    foreach ($f in 'Stellar_Core.ps1', 'Stellar_UI.ps1') {
        if (-not (Test-Path -LiteralPath (Join-Path $AppDir $f))) { throw "manca il file $f nella cartella del programma ($AppDir). Reinstalla Stellar dallo ZIP." }
    }
    . (Join-Path $AppDir 'Stellar_Core.ps1')
    . (Join-Path $AppDir 'Stellar_UI.ps1')
    Import-Native
} catch { Show-Fatal $_; return }

# Gli eventi scritti dalla finestra fanno partire subito la "pompa" che li mostra
$script:UiThreadId = [Threading.Thread]::CurrentThread.ManagedThreadId
function Write-Event($msg, $level) {
    if (-not $level) { $level = 'info' }
    Write-Log $msg $level
    try { $script:EvQ.Enqueue(@{ Msg = [string]$msg; Level = $level; Time = (Get-Date) }) } catch {}
    if ($script:pump -and $script:UiThreadId -eq [Threading.Thread]::CurrentThread.ManagedThreadId) { $script:pump.Start() }
}

# ---------------------------------------------------------------- Una sola copia aperta
$script:mutex = New-Object Threading.Mutex($false, 'Local\StellarLauncher3')
$own = $false
try { $own = $script:mutex.WaitOne($(if ($Restart) { 10000 } else { 0 })) } catch [Threading.AbandonedMutexException] { $own = $true }
if (-not $own) {
    try { $h = [Stellar.Native]::FindWindow($null, 'Stellar Launcher'); if ($h -ne [IntPtr]::Zero) { [void][Stellar.Native]::ShowWindow($h, 9); [void][Stellar.Native]::SetForegroundWindow($h) } } catch {}
    return
}

# ---------------------------------------------------------------- Impostazioni, tema e finestra
# Da .NET 4.8.1 i suggerimenti restano aperti "per sempre" (2147483647 ms): quel numero manda in errore i timer di WPF e Stellar si ferma finche' il mouse non si muove
try { [Windows.Controls.ToolTipService]::ShowDurationProperty.OverrideMetadata([Windows.DependencyObject], (New-Object Windows.FrameworkPropertyMetadata ([object]30000))) } catch { Write-Log "Durata dei suggerimenti non cambiata: $_" 'warn' }
$script:cfg = Load-Config
# Senza accelerazione della scheda video le animazioni continue peserebbero sul processore: in quel caso restano ferme
$script:softRender = (([Windows.Media.RenderCapability]::Tier -shr 16) -eq 0)
$script:T = $Themes[[string]$script:cfg.theme]

function Get-ThemedXaml {
    $x = $StellarXaml
    if ($script:T.Map) { foreach ($k in $script:T.Map.Keys) { $x = $x.Replace($k, $script:T.Map[$k]) } }
    $x = $x.Replace('7A00FF', $script:T.Acc.Substring(1)).Replace('B66AFF', $script:T.Acl.Substring(1)).Replace('2A173F', $script:T.Acd.Substring(1))
    $g = switch ([string]$script:cfg.glow) { 'spenta' { @('0', '0') } 'bassa' { @('0.3', '12') } 'alta' { @('0.85', '30') } default { @('0.55', '22') } }
    $x = $x.Replace('@GLOWB@', $g[1]).Replace('@GLOW@', $g[0])
    if ($script:cfg.theme -ne 'viola') { $x = $x.Replace('FF8AC8', $script:T.Acl.Substring(1)) }
    $on = [bool]$script:cfg.anim
    foreach ($ms in 80, 150, 200, 300, 2400) { $x = $x.Replace("@D$ms@", $(if ($on) { [TimeSpan]::FromMilliseconds($ms).ToString('c') } else { '0:0:0' })) }
    $x = $x.Replace('@LOOP@', $(if ($on) { 'Forever' } else { '1x' })).Replace('@ONACC@', $script:T.On)
    return $x
}

try {
    $win = [Windows.Markup.XamlReader]::Parse((Get-ThemedXaml))
    foreach ($m in [regex]::Matches($StellarXaml, 'x:Name="(\w+)"')) {
        $n = $m.Groups[1].Value
        $el = $win.FindName($n)
        if ($null -ne $el) { Set-Variable -Name $n -Value $el -Scope Script }
    }
} catch { Show-Fatal $_; return }

# ---------------------------------------------------------------- Stato del programma
$script:state      = 'ready'      # ready | launch | wait | game
$script:page       = ''
$NoGame = [pscustomobject]@{ Id = 'none'; Name = 'Nessun gioco installato'; Source = ''; Launch = ''; Process = ''; Dir = '' }
$script:selected   = $NoGame
$script:libSel     = $null
$script:cur        = $null
$script:curPid     = 0
$script:curProfile = 'global'
$script:curOpts    = $null
$script:optimized  = $false
$script:restore    = $null
$script:sessionStart = $null
$script:t0         = Get-Date
$script:prioDone   = $false
$script:lastCheckpoint = Get-Date
$script:steamApps  = @{}
$script:Owned      = @()      # giochi Steam acquistati e non installati
$script:ownedLeft  = 0; $script:ownedTell = $false; $script:ownedWait = $false
$script:gone       = @{}          # giochi salvati ma non più sul disco (Id): non compaiono da nessuna parte
$script:twins      = @{}
$script:lastScan   = [datetime]::MinValue
$script:scanProg         = [hashtable]::Synchronized(@{ Store = ''; Done = 0; Total = 0 })   # avanzamento della ricerca
$script:optProg         = [hashtable]::Synchronized(@{ Text = ''; Done = 0; Total = 0 })    # avanzamento delle ottimizzazioni
$script:idle       = $false       # nessuno tocca il PC da qualche minuto
$script:libEnter   = $false
$script:launchSel  = $null
$script:dlgSeq     = 0; $script:popSeq = 0; $script:detSeq = 0; $script:launchSeq = 0
$script:dpi        = 1.0
$script:errToastAt = [datetime]::MinValue
$script:scanAgain  = $false; $script:libShown = 0
$script:artIndex   = @{}
$script:portTried  = @{}
$script:details    = @{}
$script:imgCache   = @{}
$script:favs       = New-Object 'System.Collections.Generic.HashSet[string]'
$script:notifs     = New-Object System.Collections.ArrayList
$script:unseen     = 0
$script:cpuHist    = New-Object System.Collections.Generic.List[double]
$script:ramHist    = New-Object System.Collections.Generic.List[double]
$script:gpuHist    = New-Object System.Collections.Generic.List[double]
$script:fpsHist    = New-Object System.Collections.Generic.List[double]
$script:heroList   = @()
$script:jobs       = New-Object System.Collections.ArrayList
$script:artQueue   = New-Object System.Collections.Queue
$script:libDirty   = $true
$script:scanning   = $false
$script:remote     = $null
$script:hwInfo     = $null
$script:pc         = @{ Cpu = $null; Perf = $null; Temp = @(); Ci = $null }
$script:fps        = $null
$script:fpsTarget  = $null
$script:fpsSummary = $null
$script:reallyClose = $false
$script:progEdit   = -1
$script:progCat    = 'Altro'
$script:progAct    = 'close'
$script:toolUi     = @{}
$script:dlgAction  = $null
$script:dlgArg     = $null
$script:ledOn      = $false
$script:saveDue    = $false
$script:sessCount  = @{}
$script:gpuChecks  = 0
$script:updChecked = $false
$script:lastRamPct = $null
$script:lastRam    = $null
$script:lastCpuTemp = $null
$script:svcState   = $null
$script:stats      = @{ total = 0.0; games = @{}; last = @{} }
$script:sessions   = New-Object System.Collections.ArrayList
$script:Library    = @()
$script:lib        = @{ scanned = @(); manual = @(); owned = @(); sigs = @{}; scannedAt = '' }
$script:opened     = $false
$script:skipCloseAsk = $false
$script:noSaveOnClose = $false
$script:searchDue  = Get-Date
$script:HW = [hashtable]::Synchronized(@{ Run = $true; Pause = $true; Interval = 3000; Gpu = $null })
foreach ($f in @($script:cfg.favs)) { if ($f) { [void]$script:favs.Add([string]$f) } }

# ---------------------------------------------------------------- Utilità grafiche
$script:brushCache = @{}
function Brush($hex) {
    $hex = Convert-SkinColor $hex $script:T
    if (-not $script:brushCache.ContainsKey($hex)) {
        $b = (New-Object Windows.Media.BrushConverter).ConvertFromString($hex); $b.Freeze(); $script:brushCache[$hex] = $b
    }
    return $script:brushCache[$hex]
}
function ColorOf($hex) { return [Windows.Media.ColorConverter]::ConvertFromString((Convert-SkinColor $hex $script:T)) }
function New-Grad($c1, $c2) { return (New-Object Windows.Media.LinearGradientBrush -ArgumentList (ColorOf $c1), (ColorOf $c2), 55.0) }
function Ico($code) { return [string][char]$code }
function New-Text($text, $size, $color, $weight) {
    $t = New-Object Windows.Controls.TextBlock
    $t.Text = [string]$text
    if ($size) { $t.FontSize = $size }
    if ($color) { $t.Foreground = Brush $color }
    if ($weight) { $t.FontWeight = $weight }
    return $t
}
function New-Icon($code, $size, $color) {
    $t = New-Text (Ico $code) $size $color
    $t.FontFamily = $win.Resources['Ico']; $t.VerticalAlignment = 'Center'
    return $t
}
function Add-Cols($grid, $widths) {
    foreach ($w in $widths) {
        $cd = New-Object Windows.Controls.ColumnDefinition
        $cd.Width = $(if ($w -eq '*') { New-Object Windows.GridLength 1, 'Star' } elseif ($w -match '^([\d\.]+)\*$') { New-Object Windows.GridLength ([double]$Matches[1]), 'Star' } elseif ($w -eq 'Auto') { [Windows.GridLength]::Auto } else { New-Object Windows.GridLength ([double]$w) })
        [void]$grid.ColumnDefinitions.Add($cd)
    }
}
function Set-Col($el, $c) { [Windows.Controls.Grid]::SetColumn($el, $c); return $el }
function Fmt-Hours($sec) { if ($sec -lt 60) { return "0 h" }; if ($sec -lt 3600) { return ("{0:N0} min" -f ($sec / 60)) }; return ("{0:N1} h" -f ($sec / 3600)) }
function Fmt-Dur($sec) {
    $s = [int]$sec
    if ($s -lt 60) { return "$s s" }
    $h = [int][math]::Floor($s / 3600); $m = [int][math]::Floor(($s % 3600) / 60)
    if ($h -gt 0) { return "$h h $m min" }
    return "$m min"
}
function Fmt-Ago($d) {
    if (-not $d) { return "mai" }
    $days = ((Get-Date).Date - $d.Date).Days
    if ($days -le 0) { return "oggi" }
    if ($days -eq 1) { return "ieri" }
    if ($days -lt 7) { return "$days giorni fa" }
    return $d.ToString('d MMM yyyy', [Globalization.CultureInfo]::GetCultureInfo('it-IT'))
}
function Fmt-GB($bytes) { return ("{0:N1} GB" -f ($bytes / 1GB)) }

# Animazione di un valore numerico (opacità, spostamento, scala). Con le animazioni spente il valore cambia subito.
function Anim($target, $dp, $to, $ms, $from, $delay, $fpsCap) {
    if (-not $script:cfg.anim -or -not $ms) {
        $target.BeginAnimation($dp, $null)
        $target.SetValue($dp, [double]$to)
        return
    }
    $a = New-Object Windows.Media.Animation.DoubleAnimation
    $a.To = [double]$to
    if ($null -ne $from) { $a.From = [double]$from }
    $a.Duration = New-Object Windows.Duration ([TimeSpan]::FromMilliseconds($ms))
    if ($delay) { $a.BeginTime = ([TimeSpan]::FromMilliseconds($delay)) }
    $ease = New-Object Windows.Media.Animation.CubicEase; $ease.EasingMode = 'EaseOut'
    $a.EasingFunction = $ease
    if ($fpsCap) { $a.SetValue([Windows.Media.Animation.Timeline]::DesiredFrameRateProperty, [object][int]$fpsCap) }
    $target.BeginAnimation($dp, $a)
}
# Animazione infinita leggera (pulsazioni, rotazioni) con pochi fotogrammi al secondo
function Loop-Anim($target, $dp, $from, $to, $ms, $reverse, $fpsCap) {
    if (-not $script:cfg.anim -or ($script:softRender -and $reverse)) { $target.BeginAnimation($dp, $null); return }
    $a = New-Object Windows.Media.Animation.DoubleAnimation
    $a.From = [double]$from; $a.To = [double]$to
    $a.Duration = New-Object Windows.Duration ([TimeSpan]::FromMilliseconds($ms))
    $a.AutoReverse = [bool]$reverse
    $a.RepeatBehavior = [Windows.Media.Animation.RepeatBehavior]::Forever
    if ($reverse) { $e = New-Object Windows.Media.Animation.SineEase; $e.EasingMode = 'EaseInOut'; $a.EasingFunction = $e }
    if ($fpsCap) { $a.SetValue([Windows.Media.Animation.Timeline]::DesiredFrameRateProperty, [object][int]$fpsCap) }
    $target.BeginAnimation($dp, $a)
}
function Anim-Color($brush, $hex, $ms) {
    if (-not $script:cfg.anim) { $brush.BeginAnimation([Windows.Media.SolidColorBrush]::ColorProperty, $null); $brush.Color = (ColorOf $hex); return }
    $a = New-Object Windows.Media.Animation.ColorAnimation
    $a.To = (ColorOf $hex)
    $a.Duration = New-Object Windows.Duration ([TimeSpan]::FromMilliseconds($ms))
    $brush.BeginAnimation([Windows.Media.SolidColorBrush]::ColorProperty, $a)
}
$OpacityDP = [Windows.UIElement]::OpacityProperty
$TxDP = [Windows.Media.TranslateTransform]::XProperty
$TyDP = [Windows.Media.TranslateTransform]::YProperty

# Entrata progressiva di schede e copertine: una dopo l'altra, solo le prime (le altre sono fuori dallo schermo)
function Enter-Stagger($el, $i) {
    if (-not $script:cfg.anim -or $i -gt 23) { return }
    $tt = New-Object Windows.Media.TranslateTransform
    $el.RenderTransform = $tt; $el.Opacity = 0
    Anim $el $OpacityDP 1 260 0 ($i * 30)
    Anim $tt $TyDP 0 340 18 ($i * 30)
}
# Icona che si ingrandisce e si illumina al passaggio del mouse. La luce esiste solo mentre serve.
function Hover-Icon($btn, $icon) {
    $icon.RenderTransformOrigin = New-Object Windows.Point 0.35, 0.5
    $icon.RenderTransform = New-Object Windows.Media.ScaleTransform 1, 1
    $btn.Add_MouseEnter({ param($s, $e)
        if (-not $script:cfg.anim) { return }
        $ic = $s.Content.Children[0]
        $fx = New-Object Windows.Media.Effects.DropShadowEffect
        $fx.Color = ColorOf $script:T.Acl; $fx.BlurRadius = 14; $fx.ShadowDepth = 0; $fx.Opacity = 0
        $ic.Effect = $fx
        Anim $fx ([Windows.Media.Effects.DropShadowEffect]::OpacityProperty) 1 180
        foreach ($p in @([Windows.Media.ScaleTransform]::ScaleXProperty, [Windows.Media.ScaleTransform]::ScaleYProperty)) { Anim $ic.RenderTransform $p 1.18 180 }
    })
    $btn.Add_MouseLeave({ param($s, $e)
        $ic = $s.Content.Children[0]; $ic.Effect = $null
        foreach ($p in @([Windows.Media.ScaleTransform]::ScaleXProperty, [Windows.Media.ScaleTransform]::ScaleYProperty)) { Anim $ic.RenderTransform $p 1 180 }
    })
}

# Esegue un blocco dopo qualche millisecondo, una volta sola
function After($ms, [scriptblock]$sb) {
    $tm = New-Object Windows.Threading.DispatcherTimer
    $tm.Interval = [TimeSpan]::FromMilliseconds($ms)
    $tm.Tag = $sb
    $tm.Add_Tick({ param($s, $e) $s.Stop(); try { & $s.Tag } catch { Write-Log "Errore in un'operazione ritardata: $_" 'err' } })
    $tm.Start()
}
function Save-Soon { $script:saveDue = $true; After 600 { if ($script:saveDue) { $script:saveDue = $false; Save-Config } } }

# Effetto onda circolare + lampo viola al clic (300 ms), per tutti i pulsanti con il modello "rip"
$rippleHandler = [Windows.Input.MouseButtonEventHandler]{
    param($s, $e)
    try {
        if (-not $script:cfg.anim -or -not $s.Template) { return }
        $cv = $s.Template.FindName('rip', $s)
        if (-not $cv) { return }
        $now = Get-Date
        foreach ($old in @($cv.Children)) { if ($old.Tag -is [datetime] -and ($now - $old.Tag).TotalMilliseconds -gt 400) { $cv.Children.Remove($old) } }
        $pt = $e.GetPosition($cv)
        $d = [math]::Max($cv.ActualWidth, $cv.ActualHeight) * 2.2
        $el = New-Object Windows.Shapes.Ellipse
        $el.Width = $d; $el.Height = $d; $el.Fill = Brush '#FFFFFF'; $el.Opacity = 0.35; $el.Tag = $now; $el.IsHitTestVisible = $false
        $sc = New-Object Windows.Media.ScaleTransform 0, 0, ($d / 2), ($d / 2)
        $el.RenderTransform = $sc
        [Windows.Controls.Canvas]::SetLeft($el, $pt.X - $d / 2); [Windows.Controls.Canvas]::SetTop($el, $pt.Y - $d / 2)
        [void]$cv.Children.Add($el)
        Anim $sc ([Windows.Media.ScaleTransform]::ScaleXProperty) 1 300 0
        Anim $sc ([Windows.Media.ScaleTransform]::ScaleYProperty) 1 300 0
        Anim $el $OpacityDP 0 300 0.35
        $hl = $s.Template.FindName('hl', $s)
        if ($hl) { Anim $hl $OpacityDP 0 300 0.3 }
    } catch {}
}
[Windows.EventManager]::RegisterClassHandler([Windows.Controls.Button], [Windows.UIElement]::PreviewMouseLeftButtonDownEvent, $rippleHandler)

# ---------------------------------------------------------------- Registro attività, notifiche e avvisi a comparsa
function Level-Color($l) {
    switch ($l) { 'ok' { '#00D26A' } 'err' { '#FF4D4D' } 'warn' { '#FFB547' } 'act' { $script:T.Acl } default { '#4D9FFF' } }
}
function New-LogRow($ev, $small) {
    $g = New-Object Windows.Controls.Grid
    $g.Margin = $(if ($small) { '0,0,0,6' } else { '0,0,0,9' })
    Add-Cols $g @('18', '*', 'Auto')
    $dot = New-Object Windows.Shapes.Ellipse
    $dot.Width = 7; $dot.Height = 7; $dot.Fill = Brush (Level-Color $ev.Level); $dot.VerticalAlignment = 'Center'; $dot.HorizontalAlignment = 'Left'
    [void]$g.Children.Add($dot)
    $t = New-Text $ev.Msg 12 '#E6DEF7'
    $t.TextTrimming = 'CharacterEllipsis'; $t.VerticalAlignment = 'Center'; $t.ToolTip = $ev.Msg
    [void]$g.Children.Add((Set-Col $t 1))
    $tm = New-Text ($ev.Time.ToString('HH:mm')) 11 '#7F739A'
    $tm.Margin = '10,0,0,0'; $tm.VerticalAlignment = 'Center'
    [void]$g.Children.Add((Set-Col $tm 2))
    return $g
}
function Add-LogEntry($ev) {
    [void]$script:notifs.Insert(0, $ev)
    while ($script:notifs.Count -gt 200) { $script:notifs.RemoveAt($script:notifs.Count - 1) }
    # Home: ultime operazioni
    [void]$spLog.Children.Insert(0, (New-LogRow $ev $false))
    while ($spLog.Children.Count -gt 7) { $spLog.Children.RemoveAt($spLog.Children.Count - 1) }
    $lblNoLog.Visibility = 'Collapsed'
    # caricamento del gioco: registro delle operazioni
    if ($launchOv.Visibility -eq 'Visible') {
        [void]$spLaunchLog.Children.Add((New-LogRow $ev $true))
        while ($spLaunchLog.Children.Count -gt 5) { $spLaunchLog.Children.RemoveAt(0) }
    }
    if ($pnlNotif.Visibility -ne 'Visible') {
        $script:unseen++
        $lblBellCount.Text = $(if ($script:unseen -gt 9) { '9+' } else { [string]$script:unseen })
        $bellBadge.Visibility = 'Visible'
    }
    # se la stessa operazione ha già mostrato il suo avviso non ne aggiungo un secondo
    if ($ev.Level -eq 'err' -and $script:cfg.notify.err -and ((Get-Date) - $script:errToastAt).TotalSeconds -gt 2) { Toast 'Operazione non riuscita' $ev.Msg 'err' }
}
# Avviso a comparsa: entra da destra (300 ms), resta circa 4 secondi, poi sfuma
function Toast($title, $msg, $level, $kind) {
    if ($kind -and $script:cfg.notify.ContainsKey($kind) -and -not $script:cfg.notify[$kind]) { return }
    if (-not $level) { $level = 'info' }
    if ($level -eq 'err') { $script:errToastAt = Get-Date }
    $bd = New-Object Windows.Controls.Border
    $bd.CornerRadius = 14; $bd.Background = Brush '#F2120F1D'; $bd.BorderBrush = Brush (Level-Color $level); $bd.BorderThickness = '1'
    $bd.Padding = '14,12'; $bd.Margin = '0,0,0,10'
    $fx = New-Object Windows.Media.Effects.DropShadowEffect
    $fx.Color = ColorOf (Level-Color $level); $fx.BlurRadius = 18; $fx.ShadowDepth = 0; $fx.Opacity = 0.35
    $bd.Effect = $fx
    $g = New-Object Windows.Controls.Grid
    Add-Cols $g @('Auto', '*')
    $icCode = switch ($level) { 'ok' { 0xE73E } 'err' { 0xE783 } 'warn' { 0xE7BA } default { 0xE946 } }
    $ic = New-Icon $icCode 16 (Level-Color $level)
    $ic.Margin = '0,1,12,0'; $ic.VerticalAlignment = 'Top'
    [void]$g.Children.Add($ic)
    $sp = New-Object Windows.Controls.StackPanel
    $t1 = New-Text $title 13 '#FFFFFF' 'SemiBold'; $t1.TextWrapping = 'Wrap'
    [void]$sp.Children.Add($t1)
    if ($msg) { $t2 = New-Text $msg 12 '#C9BEDF'; $t2.TextWrapping = 'Wrap'; $t2.Margin = '0,2,0,0'; [void]$sp.Children.Add($t2) }
    [void]$g.Children.Add((Set-Col $sp 1))
    $bd.Child = $g
    $tt = New-Object Windows.Media.TranslateTransform 40, 0
    $bd.RenderTransform = $tt
    $bd.Tag = (Get-Date).AddSeconds(4.3)
    $bd.Add_MouseLeftButtonDown({ param($s, $e) $s.Tag = (Get-Date) })
    [void]$spToasts.Children.Insert(0, $bd)
    while ($spToasts.Children.Count -gt 4) { $spToasts.Children.RemoveAt($spToasts.Children.Count - 1) }
    Anim $tt $TxDP 0 300 40
    Anim $bd $OpacityDP 1 300 0
    $toastTimer.Start()
}
$toastTimer = New-Object Windows.Threading.DispatcherTimer
$toastTimer.Interval = [TimeSpan]::FromMilliseconds(400)
$toastTimer.Add_Tick({
    $now = Get-Date
    foreach ($c in @($spToasts.Children)) {
        if ($c.Tag -is [datetime] -and $now -gt $c.Tag) {
            if ($c.Opacity -le 0.02 -or -not $script:cfg.anim) { $spToasts.Children.Remove($c) }
            elseif (-not $c.Uid) { $c.Uid = 'out'; Anim $c $OpacityDP 0 300 }
            elseif (($now - $c.Tag).TotalMilliseconds -gt 450) { $spToasts.Children.Remove($c) }
        }
    }
    if ($spToasts.Children.Count -eq 0) { $toastTimer.Stop() }
})
function Render-NotifPanel {
    $spNotif.Children.Clear()
    $n = 0
    foreach ($ev in $script:notifs) { if ($n -ge 80) { break }; [void]$spNotif.Children.Add((New-LogRow $ev $false)); $n++ }
    if ($n -eq 0) { [void]$spNotif.Children.Add((New-Text 'Nessuna notifica.' 12 '#7F739A')) }
}

# ---------------------------------------------------------------- Lavori in background (la finestra non si blocca mai)
$CoreFunctions = @('Write-Log', 'Write-Event', 'ConvertTo-Hash', 'Read-Json', 'Write-Json', 'Get-RegValue', 'Set-RegDword',
    'Get-SteamRoot', 'Get-SteamUser', 'Get-SteamLibDirs', 'Get-SteamGames', 'Get-EpicGames', 'Get-GogGames', 'Get-XboxGames', 'Get-EaGames', 'Get-UbisoftGames', 'Get-ExtraDirGames',
    'Find-GameExe', 'Test-NetPath', 'Test-GameInstalled', 'Get-StoreSignature', 'Invoke-LibraryScan', 'Read-SteamLocal', 'Get-SteamKnownIds', 'Get-SteamArtIndex', 'Get-SteamStoreDetails', 'Get-SteamDetailsBatch', 'Get-SteamPortraits',
    'Get-ActivePlan', 'Get-PlanList', 'Find-PerfPlan', 'Invoke-Optimize', 'Invoke-TrimRam', 'Get-NvidiaSmi', 'Read-NvidiaGpu', 'Read-WindowsGpu',
    'Get-StaticHwInfo', 'Get-GameServicesState', 'Get-TopProcesses', 'Invoke-CleanFolder', 'Test-PingHost', 'Get-Gateway',
    'Get-RemoteManifest', 'Get-FileSha256', 'Test-UpdateFile', 'Invoke-DownloadUpdate', 'Expand-DownloadUpdate',
    'Install-UpdateFiles', 'Find-DownloadUpdate', 'Invoke-Restore', 'Clear-RestoreState', 'Restore-Priorities',
    'New-LoadState', 'Measure-ProcessLoad', 'Group-ProcessLoad', 'Select-NoisyProcess', 'Set-LowPriority', 'Invoke-EngineLoop',
    'New-DataSnapshot', 'Test-PathHost', 'Get-PcFolder', 'Invoke-AutoBackup', 'Test-Installation', 'Invoke-IntegrityCheck',
    'Get-WebJson', 'Convert-OnlineConfig', 'Get-OnlineConfig', 'ConvertTo-Base64Url', 'New-RandomText', 'Get-PkceChallenge',
    'Read-CallbackQuery', 'Wait-DiscordCallback', 'Invoke-DiscordLogin', 'Get-DiscordWidget', 'ConvertTo-DiscordFrame', 'Send-DiscordFrame',
    'New-DiscordReader', 'Read-DiscordFrame', 'Invoke-DiscordLoop')
$iss = [Management.Automation.Runspaces.InitialSessionState]::CreateDefault()
# le funzioni entrano una volta sola in ogni spazio di lavoro (prima il motore veniva riletto da capo a ogni operazione)
foreach ($fn in $CoreFunctions) { $iss.Commands.Add((New-Object Management.Automation.Runspaces.SessionStateFunctionEntry($fn, (Get-Item "function:$fn").Definition))) }
try { $iss.ExecutionPolicy = [Microsoft.PowerShell.ExecutionPolicy]::Bypass } catch {}
foreach ($vn in @('EvQ', 'LogFile', 'DataDir', 'CacheDir', 'ImgCacheDir', 'AppDir', 'Protected', 'AntiCheat', 'BuiltIn', 'PlanHigh', 'PlanUltimate', 'GameServices', 'StateFile', 'UpdBackupRoot', 'SnapDir', 'OnlineFile', 'JunkExe', 'Stores')) {
    $val = $(if ($vn -eq 'EvQ') { $script:EvQ } else { Get-Variable -Name $vn -ValueOnly })
    $iss.Variables.Add((New-Object Management.Automation.Runspaces.SessionStateVariableEntry($vn, $val, '')))
}
# i lavori in background non stampano niente a schermo: senza le tabelle di formattazione ogni spazio di lavoro pesa molto meno
$iss.Formats.Clear()
$script:pool = [RunspaceFactory]::CreateRunspacePool(1, 6, $iss, $Host)
$script:pool.CleanupInterval = [Threading.Timeout]::InfiniteTimeSpan   # chiuderli mentre la finestra lavora poteva bloccarla
$script:pool.Open()

# Ogni lavoro contemporaneo vuole il suo spazio di memoria: quelli senza fretta vanno al massimo due alla volta, gli altri aspettano il turno
$LazyJobs = @('steamlocal', 'scan', 'hw', 'counters', 'snapshot', 'integrity', 'autobackup', 'upd', 'upd-man', 'online', 'widget')
function Test-LazyFull { return (@($script:jobs | Where-Object { $_.H -and $LazyJobs -contains $_.Name }).Count -ge 2) }
function Start-Bg($name, [scriptblock]$work, $argList, [scriptblock]$done) {
    try {
        $ps = [PowerShell]::Create()
        $ps.RunspacePool = $script:pool
        [void]$ps.AddScript("& {`n" + $work.ToString() + "`n} @args")
        foreach ($a in @($argList)) { [void]$ps.AddArgument($a) }
        $h = $(if ($LazyJobs -contains $name -and (Test-LazyFull)) { $null } else { $ps.BeginInvoke() })
        [void]$script:jobs.Add(@{ Name = $name; PS = $ps; H = $h; Done = $done; Start = (Get-Date) })
        $script:pump.Start()
    } catch { Write-Log "Lavoro $name non avviato: $_" 'err' }
}
function Test-Job($name) { foreach ($j in $script:jobs) { if ($j.Name -eq $name) { return $true } }; return $false }

# La "pompa": legge gli eventi in coda e i lavori finiti. Gira solo quando serve.
$script:pump = New-Object Windows.Threading.DispatcherTimer
$script:pump.Interval = [TimeSpan]::FromMilliseconds(120)
$script:pump.Add_Tick({
    $ev = $null
    $n = 0
    while ($n -lt 40 -and $script:EvQ.TryDequeue([ref]$ev)) { $n++; try { Add-LogEntry $ev } catch {} }
    foreach ($j in @($script:jobs)) {
        if (-not $j.H) { if (-not (Test-LazyFull)) { $j.H = $j.PS.BeginInvoke() }; continue }
        if ($j.H.IsCompleted) {
            [void]$script:jobs.Remove($j)
            $res = $null
            try {
                $out = @($j.PS.EndInvoke($j.H))
                if ($out.Count -gt 0) { $res = $out[$out.Count - 1] }
                foreach ($er in $j.PS.Streams.Error) { Write-Log ("[{0}] {1}" -f $j.Name, $er) 'warn' }
            } catch { Write-Log ("Lavoro {0} fallito: {1}" -f $j.Name, $_) 'err' }
            try { $j.PS.Dispose() } catch {}
            if ($j.Done) { try { & $j.Done $res } catch { Write-Log ("Completamento di {0} fallito: {1}" -f $j.Name, $_) 'err' } }
        }
    }
    if ($script:scanning -and $script:page -eq 'Lib') { Update-ScanLine }
    if ($script:state -eq 'launch') { Update-LaunchBar }
    if ($script:jobs.Count -eq 0 -and $script:EvQ.IsEmpty) { $script:pump.Stop() }
})

# ---------------------------------------------------------------- Dialoghi
function Show-Dialog($title, $text, $okText, [scriptblock]$onOk, $okArg, $cancelText, $wide) {
    $dlgTitle.Text = $title
    $dlgText.Text = [string]$text
    $dlgText.Visibility = $(if ($text) { 'Visible' } else { 'Collapsed' })
    $dlgBody.Children.Clear()
    $script:dlgAction = $onOk; $script:dlgArg = $okArg
    $dlgOk.Content = $(if ($okText) { $okText } else { 'Conferma' })
    $dlgOk.Visibility = $(if ($okText -eq '-') { 'Collapsed' } else { 'Visible' })
    $dlgCancel.Content = $(if ($cancelText) { $cancelText } else { 'Annulla' })
    $dlgCard.Width = $(if ($wide) { 720 } else { 460 })
    $script:dlgSeq++
    $dlgLayer.Visibility = 'Visible'; $dlgLayer.IsHitTestVisible = $true
    Anim $dlgScrim $OpacityDP 1 200 0
    Anim $dlgCard $OpacityDP 1 200 0
    Anim $dlgScale ([Windows.Media.ScaleTransform]::ScaleXProperty) 1 200 0.96
    Anim $dlgScale ([Windows.Media.ScaleTransform]::ScaleYProperty) 1 200 0.96
    Anim $dlgShift $TyDP 0 260 16
}
function Close-Dialog {
    if ($dlgLayer.Visibility -ne 'Visible') { return }
    $script:dlgSeq++; $script:dlgWait = $script:dlgSeq
    $dlgLayer.IsHitTestVisible = $false
    Anim $dlgScrim $OpacityDP 0 160; Anim $dlgCard $OpacityDP 0 160; Anim $dlgShift $TyDP 10 160
    # se nel frattempo si apre un'altra finestra non la chiudo
    After $(if ($script:cfg.anim) { 170 } else { 1 }) { if ($script:dlgWait -eq $script:dlgSeq) { $dlgLayer.Visibility = 'Collapsed'; $dlgBody.Children.Clear() } }
}
$dlgOk.Add_Click({ $a = $script:dlgAction; $arg = $script:dlgArg; Close-Dialog; if ($a) { & $a $arg } })
$dlgCancel.Add_Click({ Close-Dialog })
$dlgScrim.Add_MouseLeftButtonDown({ Close-Dialog })

# ---------------------------------------------------------------- Barra laterale e cambio pagina
$PageKeys = @('Home', 'Lib', 'Opt', 'Perf', 'Tools', 'Pc', 'Fps', 'Disc', 'Cloud', 'Set')
$Pages  = @{ Home = $pgHome; Lib = $pgLib; Opt = $pgOpt; Perf = $pgPerf; Tools = $pgTools; Pc = $pgPc; Fps = $pgFps; Disc = $pgDisc; Cloud = $pgCloud; Set = $pgSet }
$Navs   = @{ Home = $navHome; Lib = $navLib; Opt = $navOpt; Perf = $navPerf; Tools = $navTools; Pc = $navPc; Fps = $navFps; Disc = $navDisc; Cloud = $navCloud; Set = $navSet }
$Titles = @{ Home = 'Home'; Lib = 'Libreria'; Opt = 'Ottimizzazioni'; Perf = 'Prestazioni'; Tools = 'Strumenti'; Pc = 'Il tuo PC'; Fps = 'FPS'; Disc = 'Discord'; Cloud = 'Cloud e collegamenti'; Set = 'Impostazioni' }
foreach ($k in $PageKeys) {
    $Pages[$k].RenderTransform = New-Object Windows.Media.TranslateTransform
    $nv = $Navs[$k]; $nv.Tag = $k
    $sp = $nv.Content
    $sp.Children[0].Foreground = New-Object Windows.Media.SolidColorBrush (ColorOf '#AFA3C7')
    $sp.Children[1].Foreground = New-Object Windows.Media.SolidColorBrush (ColorOf '#AFA3C7')
    Hover-Icon $nv $sp.Children[0]
    $nv.Add_Click({ param($s, $e) Show-Page $s.Tag })
}
function Show-Page($k) {
    if ($script:page -eq $k) { return }
    if ($script:page -and $Pages.ContainsKey($script:page)) { $Pages[$script:page].Visibility = 'Collapsed' }
    $script:page = $k
    $pg = $Pages[$k]
    $pg.Visibility = 'Visible'
    Anim $pg $OpacityDP 1 250 0
    Anim $pg.RenderTransform $TxDP 0 250 15
    $idx = [array]::IndexOf($PageKeys, $k)
    Anim $navIndY $TyDP ($idx * 48) 260
    Anim $navSweepX $TxDP 240 650 -100
    Anim $navLineS ([Windows.Media.ScaleTransform]::ScaleYProperty) 1 320 0.2
    foreach ($key in $PageKeys) {
        $sp = $Navs[$key].Content
        $on = ($key -eq $k)
        foreach ($c in @($sp.Children[0], $sp.Children[1])) { if (-not ($c.Foreground -is [Windows.Media.SolidColorBrush]) -or $c.Foreground.IsFrozen) { $c.Foreground = New-Object Windows.Media.SolidColorBrush ($c.Foreground.Color) } }
        Anim-Color $sp.Children[0].Foreground $(if ($on) { $script:T.Acl } else { '#AFA3C7' }) 200
        Anim-Color $sp.Children[1].Foreground $(if ($on) { '#FFFFFF' } else { '#AFA3C7' }) 200
    }
    $lblTitle.Text = $Titles[$k]
    $lblSubTitle.Text = ''
    try {
        switch ($k) {
            'Home'  { Update-HomeStats }
            'Lib'   { if ($script:libDirty -or $wpGames.Children.Count -eq 0) { $script:libEnter = $true; Render-Library } }
            'Opt'   { Render-Programs; Update-ProfileCards }
            'Perf'  { if ($spPerfRows.Children.Count -eq 0) { Build-Perf }; $script:smartSwitch.IsChecked = [bool]$script:cfg.opt.smart; $script:perfStamp = -1; Update-PerfPage }
            'Disc'  { Render-Discord; Load-Widget; if (-not $script:onlineAsked) { $script:onlineAsked = $true; Refresh-Online } }
            'Tools' { if ($wpTools.Children.Count -eq 0) { Build-Tools }; Refresh-Top }
            'Pc'    { Load-PcInfo $false }
            'Fps'   { Update-FpsPage }
            'Cloud' { if ($wpCloud.Children.Count -eq 0) { Build-Cloud } }
            'Set'   { Refresh-SettingsPage }
        }
    } catch { Write-Log "Apertura pagina $k : $_" 'err' }
    Update-Timers
}

# ---------------------------------------------------------------- Bordo LED e indicatore di stato
function Init-Led {
    $br = New-Object Windows.Media.LinearGradientBrush
    $br.StartPoint = New-Object Windows.Point 0, 0
    $br.EndPoint = New-Object Windows.Point 1, 1
    foreach ($s in @(@($script:T.Acd, 0.0), @($script:T.Acd, 0.36), @($script:T.Acc, 0.45), @($script:T.Acl, 0.5), @($script:T.Acc, 0.55), @($script:T.Acd, 0.64), @($script:T.Acd, 1.0))) {
        [void]$br.GradientStops.Add((New-Object Windows.Media.GradientStop -ArgumentList (ColorOf $s[0]), ([double]$s[1])))
    }
    $br.Freeze()
    $script:ledBrush = $br
    # Il bordo resta fermo: si muove solo una piccola luce, un lato alla volta. Far girare tutto il bordo
    # obbligava Windows a ridisegnare l'intera finestra 30 volte al secondo.
    $clear = '#00' + $script:T.Acl.Substring(1)
    $script:ledMoves = @()
    foreach ($e in @(@($ledTop, $false, $false), @($ledRight, $true, $false), @($ledBottom, $false, $true), @($ledLeft, $true, $true))) {
        $lb = New-Object Windows.Media.LinearGradientBrush
        $lb.StartPoint = New-Object Windows.Point 0, 0
        $lb.EndPoint = $(if ($e[1]) { New-Object Windows.Point 0, 1 } else { New-Object Windows.Point 1, 0 })
        foreach ($s in @(@($clear, 0.0), @($script:T.Acl, 0.5), @($clear, 1.0))) { [void]$lb.GradientStops.Add((New-Object Windows.Media.GradientStop -ArgumentList (ColorOf $s[0]), ([double]$s[1]))) }
        $lb.Freeze()
        $r = New-Object Windows.Shapes.Rectangle
        $r.Fill = $lb; $r.HorizontalAlignment = 'Left'; $r.VerticalAlignment = 'Top'
        if ($e[1]) { $r.Width = 2; $r.Height = $LedLen } else { $r.Width = $LedLen; $r.Height = 2 }
        $tt = New-Object Windows.Media.TranslateTransform
        $r.RenderTransform = $tt
        [void]$e[0].Children.Add($r)
        $script:ledMoves += @{ Host = $e[0]; Move = $tt; Vert = $e[1]; Back = $e[2] }
    }
}
$LedLen = 180
# Calcola il percorso della luce sulla misura attuale della finestra (7 secondi per un giro completo)
function Start-LedMoves {
    $r = [double]$ledBorder.CornerRadius.TopLeft
    $w = [math]::Max(1.0, $ledBorder.ActualWidth - 2 * $r); $h = [math]::Max(1.0, $ledBorder.ActualHeight - 2 * $r)
    $ledTop.Margin = New-Object Windows.Thickness $r, 0, $r, 0; $ledBottom.Margin = $ledTop.Margin
    $ledLeft.Margin = New-Object Windows.Thickness 0, $r, 0, $r; $ledRight.Margin = $ledLeft.Margin
    $t = 0.0; $total = 2 * ($w + $h + 2 * $LedLen)
    foreach ($m in $script:ledMoves) {
        $len = $(if ($m.Vert) { $h } else { $w })
        $from = [double](-$LedLen); $to = [double]$len
        if ($m.Back) { $from, $to = $to, $from }
        $t2 = $t + 7.0 * ($len + $LedLen) / $total
        $a = New-Object Windows.Media.Animation.DoubleAnimationUsingKeyFrames
        $a.Duration = New-Object Windows.Duration ([TimeSpan]::FromSeconds(7))
        foreach ($k in @(@($from, 0.0), @($from, $t), @($to, $t2), @($to, 7.0))) {
            [void]$a.KeyFrames.Add((New-Object Windows.Media.Animation.LinearDoubleKeyFrame -ArgumentList ([double]$k[0]), ([Windows.Media.Animation.KeyTime]::FromTimeSpan([TimeSpan]::FromSeconds([double]$k[1])))))
        }
        $a.RepeatBehavior = [Windows.Media.Animation.RepeatBehavior]::Forever
        $a.SetValue([Windows.Media.Animation.Timeline]::DesiredFrameRateProperty, [object][int]20)
        $m.Move.BeginAnimation($(if ($m.Vert) { $TyDP } else { $TxDP }), $a)
        $t = $t2
    }
}
# La luce si muove solo se accesa, con le animazioni attive, finestra visibile e in primo piano, e mai durante il gioco
function Update-Led {
    if (-not $script:ledBrush) { return }
    $run = ($script:cfg.led -and $script:cfg.anim -and -not $script:softRender -and $script:state -ne 'game' -and $win.WindowState -ne 'Minimized' -and $win.IsActive -and -not $script:idle)
    if ($script:cfg.led) { $ledBorder.BorderBrush = $script:ledBrush } else { $ledBorder.BorderBrush = Brush $script:T.Acd }
    if ($run -and -not $script:ledOn) { $script:ledOn = $true; $ledLayer.Visibility = 'Visible'; Start-LedMoves }
    elseif (-not $run -and $script:ledOn) {
        $script:ledOn = $false; $ledLayer.Visibility = 'Collapsed'
        foreach ($m in $script:ledMoves) { $m.Move.BeginAnimation($TxDP, $null); $m.Move.BeginAnimation($TyDP, $null) }
    }
}
# Cambiando misura il percorso si ricalcola, una volta sola a fine trascinamento
$ledBorder.Add_SizeChanged({
    if (-not $script:ledOn) { return }
    $script:ledSize = Get-Date
    After 300 { if ($script:ledOn -and ((Get-Date) - $script:ledSize).TotalMilliseconds -ge 280) { Start-LedMoves } }
})
function Set-State($s) {
    $script:state = $s
    $statusDot.BeginAnimation($OpacityDP, $null); $statusDot.Opacity = 1; $script:pulse = $false
    $statusSpinRot.BeginAnimation([Windows.Media.RotateTransform]::AngleProperty, $null)
    switch ($s) {
        'ready' {
            $lblStatus.Text = 'PRONTO'; $lblStatus.Foreground = Brush '#00D26A'
            $statusPill.Background = Brush '#0D1F16'; $statusPill.BorderBrush = Brush '#3300D26A'
            $statusDot.Fill = Brush '#00D26A'; $statusDotGlow.Color = ColorOf '#00D26A'
            $statusDot.Visibility = 'Visible'; $statusSpin.Visibility = 'Collapsed'
        }
        'game' {
            $lblStatus.Text = 'IN GIOCO'; $lblStatus.Foreground = Brush '#FFFFFF'
            $statusPill.Background = Brush ('#33' + $script:T.Acc.Substring(1)); $statusPill.BorderBrush = Brush $script:T.Acl
            $statusDot.Fill = Brush $script:T.Acl; $statusDotGlow.Color = ColorOf $script:T.Acl
            $statusDot.Visibility = 'Visible'; $statusSpin.Visibility = 'Collapsed'
        }
        default {
            $lblStatus.Text = 'AVVIO'; $lblStatus.Foreground = Brush $script:T.Acl
            $statusPill.Background = Brush ('#22' + $script:T.Acc.Substring(1)); $statusPill.BorderBrush = Brush ('#66' + $script:T.Acc.Substring(1))
            $statusDot.Visibility = 'Collapsed'; $statusSpin.Visibility = 'Visible'
            Loop-Anim $statusSpinRot ([Windows.Media.RotateTransform]::AngleProperty) 0 360 900 $false 30
        }
    }
    # durante il gioco la finestra controlla i lavori in background una volta al secondo invece di otto
    $script:pump.Interval = [TimeSpan]::FromMilliseconds($(if ($s -eq 'game') { 1000 } else { 120 }))
    Update-StartButtons
    Update-Led
    Update-Timers
    Update-Presence
}

# ---------------------------------------------------------------- Giochi: informazioni, copertine
# $Library contiene solo giochi installati; quelli acquistati e non installati stanno in $Owned e si vedono solo con il filtro "Da installare"
function Is-Installed($g) { return ($g -and $g.Id -ne $NoGame.Id -and -not ($g.PSObject.Properties['Installed'] -and $g.Installed -eq $false)) }
function Get-SteamAppId($g) { if ($g -and ([string]$g.Id) -like 'steam:*') { return ([string]$g.Id).Substring(6) }; return $null }
function Find-Game($id) { foreach ($g in $script:Library) { if ($g.Id -eq $id) { return $g } }; return $null }
function Get-GameInfo($g) {
    $sec = 0.0; $last = $null
    if ($script:stats.games.ContainsKey($g.Id)) { $sec = [double]$script:stats.games[$g.Id] }
    if ($script:stats.last.ContainsKey($g.Id)) { $last = Parse-Date $script:stats.last[$g.Id] }
    $id = Get-SteamAppId $g
    if ($id -and $script:steamApps.ContainsKey($id)) {
        $a = $script:steamApps[$id]
        if (($a.Playtime * 60.0) -gt $sec) { $sec = $a.Playtime * 60.0 }
        if ($a.LastPlayed -gt 0) {
            $d = [DateTimeOffset]::FromUnixTimeSeconds($a.LastPlayed).LocalDateTime
            if (-not $last -or $d -gt $last) { $last = $d }
        }
    }
    $n = 0; if ($script:sessCount.ContainsKey($g.Id)) { $n = $script:sessCount[$g.Id] }
    return @{ Sec = $sec; Last = $last; Sessions = $n }
}
function Update-SessionIndex {
    $script:sessCount = @{}
    foreach ($s in $script:sessions) { if ($s.id) { if ($script:sessCount.ContainsKey($s.id)) { $script:sessCount[$s.id]++ } else { $script:sessCount[$s.id] = 1 } } }
}
function Get-GameDesc($g) {
    if (-not $g -or $g.Id -eq $NoGame.Id) { return 'Installa un gioco oppure aggiungi un file .exe dalla Libreria: comparirà qui.' }
    if ($g.Id -eq $BuiltIn.Id) { return $BuiltInDesc }
    $id = Get-SteamAppId $g
    if ($id -and $script:details.ContainsKey($id) -and $script:details[$id].desc) { return $script:details[$id].desc }
    $what = switch ($g.Source) { 'Manuale' { 'Gioco aggiunto a mano' } default { "Gioco $($g.Source)" } }
    return $what + $(if (Is-Installed $g) { ' installato su questo PC.' } else { ' del tuo account, non installato su questo PC.' })
}
# Copertina scelta a mano (vale per qualsiasi negozio)
function Get-CustomCover($g) {
    if (-not $g -or -not $g.Id -or -not $script:cfg.covers.ContainsKey([string]$g.Id)) { return $null }
    $p = Join-Path $CoversDir ([string]$script:cfg.covers[[string]$g.Id])
    if (Test-Path -LiteralPath $p) { return $p }
    return $null
}
# Solo immagini già sul PC: niente scaricamenti mentre si disegna la finestra
function Get-CoverArt($g) {
    $c = Get-CustomCover $g
    if ($c) { return @{ Kind = $(if ($c -like '*_v.jpg') { 'portrait' } else { 'header' }); Src = $c } }
    $id = Get-SteamAppId $g
    if (-not $id) { return $null }
    # library_capsule è il nome che Steam usa per i giochi più recenti
    foreach ($f in 'library_600x900.jpg', 'library_600x900_2x.jpg', 'library_capsule.jpg', 'library_capsule_2x.jpg') { $k = "$id|$f"; if ($script:artIndex.ContainsKey($k)) { return @{ Kind = 'portrait'; Src = $script:artIndex[$k] } } }
    $c = Join-Path $ImgCacheDir "${id}_portrait.jpg"
    if (Test-Path -LiteralPath $c) { return @{ Kind = 'portrait'; Src = $c } }
    $c = Join-Path $ImgCacheDir "${id}_header.jpg"
    if (Test-Path -LiteralPath $c) { return @{ Kind = 'header'; Src = $c } }
    $k = "$id|header.jpg"; if ($script:artIndex.ContainsKey($k)) { return @{ Kind = 'header'; Src = $script:artIndex[$k] } }
    return $null
}
function Get-HeroArt($g) {
    $c = Get-CustomCover $g; if ($c) { return $c }
    $id = Get-SteamAppId $g
    if (-not $id) { return $null }
    $k = "$id|library_hero.jpg"; if ($script:artIndex.ContainsKey($k)) { return $script:artIndex[$k] }
    $c = Join-Path $ImgCacheDir "${id}_bg.jpg"; if (Test-Path -LiteralPath $c) { return $c }
    $c = Join-Path $ImgCacheDir "${id}_header.jpg"; if (Test-Path -LiteralPath $c) { return $c }
    $k = "$id|header.jpg"; if ($script:artIndex.ContainsKey($k)) { return $script:artIndex[$k] }
    return $null
}
function Get-Bitmap($src, $w) {
    if (-not $src) { return $null }
    if ($w) { $w = [int]($w * $script:dpi) }   # grandezza dello schermo, non dell'immagine: meno RAM
    $key = "$src|$w"
    if ($script:imgCache.ContainsKey($key)) { return $script:imgCache[$key] }
    if ($script:imgCache.Count -gt 160) { $script:imgCache = @{} }
    try {
        $bi = New-Object Windows.Media.Imaging.BitmapImage
        $bi.BeginInit()
        $bi.UriSource = New-Object Uri $src
        if ($w) { $bi.DecodePixelWidth = $w }
        if ($src -notlike 'http*') { $bi.CacheOption = 'OnLoad'; $bi.CreateOptions = 'IgnoreColorProfile' }
        $bi.EndInit()
        if ($src -notlike 'http*') { $bi.Freeze() }
        $script:imgCache[$key] = $bi
        return $bi
    } catch { return $null }
}
function Get-ExeIcon($path) {
    $key = "ico|$path"
    if ($script:imgCache.ContainsKey($key)) { return $script:imgCache[$key] }
    try {
        if (-not $path -or -not (Test-Path -LiteralPath $path)) { return $null }
        $ico = [System.Drawing.Icon]::ExtractAssociatedIcon($path)
        $src = [System.Windows.Interop.Imaging]::CreateBitmapSourceFromHIcon($ico.Handle, [System.Windows.Int32Rect]::Empty, [System.Windows.Media.Imaging.BitmapSizeOptions]::FromEmptyOptions())
        $src.Freeze()
        $script:imgCache[$key] = $src
        return $src
    } catch { return $null }
}
function Add-CoverLayers($grid, $bmp, $kind, $radius) {
    if ($kind -eq 'portrait') {
        $cv = New-Object Windows.Controls.Border
        $cv.CornerRadius = $radius
        $ib = New-Object Windows.Media.ImageBrush -ArgumentList $bmp; $ib.Stretch = 'UniformToFill'
        $cv.Background = $ib
        [void]$grid.Children.Insert(1, $cv)
        return
    }
    # immagine orizzontale intera al centro; dietro gli stessi colori sfocati (l'immagine ridotta a pochi punti e ingrandita: niente scritte doppie, niente RAM)
    $bg = New-Object Windows.Controls.Border
    $bg.CornerRadius = $radius
    $tiny = New-Object Windows.Media.Imaging.TransformedBitmap $bmp, (New-Object Windows.Media.ScaleTransform (7.0 / $bmp.PixelWidth), (4.0 / $bmp.PixelHeight))
    $tiny.Freeze()
    $ib = New-Object Windows.Media.ImageBrush -ArgumentList $tiny; $ib.Stretch = 'Fill'
    [Windows.Media.RenderOptions]::SetBitmapScalingMode($bg, 'HighQuality')
    $bg.Background = $ib
    [void]$grid.Children.Insert(1, $bg)
    $dk = New-Object Windows.Controls.Border
    $dk.CornerRadius = $radius; $dk.Background = Brush '#4009060F'
    [void]$grid.Children.Insert(2, $dk)
    $im = New-Object Windows.Controls.Image
    $im.Source = $bmp; $im.Stretch = 'Uniform'; $im.VerticalAlignment = 'Center'
    [void]$grid.Children.Insert(3, $im)
}
# Copertine caricate poche per volta: la libreria compare subito, le immagini arrivano subito dopo
$artTimer = New-Object Windows.Threading.DispatcherTimer
$artTimer.Interval = [TimeSpan]::FromMilliseconds(16)
$artTimer.Add_Tick({
    $n = 0
    while ($n -lt 5 -and $script:artQueue.Count -gt 0) {
        $it = $script:artQueue.Dequeue(); $n++
        try {
            if ($it.Art) {
                $bmp = Get-Bitmap $it.Art.Src $(if ($it.Art.Kind -eq 'portrait') { $it.W * 1.15 } else { [math]::Max($it.W * 1.15, 180) })
                if ($bmp) { Add-CoverLayers $it.Grid $bmp $it.Art.Kind $it.R }
            } elseif ($it.Exe) {
                $ic = Get-ExeIcon $it.Exe
                if ($ic) { $im = New-Object Windows.Controls.Image; $im.Source = $ic; $sz = $(if ($it.W -lt 100) { 24 } else { 44 }); $im.Width = $sz; $im.Height = $sz; $im.VerticalAlignment = 'Top'; $im.Margin = $(if ($it.W -lt 100) { '0,8,0,0' } else { '0,40,0,0' }); [void]$it.Grid.Children.Add($im) }
            }
        } catch {}
    }
    if ($script:artQueue.Count -eq 0) { $artTimer.Stop() }
})
function Get-GameExe($g) {
    if ($g.PSObject.Properties['Exe'] -and $g.Exe) { return [string]$g.Exe }
    if ($g.Source -in @('Manuale', 'GOG')) { return [string]$g.Launch }
    return ''
}
function New-CoverGrid($g, $w, $h, $radius) {
    $grid = New-Object Windows.Controls.Grid
    $grid.Width = $w; $grid.Height = $h; $grid.ClipToBounds = $true
    $ph = New-Object Windows.Controls.Border
    $ph.CornerRadius = $radius
    $cols = switch ($g.Source) { 'Steam' { $script:T.Acd, '#0B0814' } 'Epic' { '#26213A', '#0B0A12' } 'Xbox' { '#1B2E25', '#0A120E' } 'GOG' { '#33204F', '#0E0A18' } default { $script:T.Acd, '#120A20' } }
    $ph.Background = New-Grad $cols[0] $cols[1]
    $tn = New-Text $g.Name $(if ($w -lt 100) { 10 } else { 14 }) '#F3EEFF' 'Bold'
    $tn.TextWrapping = 'Wrap'; $tn.TextAlignment = 'Center'; $tn.VerticalAlignment = 'Center'; $tn.Margin = '10'
    $ph.Child = $tn
    [void]$grid.Children.Add($ph)
    $art = Get-CoverArt $g
    if ($art) { $script:artQueue.Enqueue(@{ Grid = $grid; Art = $art; W = $w; R = $radius }) }
    elseif ((Get-GameExe $g) -and $h -gt 60) { $script:artQueue.Enqueue(@{ Grid = $grid; Exe = (Get-GameExe $g); W = $w; R = $radius }) }
    $artTimer.Start()
    return $grid
}

# ---------------------------------------------------------------- HOME
function Select-Game($g, $noSave) {
    if (-not $g) { return }
    $script:selected = $g
    # solo una scelta dell'utente viene ricordata: quella automatica resta "l'ultimo giocato"
    if (-not $noSave) { if (Is-Installed $g) { $script:cfg.selectedId = $g.Id }; Save-Soon }
    Update-Hero
    Update-HomeStats
    Render-Recent
}
function Update-Hero {
    $g = $script:selected
    $inst = Is-Installed $g
    $lblGameName.Text = $g.Name
    $lblStore.Text = $g.Source; $storeBadge.Visibility = $(if ($inst) { 'Visible' } else { 'Hidden' })
    $btnFav.Visibility = $(if ($inst) { 'Visible' } else { 'Hidden' }); $btnChange.Visibility = $btnFav.Visibility
    $lblGameDesc.Text = Get-GameDesc $g
    $i = Get-GameInfo $g
    $lblGameHours.Text = $(if (-not $inst) { '' } elseif ($i.Sec -gt 0) { "Ci hai giocato " + (Fmt-Hours $i.Sec) + $(if ($i.Last) { ", l'ultima volta " + (Fmt-Ago $i.Last) } else { '' }) } else { 'Non ci hai ancora giocato' })
    $lblFav.Text = $(if ($script:favs.Contains($g.Id)) { Ico 0xE735 } else { Ico 0xE734 })
    $prof = Resolve-GameProfile $g
    if ($prof -eq 'global') { $prof = [string]$script:cfg.profile }
    $btnProfileHome.Content = Get-ProfileLabel $prof
    $hsrc = Get-HeroArt $g
    # il disegno parte solo se lo sfondo cambia davvero
    if ($script:heroKey -ne "$($g.Id)|$hsrc") {
        $script:heroKey = "$($g.Id)|$hsrc"
        $bmp = $null
        if ($hsrc) { $bmp = Get-Bitmap $hsrc 1100 }
        if ($bmp) {
            $ib = New-Object Windows.Media.ImageBrush -ArgumentList $bmp
            $ib.Stretch = 'UniformToFill'; $ib.AlignmentX = 'Right'
            $heroBg.Background = $ib
        } else { $heroBg.Background = New-Grad $script:T.Acd '#08060F' }
        Anim $heroBg $OpacityDP 1 350 0.25
        Anim $heroText $OpacityDP 1 300 0
    }
    Update-StartButtons
}
function Update-StartButtons {
    # AVVIA GIOCO apre la finestra di scelta: da qui non parte mai un gioco da solo
    $lblStartText.Text = $(switch ($script:state) { 'wait' { 'ANNULLA AVVIO' } 'game' { 'IN GIOCO' } default { 'AVVIA GIOCO' } })
    $btnStart.IsEnabled = ($script:state -in @('ready', 'wait'))
}
# --- Titoli della Home: si alternano ogni 7,5 secondi con dissolvenza e movimento verticale. Tra asterischi le parole in evidenza.
$HeroTitles = @('YOUR *GAMING.* YOUR *RULES.*', 'READY TO *PLAY?*', '*UNLEASH* YOUR PERFORMANCE.', 'ENTER THE *GAME.*', 'YOUR NEXT *GAMING* SESSION STARTS HERE.')
$script:titleIx = 0; $script:titleSeq = 0
function Set-HeroTitle($text, $enter) {
    $heroTitle.Children.Clear()
    $heroTitle.BeginAnimation($OpacityDP, $null); $heroTitle.Opacity = 1
    $heroTitleY.BeginAnimation($TyDP, $null); $heroTitleY.Y = 0
    $size = $(if ($script:compact) { 40 } else { 54 })
    $on = $false; $n = 0
    foreach ($w in $text.Split(' ')) {
        if ($w.StartsWith('*')) { $on = $true }
        $t = New-Text $w.Trim('*') $size $(if ($on) { $script:T.Hi } else { '#FFFFFF' }) 'Bold'
        if ($w.EndsWith('*')) { $on = $false }
        $t.FontFamily = $win.Resources['Disp']; $t.Margin = '0,0,15,0'
        $t.LineStackingStrategy = 'BlockLineHeight'; $t.LineHeight = $size * 1.16
        [void]$heroTitle.Children.Add($t)
        if ($enter) {
            $tt = New-Object Windows.Media.TranslateTransform; $t.RenderTransform = $tt; $t.Opacity = 0
            Anim $t $OpacityDP 1 520 0 ($n * 70) 30
            Anim $tt $TyDP 0 620 20 ($n * 70) 30
        }
        $n++
    }
}
function Step-HeroTitle {
    $script:titleIx = ($script:titleIx + 1) % $HeroTitles.Count
    $script:titleSeq++; $script:titleWait = $script:titleSeq
    Anim $heroTitle $OpacityDP 0 420 $null 0 30
    Anim $heroTitleY $TyDP -14 420 $null 0 30
    # la riga sotto cambia nello stesso momento: un ridisegno solo invece di due
    Anim $tickRow $OpacityDP 0 420 $null 0 30
    Anim $tickX $TxDP -36 420 $null 0 30
    After 460 {
        if ($script:titleWait -eq $script:titleSeq) {
            Set-HeroTitle $HeroTitles[$script:titleIx] $true
            $script:tickIx++; Show-TickerLine
            Anim $tickRow $OpacityDP 1 900 0 0 30
            Anim $tickX $TxDP 0 1100 70 0 30
        }
    }
}
$titleTimer = New-Object Windows.Threading.DispatcherTimer
$titleTimer.Interval = [TimeSpan]::FromMilliseconds(7500)
$titleTimer.Add_Tick({ Step-HeroTitle })
# --- Riga sotto il titolo: una frase alla volta che scorre da destra, solo dati veri di questo PC.
# Uno scorrimento continuo ridisegnava la finestra di continuo e teneva occupato quasi un core.
function Get-TickerLines {
    $l = New-Object System.Collections.Generic.List[string]
    $n = @($script:Library).Count
    if ($n -eq 0) { $l.Add('Aggiungi il tuo primo gioco dalla Libreria'); $l.Add('Stellar trova da solo i giochi di Steam, Epic, GOG, Xbox, EA e Ubisoft') ; return $l.ToArray() }
    $l.Add($(if ($n -eq 1) { '1 gioco installato, pronto a partire' } else { "$n giochi installati, pronti a partire" }))
    if ($script:sessions.Count -gt 0) {
        $x = $script:sessions[$script:sessions.Count - 1]
        $l.Add("L'ultima partita: $($x.name), $(Fmt-Ago (Parse-Date $x.start)), $(Fmt-Dur $x.sec)")
        $from = (Get-Date).Date.AddDays(-6); $sum = 0.0
        foreach ($y in $script:sessions) { $d = Parse-Date $y.start; if ($d -and $d -ge $from) { $sum += [double]$y.sec } }
        if ($sum -ge 60) { $l.Add("Negli ultimi 7 giorni hai giocato $(Fmt-Dur $sum)") }
    }
    if ($script:selected.Id -ne $NoGame.Id) { $i = Get-GameInfo $script:selected; $l.Add($(if ($i.Sec -ge 60) { "$($script:selected.Name): $(Fmt-Hours $i.Sec) di gioco finora" } else { "$($script:selected.Name) ti aspetta: non ci hai ancora giocato" })) }
    $l.Add("Profilo di avvio: $(Get-ProfileLabel ([string]$script:cfg.profile))")
    $l.Add('A fine partita Stellar rimette il PC com''era')
    return $l.ToArray()
}
$script:tickLines = @(); $script:tickIx = 0; $script:tickKey = ''
function Show-TickerLine {
    $tickRow.Children.Clear()
    if ($script:tickLines.Count -eq 0) { return }
    $dot = New-Object Windows.Shapes.Ellipse; $dot.Width = 5; $dot.Height = 5; $dot.Fill = Brush $script:T.Acl; $dot.VerticalAlignment = 'Center'; $dot.Margin = '0,1,12,0'
    $tx = New-Text $script:tickLines[$script:tickIx % $script:tickLines.Count] 14 '#D6CDEB'; $tx.VerticalAlignment = 'Center'
    [void]$tickRow.Children.Add($dot); [void]$tickRow.Children.Add($tx)
}
function Build-Ticker {
    $lines = @(Get-TickerLines); $key = $lines -join '|'
    if ($key -eq $script:tickKey) { return }
    $script:tickKey = $key; $script:tickLines = $lines; $script:tickIx = 0
    Show-TickerLine
}
# Titoli, riga che scorre e bordo si muovono solo quando qualcuno li guarda: Home aperta, finestra davanti, niente gioco in corso
function Update-Motion {
    Update-Sparkle
    $run = ($script:cfg.anim -and $script:cfg.titles -and $script:page -eq 'Home' -and $script:state -eq 'ready' -and -not $script:idle -and
            $win.WindowState -ne 'Minimized' -and $win.IsActive -and $launchLayer.Visibility -ne 'Visible')
    if ($heroTitle.Children.Count -eq 0) { Set-HeroTitle $HeroTitles[$script:titleIx] $run }
    if ($run) {
        if (-not $titleTimer.IsEnabled) { $titleTimer.Start() }
    } else { $titleTimer.Stop() }
}
function Resolve-GameProfile($g) {
    if ($g -and $script:cfg.gameProfiles.ContainsKey($g.Id)) { return [string]$script:cfg.gameProfiles[$g.Id] }
    return 'global'
}
function Render-Recent {
    $wpRecent.Children.Clear()
    $all = @($script:Library | ForEach-Object { $i = Get-GameInfo $_; @{ G = $_; Last = $i.Last; Sec = $i.Sec } })
    $items = @($all | Where-Object { $_.Last } | Sort-Object { $_.Last } -Descending)
    foreach ($it in ($items | Select-Object -First 3)) {
        $b = New-Object Windows.Controls.Button
        $b.Style = $win.Resources['Tile']; $b.Padding = '0'; $b.Margin = '0,0,8,0'; $b.Height = 84
        $b.Tag = $it.G; $b.ToolTip = $it.G.Name + ', ' + (Fmt-Ago $it.Last)
        $b.Content = (New-CoverGrid $it.G 76 82 14)
        $b.Add_Click({ param($s, $e) Open-Launch $s.Tag })
        [void]$wpRecent.Children.Add($b)
    }
    $lblNoRecent.Visibility = $(if ($items.Count -gt 0) { 'Collapsed' } else { 'Visible' })
    $wpRecent.Visibility = $(if ($items.Count -gt 0) { 'Visible' } else { 'Collapsed' })
    # carosello: gioco scelto, preferiti e recenti
    $heroNew = New-Object System.Collections.ArrayList
    $ids = @{}
    $cands = New-Object System.Collections.ArrayList
    if (Is-Installed $script:selected) { [void]$cands.Add($script:selected) }
    foreach ($g in @($script:Library)) { if ($g -and $script:favs.Contains([string]$g.Id)) { [void]$cands.Add($g) } }
    foreach ($it in @($items)) { if ($it) { [void]$cands.Add($it.G) } }
    foreach ($g in $cands) {
        if ($g -and -not $ids.ContainsKey([string]$g.Id) -and $heroNew.Count -lt 6) { $ids[[string]$g.Id] = $true; [void]$heroNew.Add($g) }
    }
    $keep = $false
    if (@($script:heroList).Count -gt 0) {
        $old = @(@($script:heroList) | Where-Object { $_ -and $ids.ContainsKey([string]$_.Id) })
        if ($old.Count -eq $heroNew.Count) { $keep = $true }
    }
    if ($keep) { $script:heroList = $old } else { $script:heroList = $heroNew.ToArray() }
    $heroDots.Children.Clear()
    foreach ($g in $script:heroList) {
        $d = New-Object Windows.Controls.Border
        $on = ($g.Id -eq $script:selected.Id)
        $d.Width = $(if ($on) { 22 } else { 7 }); $d.Height = 6; $d.CornerRadius = 3; $d.Margin = '3,0,3,0'
        $d.Background = Brush $(if ($on) { $script:T.Acl } else { '#55FFFFFF' })
        [void]$heroDots.Children.Add($d)
    }
    $vis = $(if ($script:heroList.Count -gt 1) { 'Visible' } else { 'Collapsed' })
    $heroNav.Visibility = $vis
}
function Move-Hero($dir) {
    $l = @($script:heroList)
    if ($l.Count -lt 2) { return }
    $i = 0
    for ($k = 0; $k -lt $l.Count; $k++) { if ($l[$k].Id -eq $script:selected.Id) { $i = $k } }
    Select-Game $l[($i + $dir + $l.Count) % $l.Count]
}
function Draw-Stars {
    $heroStars.Children.Clear()
    $w = $heroStars.ActualWidth; $h = $heroStars.ActualHeight
    if ($w -lt 50) { return }
    $rnd = New-Object System.Random 7
    for ($k = 0; $k -lt 70; $k++) {
        $x = [math]::Sqrt($rnd.NextDouble()); $y = $rnd.NextDouble()
        $d = 0.8 + 2.0 * [math]::Pow($rnd.NextDouble(), 3)
        $e = New-Object Windows.Shapes.Ellipse
        $e.Width = $d; $e.Height = $d
        $e.Fill = Brush $(if ($rnd.NextDouble() -lt 0.3) { $script:T.Acl } else { '#FFFFFF' })
        $e.Opacity = 0.2 + 0.5 * $rnd.NextDouble()
        [Windows.Controls.Canvas]::SetLeft($e, $x * $w); [Windows.Controls.Canvas]::SetTop($e, $y * $h * 0.7)
        [void]$heroStars.Children.Add($e)
    }
    $script:sparkle = $false; Update-Sparkle
}
# Sfondo della finestra: due disegni soli (stelle bianche e colorate), fermi
function Draw-Space {
    $w = $spaceStars.ActualWidth; $h = $spaceStars.ActualHeight
    if ($w -lt 50) { return }
    $rnd = New-Object System.Random 11
    $ga = New-Object Windows.Media.GeometryGroup; $gb = New-Object Windows.Media.GeometryGroup
    for ($k = 0; $k -lt 110; $k++) {
        $r = 0.4 + 0.9 * [math]::Pow($rnd.NextDouble(), 3)
        $c = New-Object Windows.Media.EllipseGeometry (New-Object Windows.Point ($rnd.NextDouble() * $w), ($rnd.NextDouble() * $h)), $r, $r
        if ($rnd.NextDouble() -lt 0.33) { $gb.Children.Add($c) } else { $ga.Children.Add($c) }
    }
    $ga.Freeze(); $gb.Freeze(); $starsA.Data = $ga; $starsB.Data = $gb
}
$spaceStars.Add_SizeChanged({ $script:spaceDue = Get-Date; After 250 { if (((Get-Date) - $script:spaceDue).TotalMilliseconds -ge 235) { Draw-Space } } })
# Otto stelle che brillano e il pallino PRONTO che pulsa: solo con la finestra in primo piano, mai a riposo o durante il gioco
function Update-Sparkle {
    $on = ($script:cfg.anim -and $script:state -eq 'ready' -and -not $script:idle -and $win.IsActive -and $win.WindowState -ne 'Minimized')
    if ($on -ne $script:pulse) {
        $script:pulse = $on
        if ($on) { Loop-Anim $statusDot $OpacityDP 1 0.45 1500 $true 10 } else { $statusDot.BeginAnimation($OpacityDP, $null); $statusDot.Opacity = 1 }
    }
    $st = ($on -and $script:page -eq 'Home' -and $launchLayer.Visibility -ne 'Visible')
    if ($st -eq $script:sparkle) { return }
    $script:sparkle = $st; $i = 0
    foreach ($e in @($heroStars.Children | Sort-Object { -$_.Width } | Select-Object -First 8)) {
        if ($st) { Loop-Anim $e $OpacityDP 0.9 0.15 (1300 + 370 * $i) $true 8 } else { $e.BeginAnimation($OpacityDP, $null) }
        $i++
    }
}
# Le stelle si ridisegnano solo quando cambia la misura del riquadro
$heroStars.Add_SizeChanged({ $script:starsDue = Get-Date; After 250 { if (((Get-Date) - $script:starsDue).TotalMilliseconds -ge 235) { Draw-Stars } } })
function Update-HomeStats {
    $g = $script:selected
    $i = Get-GameInfo $g
    $lblStGame.Text = Fmt-Hours $i.Sec
    $lblStGameName.Text = $(if (Is-Installed $g) { "ore giocate a " + $g.Name } else { 'ore giocate al gioco scelto' })
    Build-Ticker
    $tot = 0.0
    # contano anche i giochi disinstallati: le ore restano tue
    $ids = @{}; foreach ($k in @($script:stats.games.Keys)) { $ids[[string]$k] = $true }; foreach ($k in @($script:steamApps.Keys)) { $ids["steam:$k"] = $true }
    foreach ($k in $ids.Keys) { $tot += (Get-GameInfo @{ Id = $k }).Sec }
    $lblStTotal.Text = Fmt-Hours $tot
    $lblStSessions.Text = [string]$script:sessions.Count
    if ($script:sessions.Count -gt 0) {
        $ls = $script:sessions[$script:sessions.Count - 1]
        $d = Parse-Date $ls.start
        $lblStLast.Text = Fmt-Ago $d
        $lblStLastSub.Text = "ultima sessione: " + $ls.name + ", " + (Fmt-Dur $ls.sec)
    } else { $lblStLast.Text = 'mai'; $lblStLastSub.Text = 'ultima sessione registrata con Stellar' }
    Update-SysState
    Update-UpdateCard
}
# Stato sistema: solo controlli reali, nessun voto inventato
function Update-SysState {
    $issues = New-Object System.Collections.Generic.List[string]
    if (Test-Path -LiteralPath $StateFile) { if ($script:state -eq 'ready') { $issues.Add('impostazioni di gioco ancora attive: premi Ripristina in Ottimizzazioni') } }
    try {
        $sd = New-Object IO.DriveInfo ($env:SystemDrive)
        if ($sd.IsReady -and $sd.TotalSize -gt 0 -and ($sd.AvailableFreeSpace / $sd.TotalSize) -lt 0.1) { $issues.Add(("disco {0} quasi pieno: {1} liberi" -f $env:SystemDrive, (Fmt-GB $sd.AvailableFreeSpace))) }
    } catch {}
    if ($script:lastRamPct -and $script:lastRamPct -gt 88) { $issues.Add("RAM quasi piena ($([int]$script:lastRamPct)%)") }
    if ($script:hwInfo -and $script:hwInfo.sys -and $script:hwInfo.sys.secureBoot -eq 'off' -and $script:selected.Id -eq $BuiltIn.Id) { $issues.Add('Secure Boot spento: Battlefield 6 lo richiede') }
    if ($issues.Count -eq 0) {
        $lblSysState.Text = 'Tutto pronto'
        $lblSysDetail.Text = 'Nessun problema trovato: spazio su disco, memoria e impostazioni a posto.'
        $sysStateIcon.Text = Ico 0xE73E; $sysStateIcon.Foreground = Brush '#00D26A'; $sysStateBg.Fill = Brush '#1A00D26A'
    } else {
        $lblSysState.Text = $(if ($issues.Count -eq 1) { 'Da controllare' } else { "$($issues.Count) cose da controllare" })
        $lblSysDetail.Text = ($issues -join '; ')
        $sysStateIcon.Text = Ico 0xE7BA; $sysStateIcon.Foreground = Brush '#FFB547'; $sysStateBg.Fill = Brush '#1AFFB547'
    }
}
function Update-UpdateCard {
    if ($script:remote -and (Test-NewerVersion $script:remote.version $AppVersion)) {
        $lblUpdTitle.Text = "Nuova versione $($script:remote.version)"
        $lblUpdSub.Text = "Tu hai la $AppVersion. Prima di installare salvo una copia dei file attuali."
        $btnUpdHome.Visibility = 'Visible'; $updDot.Visibility = 'Visible'
    } else {
        $lblUpdTitle.Text = "Stellar $AppVersion"
        $lblUpdSub.Text = $(if ($script:remote) { 'È la versione più recente.' } elseif ($script:updChecked) { 'Controllo non riuscito (sei offline?).' } else { 'Controllo su GitHub in corso.' })
        $btnUpdHome.Visibility = 'Collapsed'; $updDot.Visibility = 'Collapsed'
    }
}

# ---------------------------------------------------------------- Monitoraggio hardware
# Contatori creati in background (la prima creazione di Windows è lenta), poi letti dalla finestra in pochi microsecondi
function Init-Counters {
    Start-Bg 'counters' {
        $r = @{ Cpu = $null; Perf = $null; Temp = @(); Ci = (New-Object Microsoft.VisualBasic.Devices.ComputerInfo) }
        foreach ($pair in @(@('Processor Information', '% Processor Utility'), @('Processor', '% Processor Time'))) {
            try { $c = New-Object Diagnostics.PerformanceCounter($pair[0], $pair[1], '_Total'); [void]$c.NextValue(); $r.Cpu = $c; break } catch {}
        }
        try { $c = New-Object Diagnostics.PerformanceCounter('Processor Information', '% Processor Performance', '_Total'); [void]$c.NextValue(); $r.Perf = $c } catch {}
        try {
            $cat = New-Object Diagnostics.PerformanceCounterCategory('Thermal Zone Information')
            $list = New-Object System.Collections.ArrayList
            foreach ($n in $cat.GetInstanceNames()) { try { $c = New-Object Diagnostics.PerformanceCounter('Thermal Zone Information', 'Temperature', $n); [void]$c.NextValue(); [void]$list.Add($c) } catch {} }
            $r.Temp = $list.ToArray()
        } catch {}
        $r
    } @() {
        param($r)
        if ($r) { $script:pc.Cpu = $r.Cpu; $script:pc.Perf = $r.Perf; $script:pc.Temp = @($r.Temp); $script:pc.Ci = $r.Ci }
        if (-not $script:pc.Ci) { $script:pc.Ci = New-Object Microsoft.VisualBasic.Devices.ComputerInfo }
        Update-Stats
    }
}
# Ciclo GPU in background: nvidia-smi (come nella 2.x) oppure i contatori di Windows per le altre schede
function Start-GpuLoop {
    Start-Bg 'gpu' {
        param($HW)
        $smi = Get-NvidiaSmi
        $cnt = @{}
        while ($HW.Run) {
            if (-not $HW.Pause) {
                $g = $null
                if ($smi) { $g = Read-NvidiaGpu $smi }
                if (-not $g) { $g = Read-WindowsGpu $cnt }
                $HW.Gpu = $g
            }
            for ($i = 0; $i -lt [int]($HW.Interval / 200) -and $HW.Run; $i++) { if ($HW.Pause) { Start-Sleep -Milliseconds 1000; break }; Start-Sleep -Milliseconds 200 }
        }
        'fine'
    } @(, $script:HW) $null
}
# Cerchio dell'uso: 0 = vuoto, 100 = pieno. Si muove solo quando il numero cambia davvero.
function Set-Ring($ring, $pct) {
    $to = 42.41 * (1 - [math]::Min(100.0, [math]::Max(0.0, [double]$pct)) / 100)
    if ([math]::Abs([double]$ring.StrokeDashOffset - $to) -lt 0.2) { return }
    $dp = [Windows.Shapes.Shape]::StrokeDashOffsetProperty
    if ($script:cfg.anim -and $win.IsActive -and -not $script:idle) { Anim $ring $dp $to 450 $null 0 15 } else { $ring.BeginAnimation($dp, $null); $ring.StrokeDashOffset = $to }
}
function Draw-Spark($cv, $line, $fill, $hist, $max) {
    $w = $cv.ActualWidth; $h = $cv.ActualHeight
    if ($w -lt 10 -or $h -lt 10 -or $hist.Count -lt 2) { return }
    if (-not $max -or $max -le 0) { $max = 100.0 }
    $n = $hist.Count
    $step = $w / 39.0
    $x0 = $w - ($n - 1) * $step
    $pts = New-Object Windows.Media.PointCollection
    $fp = New-Object Windows.Media.PointCollection
    [void]$fp.Add((New-Object Windows.Point $x0, $h))
    for ($i = 0; $i -lt $n; $i++) {
        $v = [math]::Min($max, [math]::Max(0.0, $hist[$i]))
        $pt = New-Object Windows.Point ($x0 + $i * $step), ($h - 3 - ($h - 6) * $v / $max)
        [void]$pts.Add($pt); [void]$fp.Add($pt)
    }
    [void]$fp.Add((New-Object Windows.Point $w, $h))
    $line.Points = $pts; $fill.Points = $fp
    # scorrimento morbido verso sinistra (linea animata, leggera)
    if ($script:cfg.anim -and $win.IsActive -and -not $script:idle) {
        foreach ($el in @($line, $fill)) {
            if (-not ($el.RenderTransform -is [Windows.Media.TranslateTransform])) { $el.RenderTransform = New-Object Windows.Media.TranslateTransform }
            Anim $el.RenderTransform $TxDP 0 450 $step 0 15
        }
    }
}
function Push-Hist($list, $v, $max) { $list.Add([double]$v); while ($list.Count -gt $max) { $list.RemoveAt(0) } }
function Update-Stats {
    $homeVis = ($script:page -eq 'Home' -and $win.WindowState -ne 'Minimized')
    $ci = $script:pc.Ci
    # CPU
    $cpu = $null
    if ($script:pc.Cpu) { try { $cpu = [math]::Min(100.0, [double]$script:pc.Cpu.NextValue()) } catch {} }
    if ($null -ne $cpu) {
        Push-Hist $script:cpuHist $cpu 40
        $lblCpu.Text = ("{0:N0}%" -f $cpu)
        $sub = New-Object System.Collections.Generic.List[string]
        if ($script:pc.Perf -and $script:hwInfo -and $script:hwInfo.cpu -and $script:hwInfo.cpu.maxMhz) {
            try { $mhz = $script:hwInfo.cpu.maxMhz * $script:pc.Perf.NextValue() / 100.0; $sub.Add(("{0:N2} GHz" -f ($mhz / 1000))) } catch {}
        }
        if ($script:hwInfo -and $script:hwInfo.cpu) { $sub.Add(("{0} core, {1} thread" -f $script:hwInfo.cpu.cores, $script:hwInfo.cpu.threads)) }
        $lblCpuSub.Text = ($sub -join ', ')
        $t = $null
        foreach ($c in @($script:pc.Temp)) { try { $k = $c.NextValue(); if ($k -gt 200 -and $k -lt 400) { $cc = $k - 273.15; if ($null -eq $t -or $cc -gt $t) { $t = $cc } } } catch {} }
        $lblCpuTemp.Text = $(if ($null -ne $t) { "{0:N0} °C" -f $t } else { 'temp. N/D' })
        $lblCpuTemp.ToolTip = $(if ($null -ne $t) { 'Sensore termico ACPI di Windows: può differire dalla temperatura dei core.' } else { 'Questo PC non espone la temperatura del processore a Windows.' })
        $script:lastCpuTemp = $t
        if ($homeVis) { Set-Ring $ringCpu $cpu; Draw-Spark $cvCpu $polyCpu $polyCpuFill $script:cpuHist 100 }
    }
    # RAM
    if ($ci) {
        try {
            $tot = [double]$ci.TotalPhysicalMemory; $av = [double]$ci.AvailablePhysicalMemory
            $pct = 100.0 * ($tot - $av) / $tot
            $script:lastRamPct = $pct; $script:lastRam = @{ Total = $tot; Avail = $av }
            Push-Hist $script:ramHist $pct 40
            $lblRam.Text = ("{0:N0}%" -f $pct)
            $lblRamSub.Text = ("{0:N1} di {1:N1} GB usati" -f (($tot - $av) / 1GB), ($tot / 1GB))
            if ($homeVis) { Set-Ring $ringRam $pct; Draw-Spark $cvRam $polyRam $polyRamFill $script:ramHist 100 }
            if ($script:page -eq 'Tools') {
                $lblMemPct.Text = ("{0:N0}% usata" -f $pct)
                $memBar.Width = [math]::Max(0, ($memBar.Parent.ActualWidth) * $pct / 100.0)
                $lblMemUsed.Text = ("In uso: {0} su {1}" -f (Fmt-GB ($tot - $av)), (Fmt-GB $tot))
                $lblMemAvail.Text = ("Disponibile: {0}" -f (Fmt-GB $av))
            }
        } catch {}
    }
    # GPU
    $g = $script:HW.Gpu
    if ($g -and $null -ne $g.Util) {
        Push-Hist $script:gpuHist $g.Util 40
        $lblGpu.Text = ("{0:N0}%" -f $g.Util)
        $lblGpuHead.ToolTip = $(if ($g.Src -eq 'nvidia-smi') { 'GPU (NVIDIA)' } else { 'GPU' })
        $lblGpuTemp.Text = $(if ($null -ne $g.Temp) { "{0:N0} °C" -f $g.Temp } else { 'temp. N/D' })
        $vr = ''
        if ($null -ne $g.Used -and $null -ne $g.Total -and $g.Total -gt 0) { $vr = ("VRAM {0:N1} di {1:N1} GB" -f ($g.Used / 1024), ($g.Total / 1024)) }
        elseif ($null -ne $g.Used) {
            $totV = $null
            if ($script:hwInfo -and $script:hwInfo.gpus) { foreach ($x in @($script:hwInfo.gpus)) { if ($x.vram -and ($null -eq $totV -or $x.vram -gt $totV)) { $totV = $x.vram } } }
            $vr = $(if ($totV) { "VRAM {0:N1} di {1:N1} GB" -f ($g.Used / 1024), ($totV / 1GB) } else { "VRAM {0:N1} GB in uso" -f ($g.Used / 1024) })
        }
        $lblGpuSub.Text = $vr
        if ($homeVis) { Set-Ring $ringGpu $g.Util; Draw-Spark $cvGpu $polyGpu $polyGpuFill $script:gpuHist 100 }
    } elseif ($script:gpuChecks -gt 3) {
        $lblGpu.Text = 'N/D'; $lblGpuSub.Text = 'utilizzo non leggibile su questo PC'; $lblGpuTemp.Text = ''
    }
    $script:gpuChecks++
    if ($script:page -eq 'Pc') { Update-PcLive }
    if ($script:page -eq 'Perf') { Update-PerfPage }
}
function Update-Session {
    if ($script:sessionStart) {
        $span = (Get-Date) - $script:sessionStart
        $lblSession.Text = ("{0:00}:{1:00}:{2:00}" -f [int][math]::Floor($span.TotalHours), $span.Minutes, $span.Seconds)
        $lblSessionSub.Text = $script:cur.Name
        $sessBar.Width = ($sessBar.Parent.ActualWidth) * (($span.TotalMinutes % 120) / 120.0)
    }
}
# Intervalli intelligenti: veloce solo se serve, fermo durante il gioco o a finestra ridotta
function Update-Timers {
    $min = ($win.WindowState -eq 'Minimized')
    $statsNeeded = ($script:page -in @('Home', 'Tools', 'Pc', 'Perf')) -and -not $min -and $script:state -ne 'game'
    if ($statsNeeded) {
        $statTimer.Interval = [TimeSpan]::FromMilliseconds($(if (-not $win.IsActive -or $script:idle) { 5000 } elseif ($script:page -eq 'Home') { 1500 } else { 2500 }))
        if (-not $statTimer.IsEnabled) { $statTimer.Start() }
    } else { $statTimer.Stop() }
    $script:HW.Pause = -not ($statsNeeded -and ($script:page -in @('Home', 'Pc')))
    $script:HW.Interval = $(if ($win.IsActive -and -not $script:idle) { 2000 } else { 5000 })
    if ($script:page -eq 'Disc' -and -not $min -and $win.IsActive) { if (-not $discTimer.IsEnabled) { $discTimer.Start() } } else { $discTimer.Stop() }
    Update-EngineMode
    if ($script:sessionStart -and -not $min) { if (-not $sessionTimer.IsEnabled) { $sessionTimer.Start() } } else { $sessionTimer.Stop() }
    Update-Led
    Update-Motion
}
$statTimer = New-Object Windows.Threading.DispatcherTimer
$statTimer.Interval = [TimeSpan]::FromMilliseconds(1500)
$statTimer.Add_Tick({ Update-Stats })
$discTimer = New-Object Windows.Threading.DispatcherTimer
$discTimer.Interval = [TimeSpan]::FromSeconds(3)
$discTimer.Add_Tick({ Update-DiscordStatus })
$sessionTimer = New-Object Windows.Threading.DispatcherTimer
$sessionTimer.Interval = [TimeSpan]::FromSeconds(1)
$sessionTimer.Add_Tick({ Update-Session })

# Dopo 3 minuti senza mouse e tastiera Stellar va a riposo: niente animazioni e misure più rade. Al primo movimento riparte.
$idleTimer = New-Object Windows.Threading.DispatcherTimer
$idleTimer.Interval = [TimeSpan]::FromSeconds(20)
$idleTimer.Add_Tick({
    if (-not $win.IsActive -or $script:state -eq 'game') { return }
    $now = ([Stellar.Native]::IdleSeconds() -ge 180)
    if ($now -ne $script:idle) { $script:idle = $now; $idleTimer.Interval = [TimeSpan]::FromSeconds($(if ($now) { 2 } else { 20 })); Update-Timers }
})
# Restituisce a Windows la memoria che non serve: finestra ridotta a icona o gioco in corso
function Free-Memory($all) {
    $script:imgCache = @{}
    if ($all -and $script:page -ne 'Lib') { $script:artQueue.Clear(); $script:libQueue.Clear(); $wpGames.Children.Clear(); $script:libDirty = $true }
    if ($all -and $launchLayer.Visibility -ne 'Visible') { $wpLaunch.Children.Clear() }
    [GC]::Collect()   # senza aspettare i finalizzatori: farlo dal filo della finestra può bloccarla
    if ($all) { try { [void][Stellar.Native]::EmptyWorkingSet([Diagnostics.Process]::GetCurrentProcess().Handle) } catch {} }
}

# ---------------------------------------------------------------- LIBRERIA
function Rebuild-Library {
    $ok = { param($l) @(@($l) | Where-Object { $_ -and -not $script:gone.ContainsKey([string]$_.Id) }) }
    $script:Library = Build-Library (& $ok $script:lib.scanned) (& $ok $script:lib.manual)
    $script:twins = Get-TwinStores $script:Library
    $ids = @{}; foreach ($g in $script:Library) { $ids[[string]$g.Id] = $true }
    $script:Owned = @(@($script:lib.owned) | Where-Object { $_ -and -not $ids.ContainsKey([string]$_.Id) })
    $script:libDirty = $true
}
# In evidenza il gioco scelto dall'utente; se non c'è (o è stato disinstallato) l'ultimo giocato, altrimenti il primo
function Sync-Selection {
    $sel = $(if ($script:cfg.selectedId) { Find-Game ([string]$script:cfg.selectedId) } else { $null })
    if (-not $sel) {
        $best = @($script:Library | ForEach-Object { $i = Get-GameInfo $_; [pscustomobject]@{ G = $_; Last = $(if ($i.Last) { $i.Last } else { [datetime]::MinValue }) } } | Sort-Object Last -Descending | Select-Object -First 1)
        $sel = $(if ($best.Count) { $best[0].G } else { $NoGame })
    }
    $script:selected = $sel
}
function New-LibItem($g) {
    $i = Get-GameInfo $g
    return [pscustomobject]@{ G = $g; Sec = $i.Sec; Last = $(if ($i.Last) { $i.Last } else { [datetime]::MinValue }); Fav = $script:favs.Contains($g.Id); Name = $g.Name; Info = $i }
}
function Render-Library {
    $script:libDirty = $false
    $shown = $(if ($script:libEnter) { 0 } else { $wpGames.Children.Count })   # aggiornando la pagina non perdo il punto in cui ero
    $wpGames.Children.Clear()
    $script:artQueue.Clear()
    $q = $txtSearch.Text.Trim()
    # il filtro di un negozio rimasto senza giochi torna a Tutti
    $chips = @(@($fSteam, 'Steam'), @($fEpic, 'Epic'), @($fGog, 'GOG'), @($fXbox, 'Xbox'), @($fEa, 'EA'), @($fUbi, 'Ubisoft'), @($fManual, 'Manuale'))
    foreach ($c in $chips) {
        $has = (@($script:Library | Where-Object { $_.Source -eq $c[1] }).Count -gt 0)
        $c[0].Visibility = $(if ($has) { 'Visible' } else { 'Collapsed' })
        if (-not $has -and $script:cfg.filter -eq $c[1]) { $script:cfg.filter = 'all' }
    }
    # "Da installare" resta sempre a disposizione: porta ai giochi Steam o, se manca il collegamento, spiega come averli
    $f = [string]$script:cfg.filter
    $src = $(if ($f -eq 'todo') { $script:Owned } else { $script:Library })
    $items = @($src | Where-Object { -not $q -or $_.Name.IndexOf($q, [StringComparison]::OrdinalIgnoreCase) -ge 0 } | ForEach-Object { New-LibItem $_ } | Where-Object {
        $x = $_; switch ($f) { 'fav' { $x.Fav } 'recent' { $x.Last -ne [datetime]::MinValue } 'all' { $true } 'todo' { $true } default { $x.G.Source -eq $f } }
    })
    $order = switch ([string]$script:cfg.sort) {
        'recent' { @{ Expression = 'Last'; Descending = $true } }
        'hours'  { @{ Expression = 'Sec';  Descending = $true } }
        default  { @{ Expression = 'Name'; Descending = $false } }
    }
    if ($f -eq 'recent' -and $script:cfg.sort -eq 'name') { $order = @{ Expression = 'Last'; Descending = $true } }
    $items = @($items | Sort-Object -Property $order, @{ Expression = 'Name'; Descending = $false })
    $script:libPos = 0; $script:libQueue.Clear()
    # vista principale: prima i recenti e i preferiti, poi tutti in ordine alfabetico
    if ($f -eq 'all' -and -not $q -and $script:cfg.sort -eq 'name' -and $items.Count -ge 5) {
        $rec = @($items | Where-Object { $_.Last -ne [datetime]::MinValue } | Sort-Object Last -Descending | Select-Object -First 6)
        $fav = @($items | Where-Object { $_.Fav })
        if ($rec.Count) { Add-LibSection 'Recenti' $rec }
        if ($fav.Count) { Add-LibSection 'Preferiti' $fav }
        Add-LibSection $(if ($rec.Count + $fav.Count) { 'Tutti i giochi' } else { '' }) $items
    } else { Add-LibSection '' $items }
    if ($items.Count -eq 0) { Show-LibEmpty $q $f }
    Add-LibMore ([math]::Max(30, $shown))
    $script:libEnter = $false
    $script:libShown = $items.Count
    Update-LibInfo
    foreach ($fb in @($fAll, $fTodo, $fFav, $fRecent) + @($chips | ForEach-Object { $_[0] })) { Set-Chip $fb ($fb.Tag -eq $f) }
    foreach ($sb in @($sName, $sHours, $sRecent)) { Set-Chip $sb ($sb.Tag -eq $script:cfg.sort) }
    foreach ($vb in @($vGrid, $vList)) { Set-Chip $vb ($vb.Tag -eq $script:cfg.view) }
    $coverSize.Visibility = $(if ($script:cfg.view -eq 'list') { 'Collapsed' } else { 'Visible' })
    $lblSearchHint.Visibility = $(if ($txtSearch.Text) { 'Collapsed' } else { 'Visible' })
}
$script:libQueue = New-Object System.Collections.Queue
function Add-LibSection($title, $items) {
    if ($title) { $script:libQueue.Enqueue($title) }
    foreach ($it in $items) { $script:libQueue.Enqueue($it) }
}
# Le schede si creano un po' alla volta, mentre si scorre: con centinaia di giochi la pagina si apre subito e usa meno RAM
function Add-LibMore($n) {
    while ($n -gt 0 -and $script:libQueue.Count) {
        $it = $script:libQueue.Dequeue()
        if ($it -is [string]) {
            $h = New-Text $it 17 '#FFFFFF' 'SemiBold'
            $h.FontFamily = $win.Resources['Disp']; $h.Margin = $(if ($script:cfg.view -eq 'list' -and $wpGames.Children.Count) { '-2,14,0,14' } else { '-2,0,0,14' }); $h.Width = [math]::Max(600, $svLib.ActualWidth - 40)
            [void]$wpGames.Children.Add($h); continue
        }
        $c = $(if ($script:cfg.view -eq 'list') { New-GameRow $it.G $it.Info } else { New-GameCard $it.G $it.Info })
        if ($script:libEnter) { Enter-Stagger $c $script:libPos }
        $script:libPos++; $n--
        [void]$wpGames.Children.Add($c)
    }
}
# Niente da mostrare: dico perché e propongo il passo successivo
function Show-LibEmpty($q, $f) {
    $n = @($script:Owned).Count; $sub = ''; $acts = @()
    $seeTodo = @('Vedi i giochi da installare', { $script:cfg.filter = 'todo'; $script:libEnter = $true; Render-Library })
    $link = @('Collega Steam', { Connect-Steam }); $add = @('Aggiungi un file .exe', { Add-ManualGame })
    if ($q) { $t = "Nessun gioco si chiama ""$q"""; $sub = 'Prova con una parte del nome.' }
    elseif ($f -eq 'fav') { $t = 'Nessun preferito'; $sub = 'Apri un gioco e premi Aggiungi ai preferiti.' }
    elseif ($f -eq 'recent') { $t = 'Nessuna partita ancora'; $sub = 'I giochi installati che avvii compaiono qui.' }
    elseif ($f -eq 'todo') {
        if ($script:ownedLeft -gt 0) { $t = 'Sto leggendo i tuoi giochi Steam'; $sub = "Ancora $($script:ownedLeft) da controllare: compaiono qui un po' alla volta." }
        elseif ($script:cfg.steamLinked -and $script:steamApps.Count) { $t = 'Niente da installare'; $sub = 'Tutti i giochi Steam trovati su questo PC sono già installati.' }
        else { $t = 'Collega Steam per vedere i tuoi giochi'; $sub = 'Apri Steam con il tuo account, poi premi il pulsante.'; $acts = @(, $link) }
    }
    elseif ($script:scanning) { $t = 'Cerco i giochi installati'; $sub = 'Un attimo.' }
    else {
        $t = 'Nessun gioco installato'
        if ($n) { $sub = $(if ($n -eq 1) { 'Hai un gioco Steam da installare.' } else { "Hai $n giochi Steam da installare." }); $acts = @($seeTodo, $add) }
        else { $sub = 'Installane uno da Steam, Epic, GOG, Xbox, EA o Ubisoft, oppure indica tu il file .exe.'; $acts = @($link, $add) }
    }
    $box = New-Object Windows.Controls.StackPanel
    $box.Width = [math]::Max(420, $svLib.ActualWidth - 40); $box.Margin = '0,60,0,0'
    $ic = New-Icon 0xE7FC 34 $script:T.Acl; $ic.HorizontalAlignment = 'Center'; [void]$box.Children.Add($ic)
    $h = New-Text $t 21 '#FFFFFF' 'SemiBold'; $h.FontFamily = $win.Resources['Disp']; $h.HorizontalAlignment = 'Center'; $h.Margin = '0,14,0,6'; [void]$box.Children.Add($h)
    if ($sub) { $x = New-Text $sub 13 '#AFA3C7'; $x.HorizontalAlignment = 'Center'; $x.TextAlignment = 'Center'; $x.TextWrapping = 'Wrap'; [void]$box.Children.Add($x) }
    if ($acts.Count) {
        $row = New-Object Windows.Controls.StackPanel; $row.Orientation = 'Horizontal'; $row.HorizontalAlignment = 'Center'; $row.Margin = '0,18,0,0'
        $k = 0
        foreach ($a in $acts) {
            $b = New-Object Windows.Controls.Button; $b.Style = $win.Resources[$(if ($k) { 'BtnSmall' } else { 'BtnSmallAcc' })]; $b.Height = 40; $b.Content = $a[0]; $b.Margin = '4,0,4,0'
            $b.Add_Click($a[1]); [void]$row.Children.Add($b); $k++
        }
        [void]$box.Children.Add($row)
    }
    [void]$wpGames.Children.Add($box)
}
function Update-LibInfo {
    if ($script:scanning) { Update-ScanLine; return }
    if ($script:cfg.filter -eq 'todo') {
        $n = @($script:Owned).Count
        $lblLibInfo.Text = $(if ($script:libShown -eq $n) { "$n da installare" } else { "$($script:libShown) di $n da installare" }) + $(if ($script:ownedLeft -gt 0) { ", ancora $($script:ownedLeft) da controllare" } else { '' })
        return
    }
    $n = @($script:Library).Count
    $lblLibInfo.Text = $(if ($script:libShown -eq $n) { if ($n -eq 1) { '1 gioco installato' } elseif ($n -eq 0) { '' } else { "$n giochi installati" } } else { "$($script:libShown) di $n giochi installati" })
}
# Barra e icona mentre cerco i giochi: mostrano il negozio che sto leggendo davvero
function Update-ScanLine {
    if (-not $script:scanning) { return }
    $tot = [math]::Max(1, [int]$script:scanProg.Total)
    $scanLine.Visibility = 'Visible'
    $scanBar.Width = [math]::Max(0.0, $scanLine.ActualWidth * [int]$script:scanProg.Done / $tot)
    $lblLibInfo.Text = $(if ($script:scanProg.Store) { "Controllo $(if ($script:scanProg.Store -eq 'Extra') { 'le tue cartelle' } else { $script:scanProg.Store }), $([math]::Min($tot, [int]$script:scanProg.Done + 1)) di $tot" } else { 'Cerco i giochi installati...' })
}
function Set-ScanBusy($on) {
    if ($on) { $icoScan.RenderTransform = New-Object Windows.Media.RotateTransform; Loop-Anim $icoScan.RenderTransform ([Windows.Media.RotateTransform]::AngleProperty) 0 360 900 $false 30 }
    else { $icoScan.RenderTransform = $null; $scanLine.Visibility = 'Collapsed'; $scanBar.Width = 0 }
}
function Set-Chip($b, $on) {
    # colori animati solo quando lo stato cambia davvero
    $st = $(if ($on) { 'on' } else { 'off' })
    if ($b.Uid -eq $st) { return }
    $ms = $(if ($b.Uid) { 220 } else { 0 }); $b.Uid = $st
    $c = $(if ($on) { @(('#33' + $script:T.Acc.Substring(1)), $script:T.Acl, '#FFFFFF') } else { @('#FF12101B', $script:T.Acd, '#AFA3C7') })
    # barra della Libreria: quello scelto e' pieno
    if ($b.Style -eq $win.Resources['LibChip']) { $c = $(if ($on) { @($script:T.Acc, $(if ($script:cfg.theme -eq 'viola') { '#FF8AC8' } else { $script:T.Acl }), $script:T.On) } else { @('#FF0C0A14', ('#80' + $script:T.Acc.Substring(1)), '#E9DDFF') }) }
    $i = 0
    foreach ($p in 'Background', 'BorderBrush', 'Foreground') {
        if (-not $ms -or -not $script:cfg.anim) { $b.$p = Brush $c[$i] }
        else { $br = New-Object Windows.Media.SolidColorBrush $b.$p.Color; $b.$p = $br; Anim-Color $br $c[$i] $ms }
        $i++
    }
}
# Larghezza delle copertine: almeno quella scelta con il cursore, poi quanto basta per riempire la riga senza spazio vuoto a destra (18 = bordi e distanza tra le schede)
function Get-CardWidth {
    $av = $svLib.ActualWidth - 24   # margine a sinistra e barra di scorrimento, contata sempre: così le schede non saltano quando compare
    $min = [int]$script:cfg.coverSize
    if ($av -lt $min + 18) { return $min }
    return [int]([math]::Floor($av / [math]::Floor($av / ($min + 18))) - 18)
}
function Fit-Cards {
    if ($script:cfg.view -eq 'list') { return }
    $w = Get-CardWidth
    foreach ($c in $wpGames.Children) {
        if ($c -isnot [Windows.Controls.Button] -or -not $c.Tag -or $c.Content -isnot [Windows.Controls.StackPanel] -or $c.Content.Width -eq $w) { continue }
        $c.Content.Width = $w; $c.Content.Children[0].Width = $w; $c.Content.Children[0].Height = $w * 1.5
    }
}
function New-GameCard($g, $info) {
    $b = New-Object Windows.Controls.Button
    $b.Style = $win.Resources['CoverCard']
    $sel = ($script:libSel -and $script:libSel.Id -eq $g.Id)
    $b.BorderBrush = Brush $(if ($sel) { $script:T.Acl } else { '#00000000' })
    $sp = New-Object Windows.Controls.StackPanel
    $w = Get-CardWidth
    $sp.Width = $w
    $cg = New-CoverGrid $g $w ($w * 1.5) 14
    if ($script:favs.Contains($g.Id)) {
        $st = New-Icon 0xE735 14 '#FDE68A'; $st.HorizontalAlignment = 'Right'; $st.VerticalAlignment = 'Top'; $st.Margin = '0,8,10,0'
        [void]$cg.Children.Add($st)
    }
    $inst = Is-Installed $g
    if (-not $inst -and $script:cfg.filter -ne 'todo') {   # nel filtro Da installare lo sono tutti: l'etichetta copriva solo i titoli
        $tag = New-Object Windows.Controls.Border
        $tag.CornerRadius = 6; $tag.Padding = '7,2'; $tag.HorizontalAlignment = 'Left'; $tag.VerticalAlignment = 'Top'; $tag.Margin = '8'
        $tag.Background = Brush '#D909060F'; $tag.Child = (New-Text 'da installare' 10 '#E9DDFF' 'SemiBold')
        [void]$cg.Children.Add($tag)
    }
    # informazioni che compaiono piano passando sopra con il mouse
    $ov = New-Object Windows.Controls.Border
    $ov.CornerRadius = '0,0,14,14'; $ov.VerticalAlignment = 'Bottom'; $ov.Padding = '10,26,10,10'; $ov.Opacity = 0; $ov.IsHitTestVisible = $false
    $gb = New-Object Windows.Media.LinearGradientBrush -ArgumentList (ColorOf '#00080611'), (ColorOf '#F2080611'), 90.0
    $gb.GradientStops[1].Offset = 0.55; $ov.Background = $gb
    $op = New-Object Windows.Controls.StackPanel
    $pr = Resolve-GameProfile $g; if ($pr -eq 'global') { $pr = [string]$script:cfg.profile }
    foreach ($x in @($(if ($info.Sessions -eq 1) { '1 sessione' } else { "$($info.Sessions) sessioni" }), ('ultima: ' + (Fmt-Ago $info.Last)), $(if ($inst) { Get-ProfileLabel $pr } else { 'non installato' }))) { $ot = New-Text $x 11 '#F3EEFF'; $ot.TextTrimming = 'CharacterEllipsis'; [void]$op.Children.Add($ot) }
    $ov.Child = $op
    [void]$cg.Children.Add($ov); $cg.Tag = $ov
    [void]$sp.Children.Add($cg)
    $t1 = New-Object Windows.Controls.TextBlock
    $t1.Text = $g.Name; $t1.FontSize = 13; $t1.FontWeight = 'SemiBold'; $t1.TextTrimming = 'CharacterEllipsis'; $t1.Margin = '4,10,4,0'
    [void]$sp.Children.Add($t1)
    $t2 = New-Text ($g.Source) 11 '#AFA3C7'; $t2.Margin = '4,2,4,0'
    [void]$sp.Children.Add($t2)
    $t3 = New-Text $(if ($info.Sec -gt 0) { (Fmt-Hours $info.Sec) + $(if ($info.Last) { ', ' + (Fmt-Ago $info.Last) } else { '' }) } else { 'mai giocato' }) 11 $script:T.Acl
    $t3.Margin = '4,1,4,8'; $t3.TextTrimming = 'CharacterEllipsis'
    [void]$sp.Children.Add($t3)
    $b.Content = $sp
    $b.Tag = $g
    $b.ToolTip = $g.Name
    $b.Add_MouseEnter({ param($s, $e) Anim $s.Content.Children[0].Tag $OpacityDP 1 220 })
    $b.Add_MouseLeave({ param($s, $e) Anim $s.Content.Children[0].Tag $OpacityDP 0 220 })
    $b.Add_Click({ param($s, $e) Open-Detail $s.Tag })
    $b.Add_MouseDoubleClick({ param($s, $e) $e.Handled = $true; if (Is-Installed $s.Tag) { Close-Detail; Open-Launch $s.Tag } })
    return $b
}
function New-GameRow($g, $info) {
    $b = New-Object Windows.Controls.Button
    $b.Style = $win.Resources['Tile']
    $b.Margin = '0,0,0,8'; $b.Padding = '10'
    $b.Width = [math]::Max(680, $svLib.ActualWidth - 30)
    $sel = ($script:libSel -and $script:libSel.Id -eq $g.Id)
    if ($sel) { $b.BorderBrush = Brush $script:T.Acl }
    $gr = New-Object Windows.Controls.Grid
    Add-Cols $gr @('126', '*', '150', '150', 'Auto')
    $th = New-CoverGrid $g 112 52 8
    [void]$gr.Children.Add($th)
    $sp = New-Object Windows.Controls.StackPanel; $sp.VerticalAlignment = 'Center'
    $t1 = New-Text $(if ($script:favs.Contains($g.Id)) { [string][char]0x2605 + '  ' + $g.Name } else { $g.Name }) 14 '#FFFFFF' 'SemiBold'
    $t1.TextTrimming = 'CharacterEllipsis'
    [void]$sp.Children.Add($t1)
    [void]$sp.Children.Add((New-Text $g.Source 12 '#AFA3C7'))
    [void]$gr.Children.Add((Set-Col $sp 1))
    $h = New-Text $(if ($info.Sec -gt 0) { Fmt-Hours $info.Sec } else { 'mai giocato' }) 12 $script:T.Acl; $h.VerticalAlignment = 'Center'
    [void]$gr.Children.Add((Set-Col $h 2))
    $l = New-Text ('ultima: ' + (Fmt-Ago $info.Last)) 12 '#AFA3C7'; $l.VerticalAlignment = 'Center'
    [void]$gr.Children.Add((Set-Col $l 3))
    $pb = New-Object Windows.Controls.Button
    $pb.Style = $win.Resources['BtnSmallAcc']
    $pb.Content = $(if (Is-Installed $g) { 'Avvia' } else { 'Installa' })
    $pb.Tag = $g; $pb.Margin = '0'
    $pb.Add_Click({ param($s, $e) $e.Handled = $true; if (Is-Installed $s.Tag) { Open-Launch $s.Tag } else { Install-Game $s.Tag } })
    [void]$gr.Children.Add((Set-Col $pb 4))
    $b.Content = $gr
    $b.Tag = $g
    $b.Add_Click({ param($s, $e) Open-Detail $s.Tag })
    return $b
}
# L'installazione la fa Steam con la sua finestra: Stellar apre solo la richiesta. A fine scaricamento il gioco entra da solo tra gli installati.
function Install-Game($g) {
    $id = Get-SteamAppId $g
    if ($id) { Open-Uri "steam://install/$id" 'Steam' "https://store.steampowered.com/app/$id"; Write-Event "Chiesta a Steam l'installazione di $($g.Name)" 'act' }
}
function Open-Detail($g) {
    if (-not $g) { return }
    $script:libSel = $g
    foreach ($c in $wpGames.Children) { if ($c -is [Windows.Controls.Button] -and $c.Tag) { $c.BorderBrush = Brush $(if ($c.Tag.Id -eq $g.Id) { $script:T.Acl } elseif ($c.Style -eq $win.Resources['Tile']) { '#1F1A2C' } else { '#00000000' }) } }
    Fill-Detail $g
    $script:detSeq++
    if ($detailLayer.Visibility -ne 'Visible' -or -not $detailLayer.IsHitTestVisible) {
        $detailLayer.IsHitTestVisible = $true
        $detailLayer.Visibility = 'Visible'
        Anim $detailScrim $OpacityDP 1 300 0
        Anim $detailShift $TxDP 0 300 420
    }
}
function Fill-Detail($g) {
    $i = Get-GameInfo $g
    $id = Get-SteamAppId $g
    $lblDName.Text = $g.Name
    $lblDStore.Text = $g.Source
    $inst = Is-Installed $g
    $lblDInst.Text = $(if ($inst) { 'installato' } else { 'da installare' }); $lblDInst.Foreground = Brush $(if ($inst) { '#00D26A' } else { '#FFB547' })
    $dInstBadge.Background = Brush $(if ($inst) { '#1A00D26A' } else { '#1AFFB547' })
    foreach ($x in @($lblDProfile, $wpDProfile, $btnDStart, $btnDPlain, $btnDSelect, $btnDFav, $btnDUninstall)) { $x.Visibility = $(if ($inst) { 'Visible' } else { 'Collapsed' }) }
    $btnDInstall.Visibility = $(if ($inst) { 'Collapsed' } else { 'Visible' })
    $tw = $script:twins[[string]$g.Id]
    $lblDTwin.Text = $(if ($tw) { "Installato anche da $($tw -join ' e '): occupa spazio due volte." } else { '' })
    $lblDTwin.Visibility = $(if ($tw) { 'Visible' } else { 'Collapsed' })
    $lblDDesc.Text = Get-GameDesc $g
    $lblDHours.Text = $(if ($i.Sec -gt 0) { Fmt-Hours $i.Sec } else { '0 h' })
    $lblDLast.Text = Fmt-Ago $i.Last
    $lblDSess.Text = [string]$i.Sessions
    $src = Get-HeroArt $g
    if (-not $src) { $a = Get-CoverArt $g; if ($a) { $src = $a.Src } }
    $bmp = $null; if ($src) { $bmp = Get-Bitmap $src 800 }
    if ($bmp) { $ib = New-Object Windows.Media.ImageBrush -ArgumentList $bmp; $ib.Stretch = 'UniformToFill'; $dImg.Background = $ib } else { $dImg.Background = New-Grad $script:T.Acd '#0E0C17' }
    $wpDProfile.Children.Clear()
    $cur = Resolve-GameProfile $g
    foreach ($p in @(@('global', 'Come la pagina Ottimizzazioni'), @('max', 'Massime'), @('bal', 'Equilibrato'), @('none', 'Nessuna'))) {
        $c = New-Object Windows.Controls.Button
        $c.Style = $win.Resources['Chip']; $c.Content = $p[1]; $c.Tag = @{ G = $g; P = $p[0] }
        Set-Chip $c ($p[0] -eq $cur)
        $c.Add_Click({ param($s, $e)
            $gg = $s.Tag.G
            if ($s.Tag.P -eq 'global') { [void]$script:cfg.gameProfiles.Remove($gg.Id) } else { $script:cfg.gameProfiles[$gg.Id] = $s.Tag.P }
            Save-Soon
            Fill-Detail $gg
            if ($script:selected.Id -eq $gg.Id) { Update-Hero }
            Write-Event ("Profilo di {0}: {1}" -f $gg.Name, (Get-ProfileLabel $s.Tag.P)) 'act'
        })
        [void]$wpDProfile.Children.Add($c)
    }
    $btnDCover.Content = $(if (Get-CustomCover $g) { 'Togli copertina' } else { 'Scegli copertina' })
    $btnDFav.Content = $(if ($script:favs.Contains($g.Id)) { 'Togli dai preferiti' } else { 'Aggiungi ai preferiti' })
    $btnDFolder.Visibility = $(if ($g.Dir) { 'Visible' } else { 'Collapsed' })
    $btnDVerify.Visibility = $(if ($id -and $inst) { 'Visible' } else { 'Collapsed' })
    $btnDStore.Visibility = $(if ($id) { 'Visible' } else { 'Collapsed' })
    $btnDUninstall.Content = $(if ($g.Source -eq 'Manuale') { 'Rimuovi da Stellar' } else { 'Disinstalla' })
    $lblDPath.Text = $(if ($g.Dir) { [string]$g.Dir } elseif ($g.Launch -and $g.Source -eq 'Manuale') { [string]$g.Launch } else { '' })
}
function Close-Detail {
    if ($detailLayer.Visibility -ne 'Visible') { return }
    Anim $detailScrim $OpacityDP 0 200
    Anim $detailShift $TxDP 420 200
    $script:detSeq++; $script:detWait = $script:detSeq; $detailLayer.IsHitTestVisible = $false
    After 210 { if ($script:detWait -eq $script:detSeq) { $detailLayer.Visibility = 'Collapsed' } }
}
function Toggle-Fav($g) {
    if (-not $g) { return }
    if ($script:favs.Contains($g.Id)) { [void]$script:favs.Remove($g.Id); Write-Event "Tolto dai preferiti: $($g.Name)" 'info' }
    else { [void]$script:favs.Add($g.Id); Write-Event "Aggiunto ai preferiti: $($g.Name)" 'ok' }
    $script:cfg.favs = @($script:favs)
    Save-Soon
    if ($script:selected.Id -eq $g.Id) { Update-Hero }
    if ($detailLayer.Visibility -eq 'Visible' -and $script:libSel) { Fill-Detail $script:libSel }
    Render-Recent
    $script:libDirty = $true
    if ($script:page -eq 'Lib') { Render-Library }
}
function Test-Protocol($scheme) { return (Test-Path -LiteralPath ("Registry::HKEY_CLASSES_ROOT\" + $scheme)) }
function Open-Uri($u, $what, $fallback) {
    $scheme = $null
    if ($u -match '^([A-Za-z][A-Za-z0-9.+\-]*):' -and $u -notmatch '^https?:') { $scheme = $Matches[1] }
    if ($scheme -and -not (Test-Protocol $scheme)) {
        if ($fallback) { try { Start-Process $fallback; return } catch {} }
        Toast "$what non è installato" 'Il collegamento non si può aprire su questo PC.' 'warn'
        return
    }
    try { Start-Process $u } catch { if ($fallback) { try { Start-Process $fallback } catch {} } else { Toast "Impossibile aprire $what" '' 'err' } }
}
function Open-GameFolder($g) {
    if ($g -and $g.Dir -and (Test-Path -LiteralPath ([string]$g.Dir))) { Start-Process explorer.exe ('"' + [string]$g.Dir + '"') }
    else { Toast 'Cartella non trovata' 'Il gioco potrebbe essere stato spostato o disinstallato.' 'warn' }
}
function Remove-Manual($g) {
    if (-not $g -or $g.Source -ne 'Manuale') { return }
    Show-Dialog "Rimuovere $($g.Name)?" 'Lo tolgo solo da Stellar: il gioco resta sul PC e le ore giocate restano salvate.' 'Rimuovi' {
        param($gg)
        $script:lib.manual = @(@($script:lib.manual) | Where-Object { $_ -and $_.Id -ne $gg.Id })
        if ($gg.PSObject.Properties['Extra']) { Write-Event 'Il gioco viene da una cartella extra: toglila nelle Impostazioni se non vuoi che torni' 'warn' }
        Save-Library; Rebuild-Library
        if ($script:selected.Id -eq $gg.Id) { Sync-Selection; Select-Game $script:selected $true }
        Close-Detail
        Render-Library; Render-Recent
        Toast 'Gioco rimosso' $gg.Name 'ok' 'ok'
        Write-Event "Gioco rimosso da Stellar: $($gg.Name)" 'info'
    } $g
}
function Uninstall-Game($g) {
    if (-not $g) { return }
    $id = Get-SteamAppId $g
    switch ($g.Source) {
        'Steam'   { Open-Uri "steam://uninstall/$id" 'Steam' }
        'Epic'    { Open-Uri 'com.epicgames.launcher://library' 'Epic Games'; Toast 'Disinstallazione in Epic' 'In Epic Games premi i tre puntini sul gioco, poi Disinstalla.' 'info' }
        'Manuale' { Remove-Manual $g }
        default   { Open-Uri 'ms-settings:appsfeatures' 'Impostazioni'; Toast 'Disinstallazione' 'Cerca il gioco nell''elenco di Windows e premi Disinstalla.' 'info' }
    }
}
function Add-ManualGame {
    $dlg = New-Object Microsoft.Win32.OpenFileDialog
    $dlg.Filter = 'Programmi (*.exe)|*.exe'
    $dlg.Title = "Scegli l'eseguibile del gioco"
    if (-not $dlg.ShowDialog()) { return }
    $name = [IO.Path]::GetFileNameWithoutExtension($dlg.FileName)
    $id = 'manual:' + $dlg.FileName.ToLower()
    if ($name -match $JunkExe) { Toast 'Non sembra un gioco' "$name è un programma di installazione o di servizio. Scegli il file .exe che avvia il gioco." 'warn'; return }
    if (Find-Game $id) { Toast 'Già presente' "$name è già nella libreria." 'info'; return }
    $g = [pscustomobject]@{ Id = $id; Name = $name; Source = 'Manuale'; Launch = $dlg.FileName; Process = $name; Dir = (Split-Path $dlg.FileName); Exe = $dlg.FileName }
    $script:lib.manual = @(@($script:lib.manual) | Where-Object { $_ -and $_.Id -ne $g.Id }) + @($g)
    $script:gone.Remove($id)
    Save-Library; Rebuild-Library
    if (-not (Find-Game $id)) { Toast 'Gioco già presente' 'Questo file appartiene a un gioco già trovato in automatico.' 'info'; return }
    if (-not (Is-Installed $script:selected)) { Select-Game $g } else { Render-Recent }
    if ($launchLayer.Visibility -eq 'Visible') { Render-Launch; Select-Launch $g } else { Render-Library; Open-Detail $g }
    Toast 'Gioco aggiunto' $name 'ok' 'ok'
    Write-Event "Gioco aggiunto a mano: $name" 'ok'
}
# Ricerca in background: rilegge solo i negozi cambiati e ricontrolla che ogni gioco sia ancora sul disco. $force rilegge tutto.
function Start-Scan($force) {
    if ($script:scanning) { if ($force) { $script:scanAgain = $true }; return }
    if ($script:state -ne 'ready' -and -not $force) { return }   # durante il gioco niente lavori sul disco
    $script:scanning = $true; $script:scanTell = [bool]$force; $script:lastScan = Get-Date
    $script:scanProg.Store = ''; $script:scanProg.Done = 0; $script:scanProg.Total = 0
    Set-ScanBusy $true
    if ($script:page -eq 'Lib') { Update-ScanLine }
    $man = @($script:lib.manual | Where-Object { -not $_.PSObject.Properties['Extra'] })
    $old = @($script:lib.scanned) + @($script:lib.manual | Where-Object { $_.PSObject.Properties['Extra'] })
    Start-Bg 'scan' {
        param($extra, $old, $man, $sigs, $force, $SP)
        $r = Invoke-LibraryScan $extra $old $sigs $force $SP
        $r.ManGone = @(@($man) | Where-Object { $_ -and -not (Test-GameInstalled $_ $false) } | ForEach-Object { [string]$_.Id })
        $r
    } @(@($script:cfg.extraDirs), $old, $man, $script:lib.sigs, [bool]$force, $script:scanProg) {
        param($r)
        $script:scanning = $false
        Set-ScanBusy $false
        if ($script:scanAgain) { $script:scanAgain = $false; After 200 { Start-Scan $true } }
        if (-not $r) { Write-Event 'Scansione della libreria non riuscita' 'err'; if ($script:page -eq 'Lib') { Update-LibInfo }; return }
        $was = (@($script:Library | ForEach-Object { $_.Id }) -join '|')
        $script:lib.scanned = @($r.Games | Where-Object { -not $_.PSObject.Properties['Extra'] })
        # i giochi delle cartelle extra entrano tra i manuali (senza doppioni)
        $script:lib.manual = @($script:lib.manual | Where-Object { -not $_.PSObject.Properties['Extra'] }) + @($r.Games | Where-Object { $_.PSObject.Properties['Extra'] })
        $script:lib.sigs = $r.Sigs
        $script:lib.scannedAt = (Get-Date).ToUniversalTime().ToString('o'); $script:lib.scanMs = $r.Ms
        $script:gone = @{}; foreach ($id in @($r.ManGone)) { $script:gone[$id] = $true }
        Rebuild-Library
        $changed = ($was -ne (@($script:Library | ForEach-Object { $_.Id }) -join '|'))
        if ($changed -or @($r.Read).Count) { Save-Library }
        $script:libDirty = ($changed -or @($r.Read).Count -gt 0)
        if ($script:libDirty) {
            Sync-Selection; Update-Hero; Render-Recent; Update-HomeStats
            if ($script:page -eq 'Lib') { Render-Library }
            if ($launchLayer.Visibility -eq 'Visible') { Render-Launch }
        } elseif ($script:page -eq 'Lib') { Update-LibInfo }
        if (@($r.Errors).Count -gt 0) { Write-Event ("Non sono riuscito a leggere: " + (@($r.Errors) -join ', ')) 'warn' }
        $n = @($script:Library).Count
        $txt = $(if ($n -eq 1) { '1 gioco installato' } else { "$n giochi installati" })
        $g = @($r.Gone | Where-Object { $_ })
        if ($g.Count) { Write-Event ("Non più installati, tolti dalla libreria: " + ($g -join ', ')) 'info'; $txt += ", $($g.Count) non più installati" }
        if ($changed -or $script:scanTell) { Write-Event ("Libreria aggiornata: {0}, {1:N1} s" -f $txt, ($r.Ms / 1000)) 'ok' }
        else { Write-Log ("Libreria controllata in {0} ms, riletti: {1}" -f $r.Ms, $(if (@($r.Read).Count) { $r.Read -join ', ' } else { 'nessuno' })) 'info' }
        if ($script:scanTell -and $script:opened) { Toast 'Libreria aggiornata' $txt 'ok' 'ok' }
        if ($changed) { Sync-Owned }
        Ensure-Art
    }
}
# Nomi, descrizioni e immagini dal negozio Steam: solo per i giochi installati che non ne hanno sul PC, e se un tentativo
# non trova niente riprovo dopo due settimane, non a ogni avvio
# Copertine verticali mancanti: senza, la libreria mostra una striscia orizzontale su fondo sfocato
function Ensure-Portraits {
    if ((Test-Job 'portraits') -or $script:state -ne 'ready') { return }
    $ids = New-Object System.Collections.Generic.List[string]
    foreach ($g in @($script:selected) + @($script:Library) + @($script:Owned)) {
        $id = Get-SteamAppId $g
        if (-not $id -or $ids.Contains($id) -or $script:portTried.ContainsKey($id)) { continue }
        $a = Get-CoverArt $g
        if ($a -and $a.Kind -eq 'portrait') { continue }
        $d = $script:details[$id]
        if ($d -and $d.port) { $at = Parse-Date $d.port; if ($at -and ((Get-Date) - $at).TotalDays -lt 14) { continue } }
        $ids.Add($id)
        if ($ids.Count -ge 50) { break }
    }
    if ($ids.Count -eq 0) { return }
    foreach ($id in $ids) { $script:portTried[$id] = $true }   # una prova sola per ogni apertura
    Start-Bg 'portraits' { param($ids, $dir) Get-SteamPortraits $ids $dir } @(([string[]]$ids.ToArray()), $ImgCacheDir) {
        param($r)
        if (-not $r -or $r.Offline) { return }
        $now = (Get-Date).ToUniversalTime().ToString('o'); $n = 0
        foreach ($id in @($r.Done)) { if ($script:details.ContainsKey($id)) { $script:details[$id].port = $now; $n++ } }
        if ($n) { [void](Write-Json $NamesFile $script:details 3) }
        if ($r.Saved) {
            Render-Recent; $script:libDirty = $true
            if ($script:page -eq 'Lib') { Render-Library }
        }
        Ensure-Portraits
    }
}
function Ensure-Art {
    Ensure-Portraits
    if ((Test-Job 'art') -or $script:state -ne 'ready') { return }
    $ids = New-Object System.Collections.Generic.List[string]
    foreach ($g in @($script:selected) + @($script:Library)) {
        $id = Get-SteamAppId $g
        if (-not $id -or $ids.Contains($id)) { continue }
        $d = $script:details[$id]
        if ($d -and (Get-CoverArt $g) -and (Get-HeroArt $g)) { continue }
        if ($d -and $d.at) { $at = Parse-Date $d.at; if ($at -and ((Get-Date) - $at).TotalDays -lt 14) { continue } }
        $ids.Add($id)
    }
    # poi le copertine mancanti dei giochi da installare, quando i nomi sono finiti
    $light = New-Object System.Collections.Generic.List[string]
    if ($script:ownedLeft -eq 0) {
        foreach ($g in @($script:Owned)) {
            $id = Get-SteamAppId $g
            if (-not $id -or (Get-CoverArt $g)) { continue }
            $d = $script:details[$id]
            if ($d -and $d.img) { $at = Parse-Date $d.img; if ($at -and ((Get-Date) - $at).TotalDays -lt 14) { continue } }
            $ids.Add($id); $light.Add($id)
        }
    }
    if ($ids.Count -eq 0) { return }
    $script:artMore = ($ids.Count -gt 20)
    Start-Bg 'art' { param($ids, $dir, $light) Get-SteamDetailsBatch $ids $dir 20 $light } @(([string[]]$ids.ToArray()), $ImgCacheDir, ([string[]]$light.ToArray())) {
        param($r)
        if (-not $r) { return }
        foreach ($k in @($r.Details.Keys)) { $r.Details[$k].img = $r.Details[$k].at }
        if ($script:artMore -and -not $r.Offline) { After 60000 { Ensure-Art } }
        $n = 0
        foreach ($k in @($r.Details.Keys)) { $script:details[$k] = $r.Details[$k]; $n++ }
        if ($n -gt 0) {
            [void](Write-Json $NamesFile $script:details 3)
            $script:heroKey = ''
            Update-Hero; Render-Recent
            $script:libDirty = $true
            if ($script:page -eq 'Lib') { Render-Library }
        }
    }
}
# Copertina scelta dall'utente: ne salvo una copia piccola nella cartella dei dati
function Pick-Cover($g) {
    if (-not $g) { return }
    $old = Get-CustomCover $g
    if ($old) { [void]$script:cfg.covers.Remove([string]$g.Id); Remove-Item -LiteralPath $old -Force -ErrorAction SilentlyContinue }
    else {
        $dlg = New-Object Microsoft.Win32.OpenFileDialog
        $dlg.Filter = 'Immagini (*.jpg;*.jpeg;*.png;*.bmp)|*.jpg;*.jpeg;*.png;*.bmp'; $dlg.Title = "Copertina per $($g.Name)"
        if (-not $dlg.ShowDialog()) { return }
        try { Save-Cover $g $dlg.FileName } catch { Toast 'Immagine non valida' 'Scegli un file JPG o PNG.' 'err' 'err'; Write-Log "Copertina non salvata: $_" 'warn'; return }
    }
    Save-Config
    $script:heroKey = ''; Update-Hero; Render-Recent; Render-Library
    if ($detailLayer.Visibility -eq 'Visible') { Fill-Detail $g }
}
function Save-Cover($g, $file) {
    if (-not $g -or -not $g.Id) { return }
    $bi = New-Object Windows.Media.Imaging.BitmapImage
    $bi.BeginInit(); $bi.UriSource = New-Object Uri $file; $bi.CacheOption = 'OnLoad'; $bi.DecodePixelWidth = 900; $bi.EndInit()
    [void](New-Item -ItemType Directory -Force -Path $CoversDir)
    $name = [guid]::NewGuid().ToString('N') + $(if ($bi.PixelHeight -gt $bi.PixelWidth) { '_v.jpg' } else { '_o.jpg' })
    $enc = New-Object Windows.Media.Imaging.JpegBitmapEncoder; $enc.QualityLevel = 88
    $enc.Frames.Add([Windows.Media.Imaging.BitmapFrame]::Create($bi))
    $fs = [IO.File]::Create((Join-Path $CoversDir $name)); try { $enc.Save($fs) } finally { $fs.Dispose() }
    $script:cfg.covers[[string]$g.Id] = $name
}
function Connect-Steam {
    if (-not (Get-SteamRoot)) { Toast 'Steam non è installato' 'Apro la pagina per scaricarlo.' 'warn'; Start-Process 'https://store.steampowered.com/about/'; return }
    $u = Get-SteamUser
    if (-not $u) { Toast 'Accedi a Steam' 'Entra nel tuo account nella finestra di Steam, poi torna in Collega negozi e premi il pulsante di Steam.' 'info'; Open-Uri 'steam://open/main' 'Steam'; return }
    $script:cfg.steamLinked = $true
    $script:cfg.steamName = $(if ($u.Name) { $u.Name } else { $u.Id })
    Save-Config; Update-Online
    Start-Scan $true
    $script:ownedTell = $true
    Load-SteamData
    Toast 'Steam collegato' ("Account {0}: leggo ore, copertine e giochi, anche quelli da installare. Può volerci qualche minuto." -f $script:cfg.steamName) 'ok' 'ok'
}
# Finestra "Collega negozi": dice cosa c'è sul PC e cosa legge Stellar, senza promettere collegamenti che non esistono
function Show-Stores {
    Show-Dialog 'Collega negozi' "I giochi installati compaiono da soli, da qualsiasi negozio. Con Steam puoi vedere anche le ore e i giochi da installare." 'Cerca di nuovo i giochi' { Start-Scan $true } $null 'Chiudi'
    $script:storeRows = @{}
    foreach ($a in (Get-StoreApps)) {
        $n = @($script:Library | Where-Object { $_.Source -eq $a.Name }).Count
        $linked = ($a.Name -eq 'Steam' -and $a.Installed -and $script:cfg.steamLinked)
        $found = $(if ($n -eq 1) { '1 gioco installato' } else { "$n giochi installati" })
        $sub = $(if (-not $a.Installed) { if ($n) { "Programma non trovato, $found" } else { 'Non presente su questo PC' } }
                 elseif ($linked) { "Collegato, $found, $(@($script:Owned).Count) da installare" }
                 elseif ($a.Name -eq 'Steam') { "Da collegare, $found" }
                 else { "Presente, $found" })
        $box = New-Object Windows.Controls.Border
        $box.CornerRadius = 12; $box.Background = Brush '#12101B'; $box.BorderBrush = Brush '#1F1A2C'; $box.BorderThickness = 1; $box.Padding = '14,9'; $box.Margin = '0,0,0,8'
        $gr = New-Object Windows.Controls.Grid; Add-Cols $gr @('22', '*', 'Auto')
        $dot = New-Object Windows.Shapes.Ellipse; $dot.Width = 9; $dot.Height = 9; $dot.HorizontalAlignment = 'Left'; $dot.VerticalAlignment = 'Center'
        $dot.Fill = Brush $(if (-not $a.Installed) { '#4A4260' } elseif ($a.Name -eq 'Steam' -and -not $linked) { '#FFB547' } else { '#00D26A' })
        [void]$gr.Children.Add($dot)
        $sp = New-Object Windows.Controls.StackPanel; $sp.VerticalAlignment = 'Center'
        [void]$sp.Children.Add((New-Text $a.Full 14 '#FFFFFF' 'SemiBold'))
        $ts = New-Text $sub 12 '#AFA3C7'; $ts.TextWrapping = 'Wrap'; [void]$sp.Children.Add($ts)
        [void]$gr.Children.Add((Set-Col $sp 1))
        $b = New-Object Windows.Controls.Button; $b.Tag = $a; $b.Margin = '10,0,0,0'; $b.MinWidth = 92; $b.VerticalAlignment = 'Center'
        $b.Style = $win.Resources[$(if ($a.Name -eq 'Steam' -and $a.Installed -and -not $linked) { 'BtnSmallAcc' } else { 'BtnSmall' })]
        $b.Margin = '10,0,0,0'
        $b.Content = $(if (-not $a.Installed) { 'Scarica' } elseif ($linked) { 'Aggiorna' } elseif ($a.Name -eq 'Steam') { 'Collega' } else { 'Apri' })
        $b.ToolTip = $(if (-not $a.Installed) { "Apre il sito ufficiale di $($a.Full)" } elseif ($a.Name -eq 'Steam') { 'Legge ore, copertine e giochi del tuo account Steam' } else { "Apre $($a.Full)" })
        $b.Add_Click({ param($s, $e) Open-Store $s.Tag })
        [void]$gr.Children.Add((Set-Col $b 2))
        $box.Child = $gr; [void]$dlgBody.Children.Add($box)
        $script:storeRows[$a.Name] = @{ Text = $sub; Button = $b }
    }
}
function Open-Store($a) {
    Close-Dialog
    if ($a.Installed -and $a.Name -eq 'Steam') { Connect-Steam; return }
    try { Start-Process $(if (-not $a.Installed) { $a.Url } elseif ($a.Exe) { $a.Exe } else { $a.Uri }) }
    catch { Toast "Impossibile aprire $($a.Full)" '' 'err'; Write-Log "Negozio $($a.Name) non aperto: $_" 'warn' }
}
function Load-SteamData {
    Start-Bg 'steamlocal' { @{ Apps = (Read-SteamLocal); Art = (Get-SteamArtIndex) } } @() {
        param($r)
        if (-not $r) { return }
        $script:steamApps = $r.Apps; $script:artIndex = $r.Art
        $script:heroKey = ''
        Update-Hero; Render-Recent; Update-HomeStats
        $script:libDirty = $true
        if ($script:page -eq 'Lib') { Render-Library }
        Sync-Owned
        Ensure-Art
    }
}
# Aggiorna i giochi acquistati ma non installati. I nomi arrivano dal negozio Steam, pochi alla volta, da soli.
function Sync-Owned {
    if (-not $script:cfg.steamLinked) { return }
    $o = Get-OwnedList $script:steamApps $script:details $script:lib.scanned
    $old = (@($script:lib.owned | ForEach-Object { "$($_.Id) $($_.Name)" }) -join '|')
    $script:ownedLeft = @($o.Todo).Count
    # Steam chiuso o dati non leggibili: tengo l'elenco che avevo
    if ($script:steamApps.Count -gt 0 -and $old -ne (@($o.List | ForEach-Object { "$($_.Id) $($_.Name)" }) -join '|')) {
        $script:lib.owned = @($o.List)
        Save-Library; Rebuild-Library
        if ($script:page -eq 'Lib' -and ($script:cfg.filter -eq 'todo' -or @($script:Library).Count -eq 0)) { Render-Library }
    }
    if ($script:ownedLeft -eq 0) {
        if ($script:ownedTell) {
            $script:ownedTell = $false
            $n = @($script:Owned).Count
            if ($n) { Toast 'Giochi Steam pronti' $(if ($n -eq 1) { 'Un gioco del tuo account è da installare.' } else { "$n giochi del tuo account sono da installare." }) 'ok' 'ok' }
            elseif (@($script:lib.scanned | Where-Object { $_.Source -eq 'Steam' }).Count -eq 0) { Toast 'Nessun gioco Steam trovato' 'Apri la Libreria dentro Steam, scorri tutti i giochi, poi torna in Collega negozi e premi il pulsante di Steam.' 'warn' }
            Write-Event "Giochi Steam da installare: $n" 'ok'
        }
        return
    }
    if ((Test-Job 'owned') -or $script:ownedWait) { return }
    if ($script:state -ne 'ready') { $script:ownedWait = $true; After 75000 { $script:ownedWait = $false; Sync-Owned }; return }   # durante il gioco niente richieste
    if ($script:page -eq 'Lib') { Update-LibInfo }
    Start-Bg 'owned' { param($ids) Get-SteamDetailsBatch $ids $null 40 } @(, [string[]]$o.Todo) {
        param($r)
        if (-not $r) { return }
        foreach ($k in @($r.Details.Keys)) { $script:details[$k] = $r.Details[$k] }
        if ($r.Details.Count) { [void](Write-Json $NamesFile $script:details 3) }
        # Steam accetta circa 200 richieste ogni 5 minuti: tra un gruppo e l'altro aspetto
        $script:ownedWait = $true
        if ($r.Offline) { Write-Log 'Il negozio Steam non risponde: riprovo tra 5 minuti' 'warn' }
        After $(if ($r.Offline) { 300000 } else { 75000 }) { $script:ownedWait = $false; Sync-Owned }
        Sync-Owned
        if ($script:page -eq 'Lib') { Update-LibInfo }
        Ensure-Art
    }
}
function Show-GamePicker {
    Show-Dialog 'Cambia gioco' 'Scegli il gioco da mettere in evidenza nella Home.' '-' $null $null 'Chiudi'
    $tb = New-Object Windows.Controls.TextBox
    $tb.Style = $win.Resources['Input']; $tb.Margin = '0,0,0,10'; $tb.ToolTip = 'Cerca'
    $list = New-Object Windows.Controls.StackPanel
    [void]$dlgBody.Children.Add($tb); [void]$dlgBody.Children.Add($list)
    $script:pickList = $list
    $fill = {
        param($q)
        $script:pickList.Children.Clear()
        $n = 0
        foreach ($g in @($script:Library | Sort-Object Name)) {
            if ($q -and $g.Name.IndexOf($q, [StringComparison]::OrdinalIgnoreCase) -lt 0) { continue }
            if ($n -ge 60) { break }; $n++
            $b = New-Object Windows.Controls.Button
            $b.Style = $win.Resources['Tile']; $b.Padding = '8'; $b.Margin = '0,0,0,6'; $b.Tag = $g
            $gr = New-Object Windows.Controls.Grid
            Add-Cols $gr @('80', '*')
            [void]$gr.Children.Add((New-CoverGrid $g 70 34 6))
            $sp = New-Object Windows.Controls.StackPanel; $sp.VerticalAlignment = 'Center'
            [void]$sp.Children.Add((New-Text $g.Name 13 '#FFFFFF' 'SemiBold'))
            [void]$sp.Children.Add((New-Text $g.Source 11 '#AFA3C7'))
            [void]$gr.Children.Add((Set-Col $sp 1))
            $b.Content = $gr
            $b.Add_Click({ param($s, $e) Close-Dialog; Select-Game $s.Tag; Show-Page 'Home' })
            [void]$script:pickList.Children.Add($b)
        }
    }
    $script:pickFill = $fill
    & $fill ''
    $tb.Add_TextChanged({ param($s, $e) & $script:pickFill $s.Text.Trim() })
    $tb.Focus() | Out-Null
}

# ---------------------------------------------------------------- FINESTRA "AVVIA GIOCO"
# Prima si sceglie il gioco, poi il modo: fino ad allora non parte niente.
function Open-Launch($g) {
    if ($script:state -ne 'ready') { Toast 'Un gioco è già in corso' 'Aspetta che finisca prima di avviarne un altro.' 'info'; return }
    $script:launchSeq++; $script:launchSel = $null
    $txtLaunchSearch.Text = ''
    $launchHint.Visibility = 'Visible'; $launchInfo.Visibility = 'Collapsed'
    $script:launchEnter = $true
    Render-Launch
    $launchLayer.Visibility = 'Visible'; $launchLayer.IsHitTestVisible = $true
    Anim $launchScrim $OpacityDP 1 220 0
    Anim $launchCard $OpacityDP 1 240 0
    Anim $launchCardY $TyDP 0 320 26
    if ($g -and (Is-Installed $g)) { Select-Launch $g }
    Update-Motion
    # chi ha disinstallato un gioco da poco non deve trovarlo qui
    if (((Get-Date) - $script:lastScan).TotalSeconds -gt 30) { Start-Scan $false }
    [void]$txtLaunchSearch.Focus()
}
function Close-Launch {
    if ($launchLayer.Visibility -ne 'Visible') { return }
    $script:launchSeq++; $script:launchWait = $script:launchSeq
    $launchLayer.IsHitTestVisible = $false
    Anim $launchScrim $OpacityDP 0 180; Anim $launchCard $OpacityDP 0 160; Anim $launchCardY $TyDP 18 180
    After $(if ($script:cfg.anim) { 190 } else { 1 }) { if ($script:launchWait -eq $script:launchSeq) { $launchLayer.Visibility = 'Collapsed'; $wpLaunch.Children.Clear(); $lImg.Background = $null; Update-Motion } }
}
function Render-Launch {
    $wpLaunch.Children.Clear()
    $q = $txtLaunchSearch.Text.Trim()
    $lblLaunchHint.Visibility = $(if ($txtLaunchSearch.Text) { 'Collapsed' } else { 'Visible' })
    # prima i giocati di recente, poi gli altri in ordine alfabetico
    $items = @($script:Library | Where-Object { -not $q -or $_.Name.IndexOf($q, [StringComparison]::OrdinalIgnoreCase) -ge 0 } | ForEach-Object { New-LibItem $_ } |
               Sort-Object @{ Expression = 'Last'; Descending = $true }, @{ Expression = 'Name'; Descending = $false })
    $n = @($script:Library).Count
    $lblLaunchCount.Text = $(if ($n -eq 0) { '' } elseif ($q) { "$($items.Count) di $n giochi installati" } elseif ($n -eq 1) { '1 gioco installato' } else { "$n giochi installati, prima quelli giocati di recente" })
    $k = 0
    foreach ($it in $items) {
        $c = New-LaunchCard $it.G $it.Info
        if ($script:launchEnter) { Enter-Stagger $c $k }
        [void]$wpLaunch.Children.Add($c); $k++
    }
    $script:launchEnter = $false
    $launchEmpty.Visibility = $(if ($items.Count) { 'Collapsed' } else { 'Visible' })
    if (-not $items.Count) {
        $wpLaunchEmpty.Visibility = $(if ($q) { 'Collapsed' } else { 'Visible' })
        $lblLaunchEmpty.Text = $(if ($q) { "Nessun gioco installato si chiama ""$q""" } else { 'Nessun gioco installato trovato' })
        $lblLaunchEmptySub.Text = $(if ($q) { 'Prova con una parte del nome.' } else { 'Installa un gioco da Steam, Epic, GOG, Xbox, EA o Ubisoft, oppure indica tu il file .exe.' })
    }
    # il gioco scelto è stato disinstallato nel frattempo
    if ($script:launchSel -and -not (Find-Game $script:launchSel.Id)) { $script:launchSel = $null; $launchInfo.Visibility = 'Collapsed'; $launchHint.Visibility = 'Visible' }
}
function New-LaunchCard($g, $info) {
    $b = New-Object Windows.Controls.Button
    $b.Style = $win.Resources['CoverCard']; $b.Margin = '0,0,14,16'; $b.Tag = $g; $b.ToolTip = $g.Name
    $b.BorderBrush = Brush $(if ($script:launchSel -and $script:launchSel.Id -eq $g.Id) { $script:T.Acl } else { '#00000000' })
    $sp = New-Object Windows.Controls.StackPanel; $sp.Width = 158
    [void]$sp.Children.Add((New-CoverGrid $g 158 237 14))
    $gr = New-Object Windows.Controls.Grid; $gr.Margin = '4,9,4,8'; Add-Cols $gr @('Auto', '*')
    $ic = Get-ExeIcon (Get-GameExe $g)
    if ($ic) { $im = New-Object Windows.Controls.Image; $im.Source = $ic; $im.Width = 18; $im.Height = 18; $im.Margin = '0,0,7,0'; [void]$gr.Children.Add($im) }
    $t = New-Text $g.Name 12 $null 'SemiBold'; $t.TextTrimming = 'CharacterEllipsis'; $t.VerticalAlignment = 'Center'
    [void]$gr.Children.Add((Set-Col $t 1))
    [void]$sp.Children.Add($gr)
    $b.Content = $sp
    $b.Add_Click({ param($s, $e) Select-Launch $s.Tag })
    return $b
}
function Select-Launch($g) {
    $script:launchSel = $g
    foreach ($c in $wpLaunch.Children) { $c.BorderBrush = Brush $(if ($c.Tag.Id -eq $g.Id) { $script:T.Acl } else { '#00000000' }) }
    $lName.Text = $g.Name
    $lSource.Text = $(if ($g.Source -eq 'Manuale') { 'aggiunto a mano' } else { $g.Source })
    $lIcon.Source = Get-ExeIcon (Get-GameExe $g); $lIcon.Visibility = $(if ($lIcon.Source) { 'Visible' } else { 'Collapsed' })
    $i = Get-GameInfo $g
    $lHours.Text = Fmt-Hours $i.Sec; $lLast.Text = Fmt-Ago $i.Last; $lSess.Text = [string]$i.Sessions
    $src = Get-HeroArt $g; if (-not $src) { $a = Get-CoverArt $g; if ($a) { $src = $a.Src } }
    $bmp = $null; if ($src) { $bmp = Get-Bitmap $src 420 }
    if ($bmp) { $ib = New-Object Windows.Media.ImageBrush -ArgumentList $bmp; $ib.Stretch = 'UniformToFill'; $lImg.Background = $ib } else { $lImg.Background = New-Grad $script:T.Acd '#0E0C17' }
    # cosa farà davvero l'avvio ottimizzato: solo le voci accese dall'utente
    $spLaunchOpts.Children.Clear()
    $prof = Resolve-GameProfile $g
    $o = Get-ProfileOptions $prof $script:cfg.opt
    $rows = @($OptRows | Where-Object { $_[0] -ne 'reopen' -and $o[$_[0]] })
    if ($prof -eq 'global') { $prof = [string]$script:cfg.profile }
    $lOptHead.Text = $(if ($rows.Count) { "Avvio ottimizzato: $(Get-ProfileLabel $prof)" } else { 'Nessuna ottimizzazione accesa' })
    foreach ($r in $rows) {
        $gr = New-Object Windows.Controls.Grid; $gr.Margin = '0,3,0,0'; Add-Cols $gr @('20', '*'); $gr.ToolTip = $r[2]
        [void]$gr.Children.Add((New-Icon 0xE73E 11 $script:T.Acl))
        $t = New-Text $r[1] 12 '#C9BEDF'; $t.TextTrimming = 'CharacterEllipsis'
        [void]$gr.Children.Add((Set-Col $t 1)); [void]$spLaunchOpts.Children.Add($gr)
    }
    $btnLOpt.IsEnabled = ($rows.Count -gt 0)
    $launchHint.Visibility = 'Collapsed'; $launchInfo.Visibility = 'Visible'
    Anim $launchInfo $OpacityDP 1 240 0
    Anim $launchInfoY $TyDP 0 280 14
}
function Start-FromLaunch($optimize) {
    $g = $script:launchSel
    if (-not $g) { return }
    Close-Launch
    Start-Game $g $optimize
}

# ---------------------------------------------------------------- AVVIO DEI GIOCHI
function Find-GameProcess($g) {
    if ($g.Process) {
        $p = Get-Process -Name $g.Process -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($p) { return $p }
    }
    if ($g.Dir) {
        $d = ([string]$g.Dir).TrimEnd('\') + '\'
        foreach ($p in (Get-Process -ErrorAction SilentlyContinue)) {
            try { if ($p.Path -and $p.Path.StartsWith($d, [StringComparison]::OrdinalIgnoreCase)) { return $p } } catch {}
        }
    }
    return $null
}
# Controlli prima dell'avvio: il gioco esiste e il percorso è giusto
function Test-GameReady($g) {
    if (-not (Test-GameInstalled $g $true)) { Start-Scan $true; return "$($g.Name) non risulta più installato. Aggiorno la libreria." }
    $l = [string]$g.Launch
    switch ($g.Source) {
        'Steam' {
            if (-not (Get-SteamRoot)) { return 'Steam non è installato su questo PC.' }
            if ($g.Dir -and -not (Test-Path -LiteralPath ([string]$g.Dir))) { return "La cartella del gioco non esiste più: $($g.Dir). Premi Aggiorna in Libreria." }
        }
        'Epic' {
            if (-not (Test-Protocol 'com.epicgames.launcher')) { return 'Epic Games Launcher non è installato.' }
            if ($g.Dir -and -not (Test-Path -LiteralPath ([string]$g.Dir))) { return "La cartella del gioco non esiste più: $($g.Dir)." }
        }
        'Ubisoft' { if (-not (Test-Protocol 'uplay')) { return 'Ubisoft Connect non è installato.' } }
        'Xbox' { if ($g.Dir -and -not (Test-Path -LiteralPath ([string]$g.Dir))) { return 'Il gioco Xbox non risulta più installato.' } }
        default { if ($l -and $l -notmatch '^[A-Za-z][A-Za-z0-9.+\-]*:' -and -not (Test-Path -LiteralPath $l)) { return "File del gioco non trovato: $l" } }
    }
    return $null
}
function Invoke-GameLaunch($g) {
    try {
        $l = [string]$g.Launch
        if ($l -match '^[A-Za-z][A-Za-z0-9.+\-]*://' -or $l -like 'shell:*') { Start-Process $l }
        else { Start-Process -FilePath $l -WorkingDirectory (Split-Path $l) }
        return $true
    } catch { Write-Event "Avvio non riuscito: $_" 'err'; return $false }
}
function Set-LaunchProgress($pct, $text) {
    if ($lblLaunchStep.Text -eq $text -and $script:launchPct -eq $pct) { return }
    $lblLaunchStep.Text = $text; $script:launchPct = $pct
    $w = 470 * $pct / 100.0
    Anim $launchBar ([Windows.FrameworkElement]::WidthProperty) $w 400
}
# La barra segue i passi veri: ogni ottimizzazione finita, l'apertura del gioco e il suo riconoscimento
function Update-LaunchBar($extra) {
    $tot = [int]$script:optProg.Total + 2
    $done = [math]::Min($tot, [int]$script:optProg.Done + [int]$extra)
    if ($script:state -eq 'launch' -and -not $extra) {
        if ($script:optProg.Text -and $script:optProg.Total -gt 0) { Set-LaunchProgress (100.0 * $done / $tot) ("{0} (passo {1} di {2})" -f $script:optProg.Text, [math]::Min($tot, $done + 1), $tot) }
        return
    }
    return (100.0 * $done / $tot)
}
function Show-LaunchOverlay($g) {
    $lblLaunchTitle.Text = "Avvio di $($g.Name)"
    $spLaunchLog.Children.Clear()
    $launchBar.BeginAnimation([Windows.FrameworkElement]::WidthProperty, $null); $launchBar.Width = 0
    $launchOv.Visibility = 'Visible'
    Anim $launchOv $OpacityDP 1 250 0
    Loop-Anim $launchShineX $TxDP -80 470 1400 $false 30
}
function Hide-LaunchOverlay {
    $launchShineX.BeginAnimation($TxDP, $null)
    $launchOv.Visibility = 'Collapsed'
}
function Start-Game($g, $optimize) {
    if (-not $g) { return }
    if ($script:state -eq 'wait' -and $script:cur -and $g.Id -eq $script:cur.Id) { Finish-Game 'Avvio annullato.'; return }
    if ($script:state -ne 'ready') { Toast 'Un gioco è già in corso' 'Aspetta che finisca prima di avviarne un altro.' 'info'; return }
    if (-not (Is-Installed $g)) { return }
    $err = Test-GameReady $g
    if ($err) { Write-Event $err 'err'; return }
    if (Test-Job 'turbo') { Toast 'Un attimo' 'Sto finendo di attivare le prestazioni elevate, riprova tra qualche secondo.' 'info'; return }
    Stop-Turbo $true
    $script:EN.Lowered.Clear()
    if ($script:selected.Id -ne $g.Id) { Select-Game $g }
    $script:cur = $g
    $prof = Resolve-GameProfile $g
    if (-not $optimize) { $prof = 'none' }
    $script:curProfile = $prof
    $script:curOpts = Get-ProfileOptions $prof $script:cfg.opt
    $script:optimized = ($prof -ne 'none') -and (@($script:curOpts.Values | Where-Object { $_ }).Count -gt 0)
    $script:prioDone = $false
    $script:cfg.usage.launches = [int]$script:cfg.usage.launches + 1; Save-Soon
    Close-Detail
    Show-Page 'Home'
    $script:optProg.Done = 0; $script:optProg.Total = 0; $script:optProg.Text = ''; $script:launchPct = -1
    Set-State 'launch'
    Show-LaunchOverlay $g
    if ($script:optimized) {
        Set-LaunchProgress 0 ("Preparo il PC: " + (Get-ProfileLabel $prof))
        Write-Event ("Ottimizzazione avviata per {0} ({1})" -f $g.Name, (Get-ProfileLabel $prof)) 'act'
        $script:optT0 = Get-Date
        Start-Bg 'optimize' {
            param($o, $progs, $gp, $pp, $prot, $OP)
            Invoke-Optimize $o $progs $gp $pp $prot $OP
        } @($script:curOpts, @($script:cfg.programs), [string]$g.Process, [string]$script:cfg.perfPlan, $Protected, $script:optProg) { param($r) Continue-Launch $r }
    } else {
        Write-Event "Avvio senza ottimizzazioni: $($g.Name)" 'info'
        Continue-Launch $null
    }
}
function Continue-Launch($r) {
    $g = $script:cur
    if (-not $g) { return }
    if ($r) {
        $script:restore = $r
        Save-RestoreState @{ restore = $r }
        if ($r.perfPlan -and $r.perfPlan -ne $script:cfg.perfPlan) { $script:cfg.perfPlan = $r.perfPlan; Save-Soon }
        $secs = ((Get-Date) - $script:optT0).TotalSeconds
        $lvl = $(if ($r.failed -gt 0) { 'warn' } else { 'ok' })
        Write-Event ("Ottimizzazione completata in {0:N1} s: {1} operazioni riuscite, {2} non riuscite" -f $secs, $r.done, $r.failed) $lvl
    }
    $script:optProg.Done = $script:optProg.Total; $script:optProg.Text = ''
    Set-LaunchProgress (Update-LaunchBar 0.0001) 'Apro il gioco'
    if (-not (Invoke-GameLaunch $g)) { Finish-Game 'Il gioco non si è avviato.'; return }
    Write-Event "Gioco avviato: $($g.Name)" 'act'
    $script:t0 = Get-Date
    Set-State 'wait'
    Set-LaunchProgress (Update-LaunchBar 1) 'Aspetto che il gioco si apra'
    $gameTimer.Interval = [TimeSpan]::FromSeconds(2)
    $gameTimer.Start()
}
function Enter-Game($p) {
    $g = $script:cur
    $script:curPid = $p.Id
    $script:sessionStart = Get-Date
    $script:t0 = Get-Date
    $script:lastCheckpoint = Get-Date
    $script:stats.last[$g.Id] = (Get-Date).ToUniversalTime().ToString('o'); Save-Stats   # solo se il gioco si è aperto davvero
    Set-LaunchProgress 100 'Gioco avviato, buon divertimento'
    Write-Event "Gioco rilevato: $($p.ProcessName)" 'ok'
    Save-GameState $p.ProcessName
    Set-State 'game'
    Toast "In gioco: $($g.Name)" $(if ($script:optimized) { 'Stellar passa in modalità leggera e ripristina tutto quando chiudi il gioco.' } else { 'Le ore di gioco vengono registrate.' }) 'ok' 'game'
    $gameTimer.Interval = [TimeSpan]::FromSeconds(4)
    After 1400 { Hide-LaunchOverlay }
    # modalità leggera: niente grafici, LED fermo, priorità bassa per Stellar, memoria restituita a Windows
    try { [Diagnostics.Process]::GetCurrentProcess().PriorityClass = 'BelowNormal' } catch {}
    After 2500 { if ($script:state -eq 'game') { Free-Memory $true } }
    if ($script:cfg.minimizeOnGame) { After 1600 { $win.WindowState = 'Minimized' } }
    if ($script:fps -eq $null -and $script:cfg.presentMon -and (Find-PresentMon $script:cfg.presentMon) -and $script:cfg.fpsAuto) { Start-Fps }
}
$gameTimer = New-Object Windows.Threading.DispatcherTimer
$gameTimer.Add_Tick({
    $g = $script:cur
    if (-not $g) { $gameTimer.Stop(); return }
    switch ($script:state) {
        'wait' {
            $p = Find-GameProcess $g
            if ($p) { Enter-Game $p }
            elseif (((Get-Date) - $script:t0).TotalMinutes -gt 5) { Finish-Game 'Gioco non rilevato dopo 5 minuti: impostazioni ripristinate.' }
        }
        'game' {
            $p = Get-Process -Id $script:curPid -ErrorAction SilentlyContinue
            if (-not $p) {
                # alcuni giochi passano da un launcher al gioco vero: controllo prima di chiudere la sessione
                $np = Find-GameProcess $g
                if ($np) { $script:curPid = $np.Id; $script:EN.GamePid = $np.Id; Write-Log "Processo del gioco cambiato: $($np.ProcessName)" 'info' }
                else { Finish-Game 'Gioco chiuso.' }
                return
            }
            if (-not $script:prioDone -and $script:optimized -and $script:curOpts.gameprio -and ((Get-Date) - $script:t0).TotalSeconds -gt 20) {
                $script:prioDone = $true
                try { $p.PriorityClass = 'High'; $p.Refresh(); if ($p.PriorityClass -eq 'High') { Write-Event 'Priorità CPU del gioco impostata su alta' 'ok' } else { Write-Event 'Priorità del gioco non cambiata' 'warn' } }
                catch { Write-Event 'Priorità del gioco non modificabile (protezione anti-cheat): nessun problema' 'warn' }
            }
            $low = $script:EN.Lowered.Count
            if (((Get-Date) - $script:lastCheckpoint).TotalMinutes -ge 5 -or $low -ne $script:lowSaved) {
                $script:lastCheckpoint = Get-Date; $script:lowSaved = $low
                Save-GameState $p.ProcessName
            }
            if ($script:fps) { Read-Fps }
        }
    }
})
function End-Session {
    if ($script:sessionStart -and $script:cur) {
        $sec = ((Get-Date) - $script:sessionStart).TotalSeconds
        $id = $script:cur.Id
        $script:stats.total = [double]$script:stats.total + $sec
        if ($script:stats.games.ContainsKey($id)) { $script:stats.games[$id] = [double]$script:stats.games[$id] + $sec } else { $script:stats.games[$id] = $sec }
        $script:stats.last[$id] = (Get-Date).ToUniversalTime().ToString('o')
        Save-Stats
        $fs = $null
        if ($script:fps) { $fs = Get-FpsNow $script:fps }
        Add-Session $script:cur $script:sessionStart $sec $script:optimized $script:curProfile $fs
        Update-SessionIndex
        $script:sessionStart = $null
        Write-Event ("Sessione registrata: {0}, {1}" -f $script:cur.Name, (Fmt-Dur $sec)) 'ok'
        return $sec
    }
    return 0
}
function Finish-Game($msg) {
    $gameTimer.Stop()
    $sec = End-Session
    if ($script:fps) { Stop-Fps $true }
    # prima fermo il motore, poi ripristino: così nessun programma resta rallentato
    Set-EngineMode 'off'
    $slowed = Sync-SmartRestore
    $script:EN.Lowered.Clear(); $script:lowSaved = 0
    if ($script:restore) { Invoke-Restore $script:restore ([bool]$script:cfg.opt.reopen); $script:restore = $null }
    Clear-RestoreState
    try { [Diagnostics.Process]::GetCurrentProcess().PriorityClass = 'Normal' } catch {}
    $script:curPid = 0
    Hide-LaunchOverlay
    Set-State 'ready'
    $lblSession.Text = '00:00:00'; $lblSessionSub.Text = 'nessuna partita in corso'; $sessBar.Width = 0
    Update-Hero; Update-HomeStats; Render-Recent
    $script:libDirty = $true
    $body = $msg
    if ($sec -gt 0) { $body = "$msg Hai giocato " + (Fmt-Dur $sec) + '.' }
    if ($slowed -gt 0) { $body += " Processi tenuti a bada durante la partita: $slowed." }
    if ($script:optimized -and $body -notlike '*impostazioni ripristinate*') { $body += ' Impostazioni ripristinate.' }
    Toast $(if ($sec -gt 0) { 'Sessione terminata' } else { 'Partita non iniziata' }) $body 'info' 'game'
}
# Recupero dopo una chiusura improvvisa di Stellar (o del PC) durante il gioco
function Resume-OrRecover {
    $st = $null
    $o = Read-Json $StateFile
    if ($o) { $st = ConvertTo-Hash $o }
    if (-not $st) { return }
    $s = $st.session
    if ($s -and $s.pid) {
        $p = Get-Process -Id ([int]$s.pid) -ErrorAction SilentlyContinue
        if ($p -and $p.ProcessName -eq $s.proc) {
            $g = Find-Game $s.id
            if (-not $g) { $g = [pscustomobject]@{ Id = $s.id; Name = $s.name; Source = 'Steam'; Launch = ''; Process = $s.proc; Dir = '' } }
            $script:cur = $g; $script:curPid = $p.Id; $script:restore = $st.restore
            $script:sessionStart = Parse-Date $s.start; $script:optimized = [bool]$s.opt; $script:curProfile = [string]$s.profile
            $script:curOpts = Get-ProfileOptions $script:curProfile $script:cfg.opt; $script:prioDone = $true; $script:t0 = Get-Date; $script:lastCheckpoint = Get-Date
            if ($script:restore -and $script:restore.smart) { foreach ($x in @($script:restore.smart)) { [void]$script:EN.Lowered.Add($x) } }
            Set-State 'game'
            $gameTimer.Interval = [TimeSpan]::FromSeconds(4); $gameTimer.Start()
            Write-Event "Ripresa la sessione di $($g.Name), ancora in corso" 'ok'
            return
        }
        $start = Parse-Date $s.start; $last = Parse-Date $s.last
        if ($start -and $last -and $last -gt $start) {
            $sec = ($last - $start).TotalSeconds
            $script:stats.total = [double]$script:stats.total + $sec
            if ($script:stats.games.ContainsKey($s.id)) { $script:stats.games[$s.id] = [double]$script:stats.games[$s.id] + $sec } else { $script:stats.games[$s.id] = $sec }
            Save-Stats
            Add-Session ([pscustomobject]@{ Id = $s.id; Name = $s.name }) $start $sec ([bool]$s.opt) ([string]$s.profile) $null
            Update-SessionIndex
            Write-Event ("Recuperata una sessione interrotta: {0}, {1} (fino all'ultimo salvataggio)" -f $s.name, (Fmt-Dur $sec)) 'warn'
        }
    }
    if ($st.restore) { Invoke-Restore $st.restore $false; Write-Event 'Ripristinate le impostazioni rimaste attive da una sessione precedente' 'warn' }
    Clear-RestoreState
}

# ---------------------------------------------------------------- OTTIMIZZAZIONI
$OptRows = @(
    @('power', 'Piano energetico Prestazioni elevate', 'Il processore lavora al massimo mentre giochi. A fine partita torna il piano di prima.'),
    @('close', 'Chiudi i programmi non necessari', 'Chiude i programmi della lista con azione Chiudi. Se un programma non si chiude da solo viene lasciato aperto.'),
    @('lower', 'Rallenta i programmi in background', 'I programmi con azione Rallenta restano aperti ma lasciano la precedenza al gioco.'),
    @('ram', 'Alleggerisci la RAM', 'Chiede a Windows di liberare la memoria inutilizzata dei programmi aperti, senza chiuderli.'),
    @('gamemode', 'Modalità Gioco di Windows', 'Windows dà la precedenza al gioco e rimanda aggiornamenti e notifiche.'),
    @('dvr', 'Sospendi la registrazione della Game Bar', 'Niente registrazione video in background durante il gioco; poi torna come prima.'),
    @('gameprio', 'Priorità alta al gioco dopo l''avvio', 'Dopo 20 secondi alza la priorità del gioco. Se l''anti-cheat non lo permette, non succede niente.'),
    @('smart', 'Rallenta da solo chi disturba il gioco', 'Se durante la partita un programma si mette a usare molto processore, gli abbassa la priorità fino alla fine. Chat e registrazione escluse.'),
    @('reopen', 'Riapri i programmi chiusi a fine partita', 'Quando chiudi il gioco riapre (ridotti a icona) i programmi che Stellar aveva chiuso.')
)
function New-SwitchRow($title, $desc, $checked, $tag, [scriptblock]$onClick, $last) {
    $gr = New-Object Windows.Controls.Grid
    $gr.Margin = '12,12,12,12'
    Add-Cols $gr @('*', 'Auto')
    $sp = New-Object Windows.Controls.StackPanel
    $t1 = New-Text $title 14 '#FFFFFF' 'SemiBold'
    $t2 = New-Text $desc 12 '#AFA3C7'; $t2.TextWrapping = 'Wrap'; $t2.Margin = '0,3,18,0'
    [void]$sp.Children.Add($t1); [void]$sp.Children.Add($t2)
    [void]$gr.Children.Add($sp)
    $sw = New-Object Windows.Controls.CheckBox
    $sw.Style = $win.Resources['Switch']; $sw.IsChecked = [bool]$checked; $sw.Tag = $tag
    $sw.Add_Click($onClick)
    [void]$gr.Children.Add((Set-Col $sw 1))
    $wrap = New-Object Windows.Controls.StackPanel
    [void]$wrap.Children.Add($gr)
    if (-not $last) { $ln = New-Object Windows.Shapes.Rectangle; $ln.Height = 1; $ln.Fill = Brush '#1A1526'; $ln.Margin = '12,0'; [void]$wrap.Children.Add($ln) }
    return @{ Row = $wrap; Switch = $sw }
}
$script:optSwitches = @{}
function Build-OptRows {
    $spOptRows.Children.Clear()
    for ($i = 0; $i -lt $OptRows.Count; $i++) {
        $d = $OptRows[$i]
        $r = New-SwitchRow $d[1] $d[2] $script:cfg.opt[$d[0]] $d[0] {
            param($s, $e)
            $script:cfg.opt[$s.Tag] = [bool]$s.IsChecked
            $script:cfg.profile = Detect-Profile
            Save-Soon; Update-ProfileCards
        } ($i -eq $OptRows.Count - 1)
        $script:optSwitches[$d[0]] = $r.Switch
        [void]$spOptRows.Children.Add($r.Row)
    }
    $spWinRows.Children.Clear()
    $wins = @(
        @('mouse', 'Mira precisa: niente accelerazione del mouse', 'Il puntatore si sposta sempre della stessa distanza, utile negli sparatutto.'),
        @('transp', 'Trasparenze di Windows disattivate', 'Barra delle applicazioni e menu senza effetto vetro: un po'' di scheda video libera.'),
        @('anim', 'Animazioni di Windows ridotte', 'Finestre e menu si aprono subito, senza animazioni.')
    )
    $vals = @{ mouse = $false; transp = $false; anim = $false }
    try { $vals.mouse = Get-MouseAccelOff; $vals.transp = Get-TranspOff; $vals.anim = Get-AnimOff } catch {}
    for ($i = 0; $i -lt $wins.Count; $i++) {
        $d = $wins[$i]
        $r = New-SwitchRow $d[1] $d[2] $vals[$d[0]] $d[0] {
            param($s, $e)
            $on = [bool]$s.IsChecked
            $ok = switch ($s.Tag) { 'mouse' { Set-MouseAccel $on } 'transp' { Set-Transp $on } 'anim' { Set-Anim $on } }
            if (-not $ok) { $s.IsChecked = -not $on }
        } ($i -eq $wins.Count - 1)
        [void]$spWinRows.Children.Add($r.Row)
    }
}
function Detect-Profile {
    foreach ($p in 'max', 'bal') {
        $o = Get-ProfileOptions $p $null
        $same = $true
        foreach ($k in @('power', 'close', 'lower', 'ram', 'gamemode', 'dvr', 'gameprio', 'smart')) { if ([bool]$script:cfg.opt[$k] -ne [bool]$o[$k]) { $same = $false; break } }
        if ($same) { return $p }
    }
    return 'custom'
}
function Apply-Profile($p) {
    $o = Get-ProfileOptions $p $null
    foreach ($k in @($o.Keys)) { $script:cfg.opt[$k] = $o[$k]; if ($script:optSwitches.ContainsKey($k)) { $script:optSwitches[$k].IsChecked = $o[$k] } }
    $script:cfg.profile = $p
    Save-Config; Update-ProfileCards
    Write-Event ("Profilo {0} applicato" -f (Get-ProfileLabel $p)) 'ok'
    Toast 'Profilo applicato' (Get-ProfileLabel $p) 'ok' 'ok'
    Update-Hero
}
function Update-ProfileCards {
    $p = [string]$script:cfg.profile
    $btnProfMax.BorderBrush = Brush $(if ($p -eq 'max') { $script:T.Acl } else { '#1F1A2C' })
    $btnProfBal.BorderBrush = Brush $(if ($p -eq 'bal') { $script:T.Acl } else { '#1F1A2C' })
    $lblProfMaxOn.Text = $(if ($p -eq 'max') { 'attivo' } else { '' })
    $lblProfBalOn.Text = $(if ($p -eq 'bal') { 'attivo' } else { '' })
    $lblProfState.Text = $(if ($p -eq 'custom') { 'Profilo personalizzato: hai scelto tu le singole ottimizzazioni qui sotto.' } else { 'Puoi anche scegliere un profilo diverso per ogni gioco dal suo pannello in Libreria.' })
    $restoreOn = (Test-Path -LiteralPath $StateFile)
    $btnRestoreNow.IsEnabled = ($restoreOn -and $script:state -eq 'ready')
}
# Gestione programmi: elenco modificabile
$ProgCats = @('Musica', 'Chat', 'Browser', 'Cloud', 'Registrazione', 'Grafica', 'Altro')
$ProgActs = @(@('close', 'Chiudi'), @('kill', 'Chiudi forzato'), @('lower', 'Rallenta'), @('none', 'Nessuna'))
function ActLabel($a) { foreach ($x in $ProgActs) { if ($x[0] -eq $a) { return $x[1] } }; return $a }
function Render-ProgForm {
    $wpProgCat.Children.Clear()
    foreach ($c in $ProgCats) {
        $b = New-Object Windows.Controls.Button; $b.Style = $win.Resources['Chip']; $b.Content = $c; $b.Tag = $c
        Set-Chip $b ($c -eq $script:progCat)
        $b.Add_Click({ param($s, $e) $script:progCat = $s.Tag; Render-ProgForm })
        [void]$wpProgCat.Children.Add($b)
    }
    $wpProgAct.Children.Clear()
    foreach ($a in $ProgActs) {
        $b = New-Object Windows.Controls.Button; $b.Style = $win.Resources['Chip']; $b.Content = $a[1]; $b.Tag = $a[0]
        Set-Chip $b ($a[0] -eq $script:progAct)
        $b.Add_Click({ param($s, $e) $script:progAct = $s.Tag; Render-ProgForm })
        [void]$wpProgAct.Children.Add($b)
    }
    $lblProgForm.Text = $(if ($script:progEdit -ge 0) { 'Modifica programma' } else { 'Aggiungi un programma' })
    $btnProgSave.Content = $(if ($script:progEdit -ge 0) { 'Salva' } else { 'Aggiungi' })
    $btnProgCancel.Visibility = $(if ($script:progEdit -ge 0) { 'Visible' } else { 'Collapsed' })
}
function Render-Programs {
    $spProgs.Children.Clear()
    $running = @{}
    try { foreach ($p in (Get-Process)) { $running[$p.ProcessName.ToLower()] = $true } } catch {}
    $list = @($script:cfg.programs)
    for ($i = 0; $i -lt $list.Count; $i++) {
        $p = $list[$i]
        $bd = New-Object Windows.Controls.Border
        $bd.CornerRadius = 10; $bd.Background = Brush '#0E0B17'; $bd.Padding = '10,8'; $bd.Margin = '0,0,0,6'
        $gr = New-Object Windows.Controls.Grid
        Add-Cols $gr @('2*', '1.3*', '1.2*', '1.4*', '170')
        $nm = New-Text $p.name 13 '#FFFFFF' 'SemiBold'; $nm.VerticalAlignment = 'Center'; $nm.TextTrimming = 'CharacterEllipsis'
        [void]$gr.Children.Add($nm)
        $on = $running.ContainsKey(([string]$p.name).ToLower())
        $stp = New-Object Windows.Controls.StackPanel; $stp.Orientation = 'Horizontal'; $stp.VerticalAlignment = 'Center'
        $dot = New-Object Windows.Shapes.Ellipse; $dot.Width = 7; $dot.Height = 7; $dot.Margin = '0,0,7,0'; $dot.Fill = Brush $(if ($on) { '#00D26A' } else { '#4A4260' })
        [void]$stp.Children.Add($dot); [void]$stp.Children.Add((New-Text $(if ($on) { 'in esecuzione' } else { 'non aperto' }) 12 '#AFA3C7'))
        [void]$gr.Children.Add((Set-Col $stp 1))
        $ct = New-Text $p.cat 12 '#AFA3C7'; $ct.VerticalAlignment = 'Center'
        [void]$gr.Children.Add((Set-Col $ct 2))
        $acol = switch ($p.action) { 'close' { '#FF8A8A' } 'kill' { '#FF4D4D' } 'lower' { '#FFB547' } default { '#AFA3C7' } }
        $ac = New-Text (ActLabel $p.action) 12 $acol 'SemiBold'; $ac.VerticalAlignment = 'Center'
        [void]$gr.Children.Add((Set-Col $ac 3))
        $bp = New-Object Windows.Controls.StackPanel; $bp.Orientation = 'Horizontal'; $bp.HorizontalAlignment = 'Right'
        $be = New-Object Windows.Controls.Button; $be.Style = $win.Resources['BtnSmall']; $be.Content = 'Modifica'; $be.Height = 30; $be.Tag = $i
        $be.Add_Click({ param($s, $e)
            $pp = @($script:cfg.programs)[$s.Tag]
            $script:progEdit = $s.Tag; $txtProgName.Text = $pp.name; $script:progCat = $pp.cat; $script:progAct = $pp.action
            Render-ProgForm; $txtProgName.Focus() | Out-Null
        })
        $br = New-Object Windows.Controls.Button; $br.Style = $win.Resources['BtnSmall']; $br.Content = 'Rimuovi'; $br.Height = 30; $br.Margin = '0'; $br.Tag = $i
        $br.Add_Click({ param($s, $e)
            $l = New-Object System.Collections.ArrayList; foreach ($x in @($script:cfg.programs)) { [void]$l.Add($x) }
            $rem = $l[$s.Tag]; $l.RemoveAt($s.Tag)
            $script:cfg.programs = $l.ToArray(); Save-Config
            $script:progEdit = -1; Render-ProgForm; Render-Programs
            Write-Event "Programma tolto dalla lista: $($rem.name)" 'info'
        })
        [void]$bp.Children.Add($be); [void]$bp.Children.Add($br)
        [void]$gr.Children.Add((Set-Col $bp 4))
        $bd.Child = $gr
        [void]$spProgs.Children.Add($bd)
    }
    if ($list.Count -eq 0) { [void]$spProgs.Children.Add((New-Text 'La lista è vuota: aggiungi qui sotto i programmi da chiudere o rallentare.' 12 '#7F739A')) }
}
function Save-ProgForm {
    $name = ($txtProgName.Text.Trim()) -replace '\.exe$', ''
    if (-not $name) { $lblProgMsg.Text = 'Scrivi il nome del programma.'; return }
    if (-not (Test-CanSlow $name)) { $lblProgMsg.Text = "$name è un programma di Windows, un anti-cheat o un launcher di giochi: Stellar non lo tocca."; $lblProgMsg.Foreground = Brush '#FF4D4D'; return }
    $l = New-Object System.Collections.ArrayList; foreach ($x in @($script:cfg.programs)) { [void]$l.Add($x) }
    for ($i = 0; $i -lt $l.Count; $i++) { if ($i -ne $script:progEdit -and ([string]$l[$i].name) -ieq $name) { $lblProgMsg.Text = "$name è già nella lista."; $lblProgMsg.Foreground = Brush '#FFB547'; return } }
    $item = @{ name = $name; cat = $script:progCat; action = $script:progAct }
    if ($script:progEdit -ge 0 -and $script:progEdit -lt $l.Count) { $l[$script:progEdit] = $item } else { [void]$l.Add($item) }
    $script:cfg.programs = $l.ToArray(); Save-Config
    Write-Event ("Programma {0}: {1}, azione {2}" -f $(if ($script:progEdit -ge 0) { 'modificato' } else { 'aggiunto' }), $name, (ActLabel $script:progAct)) 'ok'
    $script:progEdit = -1; $txtProgName.Text = ''; $lblProgMsg.Text = ''; $lblProgMsg.Foreground = Brush '#AFA3C7'
    Render-ProgForm; Render-Programs
}
function Show-ProcPicker {
    Show-Dialog 'Programmi aperti' 'Scegli un programma: lo metto nel modulo qui sotto, poi decidi cosa farne.' '-' $null $null 'Chiudi'
    $seen = @{}
    $procs = @(Get-Process | Where-Object { $_.SessionId -eq $script:EN.Session } | Where-Object { $_.MainWindowHandle -ne [IntPtr]::Zero -or $_.WorkingSet64 -gt 150MB } | Sort-Object WorkingSet64 -Descending)
    foreach ($p in $procs) {
        $n = $p.ProcessName
        if ($seen.ContainsKey($n.ToLower()) -or -not (Test-CanSlow $n)) { continue }
        $seen[$n.ToLower()] = $true
        if ($seen.Count -gt 30) { break }
        $b = New-Object Windows.Controls.Button
        $b.Style = $win.Resources['Tile']; $b.Padding = '12,8'; $b.Margin = '0,0,0,6'; $b.Tag = $n
        $gr = New-Object Windows.Controls.Grid; Add-Cols $gr @('*', 'Auto')
        [void]$gr.Children.Add((New-Text $n 13 '#FFFFFF' 'SemiBold'))
        [void]$gr.Children.Add((Set-Col (New-Text ("{0:N0} MB" -f ($p.WorkingSet64 / 1MB)) 12 '#AFA3C7') 1))
        $b.Content = $gr
        $b.Add_Click({ param($s, $e) Close-Dialog; $txtProgName.Text = $s.Tag; $script:progCat = Get-ProgramCategory $s.Tag; Render-ProgForm })
        [void]$dlgBody.Children.Add($b)
    }
}

# ---------------------------------------------------------------- STRUMENTI
$ToolDefs = @(
    @{ K = 'ram';    I = 0xE964; T = 'Libera RAM';             D = 'Chiede a Windows di liberare la memoria non usata dei programmi aperti, senza chiuderli.'; B = 'Esegui' },
    @{ K = 'temp';   I = 0xE74D; T = 'Pulisci file temporanei'; D = 'Elimina i file temporanei più vecchi di un giorno. Quelli in uso vengono saltati.'; B = 'Esegui' },
    @{ K = 'shader'; I = 0xE7B8; T = 'Pulisci cache shader';    D = 'Cache DirectX, NVIDIA e AMD. Si ricrea da sola: il primo avvio dei giochi può essere più lento.'; B = 'Esegui' },
    @{ K = 'dns';    I = 0xE774; T = 'Svuota cache DNS';        D = 'Utile se un sito o un server di gioco non risponde dopo un cambio di rete.'; B = 'Esegui' },
    @{ K = 'ping';   I = 0xE701; T = 'Test connessione';        D = 'Misura la latenza verso il router e due server pubblici (1.1.1.1 e 8.8.8.8).'; B = 'Esegui' },
    @{ K = 'task';   I = 0xE9D9; T = 'Gestione attività';       D = 'Apre Gestione attività di Windows.'; B = 'Apri' },
    @{ K = 'gfx';    I = 0xE7F4; T = 'Impostazioni grafiche';   D = 'Preferenze della scheda video per ogni app (Windows).'; B = 'Apri' },
    @{ K = 'power';  I = 0xE945; T = 'Impostazioni alimentazione'; D = 'Opzioni risparmio energia di Windows.'; B = 'Apri' },
    @{ K = 'nvidia'; I = 0xE896; T = 'Driver NVIDIA';           D = 'Pagina ufficiale per scaricare il driver più recente.'; B = 'Apri' },
    @{ K = 'bf6';    I = 0xE8B7; T = 'Impostazioni Battlefield 6'; D = 'Cartella con i file di configurazione del gioco (Documenti).'; B = 'Apri' },
    @{ K = 'top';    I = 0xE9F9; T = 'Programmi che usano più RAM'; D = 'Elenco aggiornato dei programmi più pesanti, qui sotto.'; B = 'Mostra' }
)
function Build-Tools {
    $wpTools.Children.Clear()
    foreach ($d in $ToolDefs) {
        $bd = New-Object Windows.Controls.Border
        $bd.Style = $win.Resources['Card']; $bd.Width = 252; $bd.Height = 178; $bd.Margin = '0,0,14,14'; $bd.Padding = '16'
        $gr = New-Object Windows.Controls.Grid
        foreach ($h in 'Auto', '*', 'Auto') { $rd = New-Object Windows.Controls.RowDefinition; $rd.Height = $(if ($h -eq '*') { New-Object Windows.GridLength 1, 'Star' } else { [Windows.GridLength]::Auto }); [void]$gr.RowDefinitions.Add($rd) }
        $top = New-Object Windows.Controls.StackPanel; $top.Orientation = 'Horizontal'
        $ic = New-Object Windows.Controls.Grid; $ic.Width = 38; $ic.Height = 38; $ic.Margin = '0,0,12,0'
        $el = New-Object Windows.Shapes.Ellipse; $el.Fill = Brush ('#33' + $script:T.Acc.Substring(1)); [void]$ic.Children.Add($el)
        $it = New-Icon $d.I 16 $script:T.Acl; $it.HorizontalAlignment = 'Center'; [void]$ic.Children.Add($it)
        [void]$top.Children.Add($ic)
        $tt = New-Text $d.T 14 '#FFFFFF' 'SemiBold'; $tt.VerticalAlignment = 'Center'; $tt.TextWrapping = 'Wrap'; $tt.MaxWidth = 170
        [void]$top.Children.Add($tt)
        [void]$gr.Children.Add($top)
        $ds = New-Text $d.D 12 '#AFA3C7'; $ds.TextWrapping = 'Wrap'; $ds.Margin = '0,10,0,0'
        [Windows.Controls.Grid]::SetRow($ds, 1); [void]$gr.Children.Add($ds)
        $bot = New-Object Windows.Controls.Grid; Add-Cols $bot @('*', 'Auto')
        $stp = New-Object Windows.Controls.StackPanel; $stp.Orientation = 'Horizontal'; $stp.VerticalAlignment = 'Center'
        $dot = New-Object Windows.Shapes.Ellipse; $dot.Width = 7; $dot.Height = 7; $dot.Margin = '0,0,7,0'; $dot.Fill = Brush '#4A4260'
        $stt = New-Text 'pronto' 11 '#AFA3C7'; $stt.TextTrimming = 'CharacterEllipsis'; $stt.MaxWidth = 120
        [void]$stp.Children.Add($dot); [void]$stp.Children.Add($stt)
        [void]$bot.Children.Add($stp)
        $btn = New-Object Windows.Controls.Button; $btn.Style = $win.Resources['BtnSmallAcc']; $btn.Content = $d.B; $btn.Margin = '0'; $btn.Tag = $d.K
        $btn.Add_Click({ param($s, $e) Run-Tool $s.Tag })
        [void]$bot.Children.Add((Set-Col $btn 1))
        [Windows.Controls.Grid]::SetRow($bot, 2); [void]$gr.Children.Add($bot)
        $bd.Child = $gr
        $script:toolUi[$d.K] = @{ Dot = $dot; Text = $stt; Btn = $btn; Title = $d.T }
        [void]$wpTools.Children.Add($bd)
    }
}
function Set-ToolState($k, $st, $text) {
    if (-not $script:toolUi.ContainsKey($k)) { return }
    $u = $script:toolUi[$k]
    $col = switch ($st) { 'run' { $script:T.Acl } 'ok' { '#00D26A' } 'err' { '#FF4D4D' } 'warn' { '#FFB547' } default { '#4A4260' } }
    $u.Dot.Fill = Brush $col
    $u.Dot.BeginAnimation($OpacityDP, $null); $u.Dot.Opacity = 1
    if ($st -eq 'run') { Loop-Anim $u.Dot $OpacityDP 1 0.3 600 $true 20 }
    $u.Text.Text = $text; $u.Text.ToolTip = $text
    $u.Btn.IsEnabled = ($st -ne 'run')
}
function Run-Tool($k) {
    $title = $script:toolUi[$k].Title
    switch ($k) {
        'ram' {
            Set-ToolState 'ram' 'run' 'in corso...'
            Start-Bg 'tool-ram' {
                param($skip)
                Add-Type -AssemblyName Microsoft.VisualBasic
                $ci = New-Object Microsoft.VisualBasic.Devices.ComputerInfo
                $before = [double]$ci.AvailablePhysicalMemory
                $t = Invoke-TrimRam $skip
                Start-Sleep -Milliseconds 1200
                $after = [double]$ci.AvailablePhysicalMemory
                @{ Count = $t.Count; Before = $before; After = $after }
            } @(, @($(if ($script:cur) { $script:cur.Process } else { '' }))) {
                param($r)
                if (-not $r) { Set-ToolState 'ram' 'err' 'non riuscito'; return }
                $delta = ($r.After - $r.Before) / 1MB
                $txt = "Disponibile prima {0}, dopo {1}" -f (Fmt-GB $r.Before), (Fmt-GB $r.After)
                Set-ToolState 'ram' 'ok' ("fatto alle " + (Get-Date).ToString('HH:mm'))
                $lblMemLast.Text = "Ultima pulizia: $txt. Windows può riprendersi parte della memoria quando i programmi la richiedono."
                Write-Event ("RAM alleggerita su {0} programmi ({1:+0;-0;0} MB disponibili)" -f $r.Count, $delta) 'ok'
                Toast 'Pulizia RAM completata' $txt 'ok' 'ok'
                Refresh-Top
            }
        }
        'temp' {
            Show-Dialog 'Pulire i file temporanei?' 'Elimino dalla cartella TEMP i file più vecchi di 24 ore. I file in uso vengono saltati, i documenti non vengono toccati.' 'Pulisci' {
                Set-ToolState 'temp' 'run' 'in corso...'
                Start-Bg 'tool-temp' { param($d) Invoke-CleanFolder @($d) 24 } @(, $env:TEMP) {
                    param($r)
                    if (-not $r) { Set-ToolState 'temp' 'err' 'non riuscito'; return }
                    $txt = "{0} elementi eliminati, {1:N0} MB liberati ({2} saltati perché in uso o recenti)" -f $r.Count, ($r.Bytes / 1MB), $r.Skipped
                    Set-ToolState 'temp' 'ok' ("{0:N0} MB liberati" -f ($r.Bytes / 1MB))
                    Write-Event "Pulizia file temporanei: $txt" 'ok'
                    Toast 'Pulizia completata' $txt 'ok' 'ok'
                }
            } $null
        }
        'shader' {
            if ($script:state -ne 'ready') { Toast 'Chiudi prima il gioco' 'La cache shader non si pulisce mentre un gioco è aperto.' 'warn'; return }
            Show-Dialog 'Pulire la cache degli shader?' 'Elimino la cache di DirectX, NVIDIA e AMD. Si ricrea da sola; il primo avvio di ogni gioco può essere un po'' più lento.' 'Pulisci' {
                Set-ToolState 'shader' 'run' 'in corso...'
                $dirs = @("$env:LOCALAPPDATA\D3DSCache", "$env:LOCALAPPDATA\NVIDIA\DXCache", "$env:LOCALAPPDATA\NVIDIA\GLCache", "$env:LOCALAPPDATA\AMD\DxCache", "$env:LOCALAPPDATA\AMD\DxcCache", "$env:LOCALAPPDATA\AMD\GLCache")
                Start-Bg 'tool-shader' { param($d) Invoke-CleanFolder $d 0 } @(, $dirs) {
                    param($r)
                    if (-not $r) { Set-ToolState 'shader' 'err' 'non riuscito'; return }
                    $txt = "{0} elementi eliminati, {1:N0} MB liberati" -f $r.Count, ($r.Bytes / 1MB)
                    Set-ToolState 'shader' 'ok' ("{0:N0} MB liberati" -f ($r.Bytes / 1MB))
                    Write-Event "Cache shader pulita: $txt" 'ok'
                    Toast 'Cache shader pulita' $txt 'ok' 'ok'
                }
            } $null
        }
        'dns' {
            $out = ipconfig /flushdns 2>&1 | Out-String
            if ($LASTEXITCODE -eq 0) { Set-ToolState 'dns' 'ok' ("fatto alle " + (Get-Date).ToString('HH:mm')); Write-Event 'Cache DNS svuotata' 'ok'; Toast 'Cache DNS svuotata' '' 'ok' 'ok' }
            else { Set-ToolState 'dns' 'err' 'non riuscito'; Write-Event "Cache DNS non svuotata: $($out.Trim())" 'err' }
        }
        'ping' {
            Set-ToolState 'ping' 'run' 'misuro...'
            Start-Bg 'tool-ping' {
                $gw = Get-Gateway
                $l = @()
                if ($gw) { $l += Test-PingHost $gw }
                $l += Test-PingHost '1.1.1.1'
                $l += Test-PingHost '8.8.8.8'
                @{ List = $l; Gw = $gw }
            } @() {
                param($r)
                if (-not $r) { Set-ToolState 'ping' 'err' 'non riuscito'; return }
                $lines = @(); $worst = 0; $lost = $false
                foreach ($p in @($r.List)) {
                    $who = $(if ($p.Host -eq $r.Gw) { "Router ($($p.Host))" } else { $p.Host })
                    if ($p.Ok -eq 0) { $lines += "${who}: nessuna risposta"; $lost = $true }
                    else { $lines += ("{0}: {1} ms di media, massimo {2} ms ({3}/4 risposte)" -f $who, $p.Avg, $p.Max, $p.Ok); if ($p.Avg -gt $worst) { $worst = $p.Avg }; if ($p.Ok -lt 4) { $lost = $true } }
                }
                $verdict = $(if ($lost -and $worst -eq 0) { 'Nessuna connessione a Internet.' } elseif ($worst -le 40 -and -not $lost) { 'Ottima per giocare online.' } elseif ($worst -le 80) { 'Buona per giocare online.' } else { 'Lenta: prova il cavo di rete o avvicinati al router.' })
                Set-ToolState 'ping' $(if ($lost) { 'warn' } else { 'ok' }) $(if ($worst) { "$worst ms" } else { 'nessuna risposta' })
                Write-Event ("Test connessione: " + ($lines -join '; ')) $(if ($lost) { 'warn' } else { 'ok' })
                Show-Dialog 'Test connessione' (($lines -join "`r`n") + "`r`n`r`n" + $verdict) '-' $null $null 'Chiudi'
            }
        }
        'task'   { Start-Process taskmgr; Set-ToolState 'task' 'ok' 'aperto' }
        'gfx'    { Open-Uri 'ms-settings:display-advancedgraphics' 'Impostazioni'; Set-ToolState 'gfx' 'ok' 'aperto' }
        'power'  { try { Start-Process 'control.exe' 'powercfg.cpl'; Set-ToolState 'power' 'ok' 'aperto' } catch { Set-ToolState 'power' 'err' 'non aperto' } }
        'nvidia' { Start-Process 'https://www.nvidia.com/it-it/drivers/'; Set-ToolState 'nvidia' 'ok' 'aperto' }
        'bf6' {
            $d = Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'Battlefield 6'
            if (Test-Path -LiteralPath $d) { Start-Process explorer.exe ('"' + $d + '"'); Set-ToolState 'bf6' 'ok' 'aperta' }
            else { Set-ToolState 'bf6' 'warn' 'non trovata'; Toast 'Cartella non trovata' 'Si crea al primo avvio di Battlefield 6.' 'warn' }
        }
        'top' { Refresh-Top; $cardTop.BringIntoView(); Set-ToolState 'top' 'ok' 'aggiornato' }
    }
}
function Refresh-Top {
    Start-Bg 'top' { @{ L = @(Get-TopProcesses 10) } } @() {
        param($r)
        $spTop.Children.Clear()
        $list = $(if ($r) { @($r.L) } else { @() })
        if ($list.Count -eq 0) { return }
        $max = [double]$list[0].Mb
        foreach ($p in $list) {
            $gr = New-Object Windows.Controls.Grid; $gr.Margin = '0,0,0,8'
            Add-Cols $gr @('190', '*', '90')
            $nm = $p.Name + $(if ($p.Count -gt 1) { " ($($p.Count))" } else { '' })
            $t = New-Text $nm 12 '#FFFFFF'; $t.TextTrimming = 'CharacterEllipsis'; $t.VerticalAlignment = 'Center'
            [void]$gr.Children.Add($t)
            $bar = New-Object Windows.Controls.Grid; $bar.Height = 6; $bar.Margin = '8,0,12,0'; $bar.VerticalAlignment = 'Center'
            $b1 = New-Object Windows.Controls.Border; $b1.CornerRadius = 3; $b1.Background = Brush '#1D1828'; [void]$bar.Children.Add($b1)
            $b2 = New-Object Windows.Controls.Border; $b2.CornerRadius = 3; $b2.Background = $win.Resources['AccGrad']; $b2.HorizontalAlignment = 'Left'
            $b2.Width = [math]::Max(4, 300 * $p.Mb / $max); [void]$bar.Children.Add($b2)
            [void]$gr.Children.Add((Set-Col $bar 1))
            $mb = New-Text ("{0:N0} MB" -f $p.Mb) 12 '#AFA3C7'; $mb.HorizontalAlignment = 'Right'
            [void]$gr.Children.Add((Set-Col $mb 2))
            [void]$spTop.Children.Add($gr)
        }
    }
}

# ---------------------------------------------------------------- IL TUO PC (dati reali; se mancano lo dico)
function Add-KV($panel, $label, $value, $color) {
    $gr = New-Object Windows.Controls.Grid; $gr.Margin = '0,0,0,8'
    Add-Cols $gr @('150', '*')
    [void]$gr.Children.Add((New-Text $label 12 '#AFA3C7'))
    $v = New-Text $(if ($null -eq $value -or [string]$value -eq '') { 'non disponibile' } else { [string]$value }) 13 $(if ($null -eq $value -or [string]$value -eq '') { '#6E6290' } elseif ($color) { $color } else { '#FFFFFF' })
    $v.TextWrapping = 'Wrap'
    [void]$gr.Children.Add((Set-Col $v 1))
    [void]$panel.Children.Add($gr)
    return $v
}
function Load-PcInfo($force) {
    if (-not $script:hwInfo) {
        $o = Read-Json $HwCacheFile
        if ($o) { $script:hwInfo = ConvertTo-Hash $o }
    }
    if ($script:hwInfo) { Render-PcInfo }
    $old = $true
    if ($script:hwInfo -and $script:hwInfo.when) { $w = Parse-Date $script:hwInfo.when; if ($w -and ((Get-Date) - $w).TotalHours -lt 24) { $old = $false } }
    if (($force -or $old -or -not $script:svcState) -and -not (Test-Job 'hw')) {
        $lblPcWhen.Text = 'Lettura dei componenti in corso...'
        Start-Bg 'hw' { @{ Hw = $(if ($args[0]) { Get-StaticHwInfo } else { $null }); Svc = (Get-GameServicesState) } } @([bool]($force -or $old)) {
            param($r)
            if (-not $r) { $lblPcWhen.Text = 'Lettura non riuscita'; return }
            if ($r.Hw) { $script:hwInfo = ConvertTo-Hash $r.Hw; [void](Write-Json $HwCacheFile $script:hwInfo 6) }
            $script:svcState = @($r.Svc)
            Render-PcInfo
            Update-SysState
        }
    }
}
function Render-PcInfo {
    $h = $script:hwInfo
    if (-not $h) { return }
    $w = Parse-Date $h.when
    $lblPcWhen.Text = $(if ($w) { 'Componenti letti ' + (Fmt-Ago $w) + ' alle ' + $w.ToString('HH:mm') + '. I valori in tempo reale si aggiornano da soli.' } else { '' })
    $spCpu.Children.Clear()
    if ($h.cpu) {
        [void](Add-KV $spCpu 'modello' $h.cpu.name)
        [void](Add-KV $spCpu 'core / thread' ("{0} / {1}" -f $h.cpu.cores, $h.cpu.threads))
        [void](Add-KV $spCpu 'frequenza massima' $(if ($h.cpu.maxMhz) { "{0:N2} GHz" -f ($h.cpu.maxMhz / 1000) } else { $null }))
        $script:pcLiveCpu = Add-KV $spCpu 'utilizzo adesso' '...' $script:T.Acl
        $script:pcLiveFreq = Add-KV $spCpu 'frequenza adesso' '...'
        $script:pcLiveTemp = Add-KV $spCpu 'temperatura' '...'
    } else { [void](Add-KV $spCpu 'processore' $null) }
    $spGpu.Children.Clear()
    $first = $true
    foreach ($g in @($h.gpus)) {
        if (-not $first) { $ln = New-Object Windows.Shapes.Rectangle; $ln.Height = 1; $ln.Fill = Brush '#1A1526'; $ln.Margin = '0,4,0,10'; [void]$spGpu.Children.Add($ln) }
        [void](Add-KV $spGpu 'modello' $g.name)
        [void](Add-KV $spGpu 'VRAM' $(if ($g.vram) { Fmt-GB $g.vram } else { $null }))
        $age = ''
        if ($g.driverDate) { try { $dd = [datetime]::ParseExact($g.driverDate, 'yyyy-MM-dd', $null); $age = ' del ' + $dd.ToString('d MMM yyyy', [Globalization.CultureInfo]::GetCultureInfo('it-IT')); if (((Get-Date) - $dd).TotalDays -gt 365) { $age += ', più vecchio di un anno: conviene aggiornarlo' } } catch {} }
        [void](Add-KV $spGpu 'driver' ($g.driver + $age))
        if ($g.res) { [void](Add-KV $spGpu 'schermo' ($g.res + $(if ($g.hz) { ", $($g.hz) Hz" } else { '' }))) }
        if ($first) { $script:pcLiveGpu = Add-KV $spGpu 'utilizzo adesso' '...' $script:T.Acl; $script:pcLiveGpuT = Add-KV $spGpu 'temperatura' '...' }
        $first = $false
    }
    if (@($h.gpus).Count -eq 0) { [void](Add-KV $spGpu 'scheda video' $null) }
    $spRam.Children.Clear()
    if ($h.ram) {
        [void](Add-KV $spRam 'memoria totale' (Fmt-GB $h.ram.total))
        $script:pcLiveRam = Add-KV $spRam 'in uso adesso' '...' $script:T.Acl
        $mods = @($h.ram.modules)
        [void](Add-KV $spRam 'moduli installati' ("{0}{1}" -f $mods.Count, $(if ($h.ram.slots) { " su $($h.ram.slots) slot" } else { '' })))
        $sp = @($mods | ForEach-Object { if ($_.conf) { $_.conf } else { $_.speed } } | Where-Object { $_ } | Select-Object -Unique)
        [void](Add-KV $spRam 'velocità' $(if ($sp.Count) { ($sp -join ' / ') + ' MT/s' } else { $null }))
        foreach ($m in $mods) { [void](Add-KV $spRam ([string]$m.slot) ("{0} {1} {2}" -f (Fmt-GB $m.size), $m.maker, $m.part).Trim()) }
        if ($mods.Count -eq 1) { [void](Add-KV $spRam 'consiglio' 'Un solo modulo lavora in single channel: due moduli uguali rendono la RAM molto più veloce.' '#FFB547') }
    } else { [void](Add-KV $spRam 'memoria' $null) }
    $spSys.Children.Clear()
    if ($h.sys) {
        $ver = $h.sys.caption
        if ($h.sys.display) { $ver += " $($h.sys.display)" }
        [void](Add-KV $spSys 'versione Windows' $ver)
        [void](Add-KV $spSys 'build' ($h.sys.build + $(if ($null -ne $h.sys.ubr) { ".$($h.sys.ubr)" } else { '' })))
        [void](Add-KV $spSys 'architettura' $h.sys.arch)
        $sb = switch ($h.sys.secureBoot) { 'on' { 'attivo' } 'off' { 'non attivo (alcuni giochi come Battlefield 6 lo richiedono)' } default { $null } }
        [void](Add-KV $spSys 'Secure Boot' $sb $(if ($h.sys.secureBoot -eq 'on') { '#00D26A' } else { '#FFB547' }))
        [void](Add-KV $spSys 'avvio' $(if ($h.sys.uefi) { 'UEFI' } else { 'BIOS tradizionale o non rilevato' }))
        [void](Add-KV $spSys 'computer' ((@($h.sys.maker, $h.sys.model) | Where-Object { $_ }) -join ' '))
        [void](Add-KV $spSys 'nome del PC' $h.sys.pcName)
        $bt = Parse-Date $h.sys.boot
        [void](Add-KV $spSys 'acceso da' $(if ($bt) { Fmt-Dur ((Get-Date) - $bt).TotalSeconds } else { $null }))
    }
    $spDisks.Children.Clear()
    foreach ($d in @($h.disks)) {
        $used = $d.size - $d.free
        $pct = $(if ($d.size -gt 0) { 100.0 * $used / $d.size } else { 0 })
        $kind = $(if ($d.type -eq 'SSD') { 'SSD' + $(if ($d.bus -eq 'NVMe') { ' NVMe' } else { '' }) } elseif ($d.type -eq 'HDD') { 'HDD' } else { 'tipo non rilevato' })
        $t = New-Text ("{0} {1}  {2}" -f $d.letter, $(if ($d.label) { $d.label } else { '' }), $kind) 13 '#FFFFFF' 'SemiBold'
        [void]$spDisks.Children.Add($t)
        if ($d.model) { $m = New-Text $d.model 11 '#7F739A'; [void]$spDisks.Children.Add($m) }
        $bar = New-Object Windows.Controls.Grid; $bar.Height = 8; $bar.Margin = '0,6,0,4'
        $b1 = New-Object Windows.Controls.Border; $b1.CornerRadius = 4; $b1.Background = Brush '#1D1828'; [void]$bar.Children.Add($b1)
        $b2 = New-Object Windows.Controls.Border; $b2.CornerRadius = 4; $b2.HorizontalAlignment = 'Left'
        $b2.Background = $(if ($pct -gt 90) { Brush '#FF4D4D' } else { $win.Resources['AccGrad'] })
        $b2.Width = [math]::Max(4, 380 * $pct / 100.0)
        [void]$bar.Children.Add($b2)
        [void]$spDisks.Children.Add($bar)
        $s = New-Text ("{0} usati, {1} liberi su {2}" -f (Fmt-GB $used), (Fmt-GB $d.free), (Fmt-GB $d.size)) 12 $(if ($pct -gt 90) { '#FF4D4D' } else { '#AFA3C7' })
        $s.Margin = '0,0,0,12'
        [void]$spDisks.Children.Add($s)
    }
    $spSvc.Children.Clear()
    foreach ($s in @($script:svcState)) {
        $col = switch ($s.status) { 'Running' { '#00D26A' } 'assente' { '#4A4260' } default { '#FFB547' } }
        $txt = switch ($s.status) { 'Running' { 'attivo' } 'Stopped' { $(if ($s.start -eq 'Disabled') { 'disattivato' } else { 'fermo (parte quando serve)' }) } 'assente' { 'non installato' } default { $s.status } }
        $gr = New-Object Windows.Controls.Grid; $gr.Margin = '0,0,0,8'; Add-Cols $gr @('18', '*', 'Auto')
        $dot = New-Object Windows.Shapes.Ellipse; $dot.Width = 7; $dot.Height = 7; $dot.Fill = Brush $col; $dot.VerticalAlignment = 'Center'; $dot.HorizontalAlignment = 'Left'
        [void]$gr.Children.Add($dot)
        $sp = New-Object Windows.Controls.StackPanel
        [void]$sp.Children.Add((New-Text $s.name 13 '#FFFFFF')); [void]$sp.Children.Add((New-Text $s.what 11 '#7F739A'))
        [void]$gr.Children.Add((Set-Col $sp 1))
        $st = New-Text $txt 12 $col; $st.VerticalAlignment = 'Center'
        [void]$gr.Children.Add((Set-Col $st 2))
        [void]$spSvc.Children.Add($gr)
    }
    if (@($script:svcState).Count -gt 0) { [void]$spSvc.Children.Add((New-Text 'Stellar legge solo lo stato: non avvia e non ferma servizi.' 11 '#7F739A')) }
}
function Update-PcLive {
    if ($script:pcLiveCpu -and $script:cpuHist.Count) { $script:pcLiveCpu.Text = ("{0:N0}%" -f $script:cpuHist[$script:cpuHist.Count - 1]) }
    if ($script:pcLiveFreq) { $script:pcLiveFreq.Text = $(if ($lblCpuSub.Text -match '([\d,\.]+ GHz)') { $Matches[1] } else { 'non disponibile' }) }
    if ($script:pcLiveTemp) { $script:pcLiveTemp.Text = $(if ($null -ne $script:lastCpuTemp) { "{0:N0} °C (sensore ACPI)" -f $script:lastCpuTemp } else { 'non disponibile su questo PC' }) }
    $g = $script:HW.Gpu
    if ($script:pcLiveGpu) { $script:pcLiveGpu.Text = $(if ($g -and $null -ne $g.Util) { "{0:N0}%" -f $g.Util } else { 'non disponibile' }) }
    if ($script:pcLiveGpuT) { $script:pcLiveGpuT.Text = $(if ($g -and $null -ne $g.Temp) { "{0:N0} °C" -f $g.Temp } else { 'non disponibile (solo schede NVIDIA con nvidia-smi)' }) }
    if ($script:pcLiveRam -and $script:lastRam) { $script:pcLiveRam.Text = ("{0} ({1:N0}%)" -f (Fmt-GB ($script:lastRam.Total - $script:lastRam.Avail)), $script:lastRamPct) }
}

# ---------------------------------------------------------------- FPS (solo letture affidabili, tramite PresentMon)
$FpsCsv = Join-Path $env:TEMP 'stellar_fps.csv'
function Update-FpsPage {
    $pm = Find-PresentMon $script:cfg.presentMon
    if ($pm) {
        $lblFpsTool.Text = "PresentMon trovato: $pm. Avvia un gioco, poi premi Avvia la misura: Windows chiede il permesso perché PresentMon legge i fotogrammi dal sistema. La misura si ferma da sola quando chiudi il gioco."
    } else {
        $lblFpsTool.Text = "Per leggere gli FPS in modo affidabile serve PresentMon, uno strumento gratuito e open source di Intel. Stellar non lo installa da solo: scaricalo da GitHub (PresentMon-...-x64.exe), mettilo nella cartella di Stellar oppure sceglilo con il pulsante. Senza PresentMon Stellar non mostra numeri inventati."
    }
    $btnFpsStart.IsEnabled = [bool]$pm -and -not $script:fps
    $btnFpsStop.IsEnabled = [bool]$script:fps
    $lblFpsState.Text = $(if ($script:fps) { "Misura in corso: $($script:fpsTarget)" } elseif ($pm) { 'Pronto a misurare' } else { 'Misura FPS non disponibile' })
    $spFpsHist.Children.Clear()
    $hist = @($script:sessions | Where-Object { $_.fps } | Select-Object -Last 8)
    [array]::Reverse($hist)
    foreach ($s in $hist) {
        $gr = New-Object Windows.Controls.Grid; $gr.Margin = '0,0,0,8'; Add-Cols $gr @('*', 'Auto')
        $d = Parse-Date $s.start
        [void]$gr.Children.Add((New-Text ("{0}, {1}" -f $s.name, (Fmt-Ago $d)) 12 '#FFFFFF'))
        [void]$gr.Children.Add((Set-Col (New-Text ("{0:N0} FPS medi, 1% {1:N0}" -f $s.fps, $s.low) 12 $script:T.Acl) 1))
        [void]$spFpsHist.Children.Add($gr)
    }
    if ($hist.Count -eq 0) { [void]$spFpsHist.Children.Add((New-Text 'Nessuna sessione misurata finora.' 12 '#7F739A')) }
}
function Start-Fps {
    $pm = Find-PresentMon $script:cfg.presentMon
    if (-not $pm) { Update-FpsPage; return }
    $proc = $null
    if ($script:cur -and $script:curPid) { try { $proc = (Get-Process -Id $script:curPid -ErrorAction Stop).ProcessName } catch {} }
    if (-not $proc) { $p = $null; if ($script:selected) { $p = Find-GameProcess $script:selected }; if ($p) { $proc = $p.ProcessName } }
    if (-not $proc) { Toast 'Nessun gioco aperto' 'Avvia prima il gioco: PresentMon deve sapere quale programma misurare.' 'warn'; return }
    Remove-Item -LiteralPath $FpsCsv -Force -ErrorAction SilentlyContinue
    try {
        Start-Process -FilePath $pm -ArgumentList ('--process_name "{0}.exe" --output_file "{1}" --session_name StellarFPS --stop_existing_session --terminate_on_proc_exit' -f $proc, $FpsCsv) -Verb RunAs -WindowStyle Hidden
    } catch { Toast 'Misura annullata' 'Senza il permesso di Windows PresentMon non può leggere i fotogrammi.' 'warn'; return }
    $script:fps = New-FpsState $FpsCsv
    $script:fpsTarget = $proc
    $script:fpsHist.Clear()
    $fpsTimer.Start()
    Write-Event "Misura FPS avviata su $proc" 'act'
    Update-FpsPage
}
function Stop-Fps($quiet) {
    $fpsTimer.Stop()
    if ($script:fps) {
        $s = Get-FpsNow $script:fps
        if ($s -and $s.Avg) { Write-Event ("Misura FPS: {0:N0} di media, 1% più lenti {1:N0}" -f $s.Avg, $s.Low) 'ok' }
        if (-not $quiet) {
            $pm = Find-PresentMon $script:cfg.presentMon
            if ($pm) { try { Start-Process -FilePath $pm -ArgumentList '--terminate_existing_session --session_name StellarFPS' -Verb RunAs -WindowStyle Hidden } catch {} }
        }
    }
    $script:fps = $null
    if ($script:page -eq 'Fps') { Update-FpsPage }
}
function Read-Fps {
    if (-not $script:fps) { return }
    [void](Read-FpsCsv $script:fps)
    $s = Get-FpsNow $script:fps
    if (-not $s) { $lblFps.Text = '--'; return }
    Push-Hist $script:fpsHist $s.Fps 60
    if ($script:page -eq 'Fps' -and $win.WindowState -ne 'Minimized') {
        $lblFps.Text = ("{0:N0}" -f $s.Fps); $lblFpsLow.Text = ("{0:N0}" -f $s.Low)
        $lblFpsFt.Text = ("{0:N1} ms" -f $s.FrameTime); $lblFpsAvg.Text = $(if ($s.Avg) { "{0:N0}" -f $s.Avg } else { '--' })
        $mx = [math]::Max(60.0, (($script:fpsHist | Measure-Object -Maximum).Maximum) * 1.15)
        Draw-Spark $cvFps $polyFps $polyFpsFill $script:fpsHist $mx
    }
}
$fpsTimer = New-Object Windows.Threading.DispatcherTimer
$fpsTimer.Interval = [TimeSpan]::FromSeconds(1)
$fpsTimer.Add_Tick({ Read-Fps; if ($script:state -ne 'game' -and $script:fps -and ((Get-Date) - $script:t0).TotalSeconds -gt 10 -and -not (Get-Process -Name $script:fpsTarget -ErrorAction SilentlyContinue)) { Stop-Fps $true } })

# ---------------------------------------------------------------- CLOUD E COLLEGAMENTI
function New-ServiceCard($icon, $name, $desc, $url, $fallback, $tall) {
    $bd = New-Object Windows.Controls.Border
    $bd.CornerRadius = 18; $bd.Margin = '0,0,14,14'; $bd.Padding = '18'; $bd.BorderThickness = '1'; $bd.BorderBrush = Brush '#1F1A2C'
    $bd.Background = New-Grad $(if ($tall) { $script:T.Acd } else { '#15111F' }) '#0D0B15'
    $gr = New-Object Windows.Controls.Grid
    foreach ($h in 'Auto', '*', 'Auto') { $rd = New-Object Windows.Controls.RowDefinition; $rd.Height = $(if ($h -eq '*') { New-Object Windows.GridLength 1, 'Star' } else { [Windows.GridLength]::Auto }); [void]$gr.RowDefinitions.Add($rd) }
    $top = New-Object Windows.Controls.StackPanel; $top.Orientation = $(if ($tall) { 'Vertical' } else { 'Horizontal' })
    $ic = New-Object Windows.Controls.Grid; $ic.Width = $(if ($tall) { 52 } else { 38 }); $ic.Height = $ic.Width; $ic.HorizontalAlignment = 'Left'; $ic.Margin = $(if ($tall) { '0,0,0,12' } else { '0,0,10,0' })
    $el = New-Object Windows.Shapes.Ellipse; $el.Fill = $win.Resources['AccGrad']; [void]$ic.Children.Add($el)
    $it = New-Icon $icon $(if ($tall) { 22 } else { 16 }) '#FFFFFF'; $it.HorizontalAlignment = 'Center'; [void]$ic.Children.Add($it)
    [void]$top.Children.Add($ic)
    $tn = New-Text $name $(if ($tall) { 19 } else { 14 }) '#FFFFFF' 'SemiBold'; $tn.FontFamily = $win.Resources['Disp']; $tn.VerticalAlignment = 'Center'
    [void]$top.Children.Add($tn)
    [void]$gr.Children.Add($top)
    $ds = New-Text $desc 12 '#AFA3C7'; $ds.TextWrapping = 'Wrap'; $ds.Margin = '0,8,0,12'
    [Windows.Controls.Grid]::SetRow($ds, 1); [void]$gr.Children.Add($ds)
    $b = New-Object Windows.Controls.Button
    $b.Style = $win.Resources[$(if ($tall) { 'BtnSmallAcc' } else { 'BtnSmall' })]; $b.Content = 'Apri'; $b.HorizontalAlignment = 'Left'; $b.Margin = '0'
    $b.Tag = @{ U = $url; N = $name; F = $fallback }
    $b.Add_Click({ param($s, $e) Open-Uri $s.Tag.U $s.Tag.N $s.Tag.F; Write-Event "Aperto: $($s.Tag.N)" 'info' })
    [Windows.Controls.Grid]::SetRow($b, 2); [void]$gr.Children.Add($b)
    $bd.Child = $gr
    if ($tall) { $bd.MinHeight = 210 } else { $bd.MinHeight = 160 }
    return $bd
}
function Build-Cloud {
    $wpCloud.Children.Clear(); $wpLinks.Children.Clear(); $wpShortcuts.Children.Clear()
    [void]$wpCloud.Children.Add((New-ServiceCard 0xE753 'GeForce NOW' 'Giochi della tua libreria Steam ed Epic in streaming dai server NVIDIA. C''è un piano gratuito con sessioni limitate e coda.' 'https://play.geforcenow.com' $null $true))
    [void]$wpCloud.Children.Add((New-ServiceCard 0xE7FC 'Xbox Cloud Gaming' 'Giochi Xbox in streaming dal browser. Serve un abbonamento Game Pass adatto; pochi titoli sono gratuiti.' 'https://www.xbox.com/play' $null $true))
    [void]$wpCloud.Children.Add((New-ServiceCard 0xE753 'Amazon Luna' 'Servizio di streaming di Amazon. Disponibilità e giochi cambiano da paese a paese: controlla sul sito.' 'https://luna.amazon.com' $null $true))
    [void]$wpLinks.Children.Add((New-ServiceCard 0xE7FC 'Steam' 'Apri il client Steam.' 'steam://open/main' 'https://store.steampowered.com' $false))
    [void]$wpLinks.Children.Add((New-ServiceCard 0xE719 'Epic Games' 'Apri Epic Games Launcher.' 'com.epicgames.launcher://' 'https://store.epicgames.com' $false))
    [void]$wpLinks.Children.Add((New-ServiceCard 0xE8BD 'Discord' 'Chat vocale e server.' 'discord://' 'https://discord.com/app' $false))
    [void]$wpLinks.Children.Add((New-ServiceCard 0xE714 'Twitch' 'Dirette e streamer.' 'https://www.twitch.tv' $null $false))
    [void]$wpLinks.Children.Add((New-ServiceCard 0xE7FC 'Xbox' 'Sito Xbox e Game Pass.' 'https://www.xbox.com/it-IT/games' $null $false))
    foreach ($s in @(@('Negozio Steam', 'steam://store', 'Steam'), @('Amici Steam', 'steam://open/friends', 'Steam'), @('Download Steam', 'steam://open/downloads', 'Steam'), @('Libreria Steam', 'steam://open/games', 'Steam'), @('Negozio Epic', 'com.epicgames.launcher://store', 'Epic Games'), @('Libreria Epic', 'com.epicgames.launcher://library', 'Epic Games'))) {
        $b = New-Object Windows.Controls.Button; $b.Style = $win.Resources['Chip']; $b.Content = $s[0]; $b.Tag = $s
        $b.Add_Click({ param($x, $e) Open-Uri $x.Tag[1] $x.Tag[2] })
        [void]$wpShortcuts.Children.Add($b)
    }
    Update-BackupLabels
}

# ---------------------------------------------------------------- BACKUP DEI DATI DI STELLAR
function Get-BackupRoot {
    if ($script:cfg.backupDir) { return [string]$script:cfg.backupDir }
    return (Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'StellarBackup')
}
# Cartella di rete: chiedo al massimo ogni 30 secondi se il server risponde, senza bloccare la finestra
$script:rootSeen = @{}
function Test-RootOnline($root) {
    if (-not ([string]$root).StartsWith('\\')) { return $true }
    $x = $script:rootSeen[$root]
    if (-not $x -or ((Get-Date) - $x.At).TotalSeconds -gt 30) { $x = @{ Ok = (Test-PathHost $root 500); At = (Get-Date) }; $script:rootSeen[$root] = $x }
    return $x.Ok
}
function Get-AutoBackups {
    $d = [string]$script:cfg.autoBackup.dir
    if (-not $d -or -not (Test-RootOnline $d)) { return @() }
    return @(Get-ChildItem -LiteralPath (Join-Path $d (Get-PcFolder)) -Directory -ErrorAction SilentlyContinue | Where-Object { $_.Name -match '^Stellar_\d{8}_\d{6}$' } | Sort-Object Name -Descending)
}
function Get-DataBackups {
    $root = Get-BackupRoot
    if (-not (Test-RootOnline $root)) { return @() }
    return @(Get-ChildItem -LiteralPath $root -Directory -ErrorAction SilentlyContinue | Where-Object { Test-Path -LiteralPath (Join-Path $_.FullName 'settings.json') } | Sort-Object Name -Descending)
}
function Update-BackupLabels {
    $root = Get-BackupRoot
    $lblBackupDir.Text = $root
    $b = @(Get-DataBackups)
    $where = ''
    if ($env:OneDrive -and $root.StartsWith($env:OneDrive, [StringComparison]::OrdinalIgnoreCase)) { $where = ' La cartella è dentro OneDrive: il backup va anche nel cloud.' }
    elseif ($root.StartsWith('\\')) { $where = ' La cartella è in rete (NAS).' }
    $lblBackupCloud.Text = $(if ($b.Count) { 'Ultimo backup ' + (Fmt-Ago $b[0].CreationTime) + ' alle ' + $b[0].CreationTime.ToString('HH:mm') + '.' + $where } else { 'Nessun backup ancora.' + $where })
}
function Create-Backup($quiet) {
    Save-Config; Save-Stats; Save-Sessions; Save-Library
    $root = Get-BackupRoot
    $dest = Join-Path $root ('Stellar_' + (Get-Date).ToString('yyyyMMdd_HHmmss'))
    try {
        if (-not (Test-RootOnline $root)) { throw 'il server della cartella di backup non risponde' }
        New-Item -ItemType Directory -Force -Path $dest -ErrorAction Stop | Out-Null
        $n = 0
        foreach ($f in (Get-ChildItem -LiteralPath $DataDir -File -Filter '*.json' -ErrorAction Stop)) {
            if ($f.Name -in @('state.json', 'hwinfo.json')) { continue }
            Copy-Item -LiteralPath $f.FullName (Join-Path $dest $f.Name) -Force -ErrorAction Stop; $n++
        }
        Set-Content -LiteralPath (Join-Path $dest 'versione.txt') -Value $AppVersion -Encoding UTF8
        # controllo che la copia sia leggibile prima di dire che è fatta
        if (-not (Read-Json (Join-Path $dest 'settings.json'))) { throw 'la copia di settings.json non si legge' }
        @(Get-DataBackups | Select-Object -Skip 10) | ForEach-Object { Remove-Item -LiteralPath $_.FullName -Recurse -Force -ErrorAction SilentlyContinue }
        Write-Event "Backup creato in $dest ($n file)" 'ok'
        if (-not $quiet) { Toast 'Backup creato' $dest 'ok' 'ok' }
        Update-BackupLabels
        return $true
    } catch {
        Write-Event "Backup non riuscito: $_" 'err'
        if (-not $quiet) { Toast 'Backup non riuscito' ([string]$_) 'err' 'err' }
        return $false
    }
}
function Restore-DataBackup($dir) {
    if ($script:state -ne 'ready') { Toast 'Chiudi prima il gioco' '' 'warn'; return }
    foreach ($f in (Get-ChildItem -LiteralPath $dir -File -Filter '*.json' -ErrorAction SilentlyContinue)) {
        if (-not (Read-Json $f.FullName)) { Toast 'Backup danneggiato' "$($f.Name) non si legge: non ripristino niente." 'err' 'err'; return }
    }
    # prima salvo lo stato attuale, così si può tornare indietro anche da questo
    $safe = Join-Path $DataDir ('prima_del_ripristino_' + (Get-Date).ToString('yyyyMMdd_HHmmss'))
    try {
        New-Item -ItemType Directory -Force -Path $safe | Out-Null
        Get-ChildItem -LiteralPath $DataDir -File -Filter '*.json' | ForEach-Object { Copy-Item -LiteralPath $_.FullName (Join-Path $safe $_.Name) -Force }
        Get-ChildItem -LiteralPath $dir -File -Filter '*.json' | ForEach-Object { Copy-Item -LiteralPath $_.FullName (Join-Path $DataDir $_.Name) -Force -ErrorAction Stop }
    } catch { Toast 'Ripristino non riuscito' ([string]$_) 'err' 'err'; return }
    Write-Log "Backup ripristinato da $dir (copia dei dati precedenti in $safe)" 'ok'
    $script:noSaveOnClose = $true
    Restart-App
}
function Show-RestoreBackup {
    $list = @(@(Get-DataBackups | Select-Object -First 6) + @(Get-AutoBackups | Select-Object -First 6))
    Show-Dialog 'Ripristina un backup' $(if ($list.Count) { 'Scegli quale backup rimettere. Stellar si riavvia; i dati attuali vengono comunque salvati in una copia.' } else { "Nessun backup in $(Get-BackupRoot). Puoi sceglierne uno da un'altra cartella." }) '-' $null $null 'Chiudi'
    foreach ($b in $list) {
        $btn = New-Object Windows.Controls.Button; $btn.Style = $win.Resources['BtnSmall']; $btn.HorizontalAlignment = 'Stretch'; $btn.Margin = '0,0,0,6'
        $v = ''; $vf = Join-Path $b.FullName 'versione.txt'; if (Test-Path -LiteralPath $vf) { $v = ', versione ' + ([IO.File]::ReadAllText($vf)).Trim() }
        $btn.Content = $b.CreationTime.ToString('d MMMM yyyy, HH:mm', [Globalization.CultureInfo]::GetCultureInfo('it-IT')) + $v + $(if ($script:cfg.autoBackup.dir -and $b.FullName.StartsWith([string]$script:cfg.autoBackup.dir, [StringComparison]::OrdinalIgnoreCase)) { ', automatico' } else { '' })
        $btn.Tag = $b.FullName
        $btn.Add_Click({ param($s, $e) $d = $s.Tag; Close-Dialog; Show-Dialog 'Ripristinare questo backup?' 'Libreria, ore, sessioni e impostazioni tornano come in quel momento. Stellar si riavvia.' 'Ripristina' { param($x) Restore-DataBackup $x } $d })
        [void]$dlgBody.Children.Add($btn)
    }
    $other = New-Object Windows.Controls.Button; $other.Style = $win.Resources['BtnLink']; $other.Content = "Scegli un'altra cartella..."; $other.HorizontalAlignment = 'Left'
    $other.Add_Click({
        $fb = New-Object System.Windows.Forms.FolderBrowserDialog
        $fb.Description = 'Cartella del backup (contiene settings.json)'
        if ($fb.ShowDialog() -eq 'OK') {
            if (Test-Path -LiteralPath (Join-Path $fb.SelectedPath 'settings.json')) { $d = $fb.SelectedPath; Close-Dialog; Show-Dialog 'Ripristinare questo backup?' $d 'Ripristina' { param($x) Restore-DataBackup $x } $d }
            else { Toast 'Non è un backup di Stellar' 'Nella cartella manca settings.json.' 'warn' }
        }
    })
    [void]$dlgBody.Children.Add($other)
}
function Pick-BackupDir {
    $fb = New-Object System.Windows.Forms.FolderBrowserDialog
    $fb.Description = 'Dove salvare i backup di Stellar (anche OneDrive o una cartella del NAS)'
    $fb.SelectedPath = Get-BackupRoot
    if ($fb.ShowDialog() -eq 'OK') {
        $script:cfg.backupDir = $fb.SelectedPath; Save-Config
        Update-BackupLabels
        Write-Event "Cartella dei backup: $($fb.SelectedPath)" 'info'
    }
}

# ---------------------------------------------------------------- AGGIORNAMENTI
function Get-UpdateBase {
    $u = ([string]$script:cfg.updateUrl).Trim()
    if (-not $u -or $u -notmatch '^https://') { $u = $DefaultUpdateUrl }
    if (-not $u.EndsWith('/')) { $u += '/' }
    return $u
}
function Check-Update($silent) {
    if (Test-Job 'upd') { return }
    $script:updSilent = [bool]$silent   # la risposta arriva dopo, quando il parametro non esiste più
    $lblVerAvail.Text = 'controllo...'
    Start-Bg 'upd' { param($u) Get-RemoteManifest $u } @(Get-UpdateBase) {
        param($r)
        $script:updChecked = $true
        $script:remote = $r
        if (-not $r) {
            $lblVerAvail.Text = 'non raggiungibile'
            $lblUpdInfo.Text = 'GitHub non risponde: controlla la connessione o l''indirizzo degli aggiornamenti.'
            if (-not $script:updSilent) { Toast 'Controllo aggiornamenti non riuscito' 'GitHub non risponde.' 'warn' 'err' }
        } else {
            $lblVerAvail.Text = [string]$r.version
            if (Test-NewerVersion $r.version $AppVersion) {
                $lblUpdInfo.Text = "C'è la versione $($r.version)." + $(if ($r.notes) { ' Novità: ' + [string]$r.notes } else { '' })
                Write-Event "Disponibile Stellar $($r.version)" 'act'
                if ($script:state -eq 'ready') { Ask-Update } else { Toast "Stellar $($r.version) disponibile" 'Te lo chiedo a fine partita.' 'info' 'update' }
            } else {
                $lblUpdInfo.Text = 'Hai già la versione più recente.'
                if (-not $script:updSilent) { Toast 'Nessun aggiornamento' "La $AppVersion è la più recente." 'ok' 'update' }
            }
        }
        Update-UpdateCard
    }
}
function Ask-Update {
    $r = $script:remote
    if (-not $r -or -not (Test-NewerVersion $r.version $AppVersion)) { return }
    $txt = "È disponibile la versione $($r.version) (hai la $AppVersion)."
    if ($r.notes) { $txt += "`r`n`r`n" + [string]$r.notes }
    $txt += "`r`n`r`nPrima di installare salvo una copia della versione attuale: se qualcosa va storto si torna indietro con un clic."
    Show-Dialog 'Aggiornare Stellar?' $txt 'Aggiorna' { Do-Update } $null 'Più tardi'
}
function Do-Update {
    if ($script:state -ne 'ready') { Toast 'Aggiornamento rimandato' 'Si fa a gioco chiuso.' 'info'; return }
    $r = $script:remote
    if (-not $r) { Check-Update $false; return }
    $lblUpdInfo.Text = "Scarico la versione $($r.version)..."
    Toast 'Aggiornamento in corso' 'Scarico e controllo i file.' 'info' 'update'
    Write-Event "Scarico Stellar $($r.version)" 'act'
    Start-Bg 'upd-dl' {
        param($base, $m, $from)
        $d = Invoke-DownloadUpdate $base $m
        if (-not $d.Ok) { return $d }
        $i = Install-UpdateFiles $d.Dir $d.Files $from
        Remove-Item -LiteralPath $d.Dir -Recurse -Force -ErrorAction SilentlyContinue
        $i.Version = $d.Version
        return $i
    } @((Get-UpdateBase), $r, $AppVersion) {
        param($x) Finish-Update $x
    }
}
function Finish-Update($x) {
    if ($x -and $x.Ok) {
        Write-Event "Installata la versione $($x.Version). Copia della precedente: $($x.Backup)" 'ok'
        $lblUpdInfo.Text = "Versione $($x.Version) installata. Riavvio necessario."
        Show-Dialog 'Aggiornamento completato' "Stellar $($x.Version) è installato. Lo riavvio adesso?" 'Riavvia' { Restart-App } $null 'Dopo'
    } else {
        $err = $(if ($x) { [string]$x.Error } else { 'errore sconosciuto' })
        Write-Event "Aggiornamento non riuscito: $err. Il programma non è stato cambiato." 'err'
        $lblUpdInfo.Text = "Aggiornamento non riuscito: $err"
        Toast 'Aggiornamento non riuscito' 'Il programma è rimasto com''era.' 'err' 'err'
    }
}
function Update-FromDownload {
    if ($script:state -ne 'ready') { Toast 'Chiudi prima il gioco' '' 'warn'; return }
    $lblUpdInfo.Text = 'Cerco nella cartella Download...'
    Start-Bg 'upd-file' {
        $f = Find-DownloadUpdate
        if (-not $f) { return @{ Ok = $false; Error = 'none' } }
        $x = Expand-DownloadUpdate $f
        $x.File = $f.Name; $x.When = $f.LastWriteTime
        return $x
    } @() {
        param($x)
        if (-not $x -or -not $x.Ok) {
            if ($x -and $x.Error -eq 'none') { $lblUpdInfo.Text = ''; Show-Dialog 'Nessun file trovato' "Nella cartella Download non c'è uno ZIP di Stellar (scaricato da GitHub con Code, Download ZIP) né un file Stellar_Launcher.ps1." '-' $null $null 'Chiudi' }
            else { $lblUpdInfo.Text = 'File non valido: ' + $(if ($x) { $x.Error } else { '' }); Toast 'File non valido' $(if ($x) { [string]$x.Error } else { '' }) 'err' 'err' }
            return
        }
        $script:dlUpd = $x
        $note = $(if ($x.Version -ne '?' -and -not (Test-NewerVersion $x.Version $AppVersion)) { "`r`n`r`nAttenzione: non è più nuova di quella che hai ($AppVersion)." } else { '' })
        Show-Dialog 'Aggiornare da Download?' ("Trovato {0} del {1}, versione {2}. File controllati: {3}.{4}`r`n`r`nPrima salvo una copia della versione attuale." -f $x.File, $x.When.ToString('d/M/yyyy HH:mm'), $x.Version, (@($x.Files) -join ', '), $note) 'Installa' {
            $x = $script:dlUpd
            Start-Bg 'upd-inst' { param($d, $f, $from, $tmp) $i = Install-UpdateFiles $d $f $from; Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue; $i } @($x.Dir, @($x.Files), $AppVersion, $x.Tmp) {
                param($i) if ($i) { $i.Version = $script:dlUpd.Version }; Finish-Update $i
            }
        } $null
    }
}
function Show-Rollback {
    if ($script:state -ne 'ready') { Toast 'Chiudi prima il gioco' '' 'warn'; return }
    $list = @(Get-UpdateBackups | Select-Object -First 3)
    $old = Join-Path $AppDir 'Stellar_Launcher.ps1.bak'
    if ($list.Count -eq 0 -and -not (Test-Path -LiteralPath $old)) { Show-Dialog 'Nessuna versione precedente' 'Le copie si creano a ogni aggiornamento: per ora non ce ne sono.' '-' $null $null 'Chiudi'; return }
    Show-Dialog 'Tornare a una versione precedente?' 'Scegli la versione. I tuoi dati non cambiano; Stellar si riavvia.' '-' $null $null 'Annulla'
    foreach ($b in $list) {
        $btn = New-Object Windows.Controls.Button; $btn.Style = $win.Resources['BtnSmall']; $btn.HorizontalAlignment = 'Stretch'; $btn.Margin = '0,0,0,6'
        $btn.Content = ("Versione {0}, copia del {1}" -f $(if ($b.Version) { $b.Version } else { '?' }), $b.Date.ToString('d/M/yyyy HH:mm'))
        $btn.Tag = $b.Dir
        $btn.Add_Click({ param($s, $e)
            Close-Dialog
            if (Restore-UpdateBackup $s.Tag) { Write-Log "Rollback da $($s.Tag)" 'ok'; Restart-App } else { Toast 'Ripristino non riuscito' 'Alcuni file non si possono sovrascrivere.' 'err' 'err' }
        })
        [void]$dlgBody.Children.Add($btn)
    }
    if ($list.Count -eq 0) {
        $btn = New-Object Windows.Controls.Button; $btn.Style = $win.Resources['BtnSmall']; $btn.HorizontalAlignment = 'Stretch'
        $btn.Content = 'Versione 2.x salvata dal vecchio aggiornamento'
        $btn.Add_Click({
            Close-Dialog
            try { Copy-Item -LiteralPath (Join-Path $AppDir 'Stellar_Launcher.ps1.bak') (Join-Path $AppDir 'Stellar_Launcher.ps1') -Force -ErrorAction Stop; Restart-App }
            catch { Toast 'Ripristino non riuscito' ([string]$_) 'err' 'err' }
        })
        [void]$dlgBody.Children.Add($btn)
    }
}
function Restart-App {
    try {
        $args2 = '-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "{0}" -Restart' -f (Join-Path $AppDir 'Stellar_Launcher.ps1')
        Start-Process powershell.exe -ArgumentList $args2 -WindowStyle Hidden
    } catch { Toast 'Riavvio non riuscito' 'Chiudi e riapri Stellar a mano.' 'err'; return }
    $script:skipCloseAsk = $true
    $win.Close()
}

# ---------------------------------------------------------------- IMPOSTAZIONI
function Add-SetRow($panel, $title, $desc, $checked, [scriptblock]$onClick, $last) {
    $r = New-SwitchRow $title $desc $checked $null $onClick $last
    [void]$panel.Children.Add($r.Row)
    return $r.Switch
}
function New-ChipRow($panel, $items, $current, [scriptblock]$onClick) {
    $panel.Children.Clear()
    foreach ($it in $items) {
        $b = New-Object Windows.Controls.Button; $b.Style = $win.Resources['Chip']; $b.Content = $it[1]; $b.Tag = $it[0]
        Set-Chip $b ($it[0] -eq $current)
        $b.Add_Click($onClick)
        [void]$panel.Children.Add($b)
    }
}
function Refresh-SettingsPage {
    # Generale
    $spSetGeneral.Children.Clear()
    [void](Add-SetRow $spSetGeneral 'Avvia con Windows' 'Stellar si apre da solo quando accendi il PC.' (Get-Autostart) {
        param($s, $e)
        $on = [bool]$s.IsChecked
        if (Set-Autostart $on $script:cfg.startMin) { $script:cfg.autostart = $on; Save-Config; Write-Event $(if ($on) { 'Avvio con Windows attivato' } else { 'Avvio con Windows disattivato' }) 'ok' }
        else { $s.IsChecked = -not $on; Toast 'Impostazione non salvata' 'Windows non ha permesso la modifica.' 'err' 'err' }
    })
    [void](Add-SetRow $spSetGeneral 'Apri ridotto a icona' 'Quando parte con Windows resta nella barra delle applicazioni.' $script:cfg.startMin {
        param($s, $e) $script:cfg.startMin = [bool]$s.IsChecked; Save-Config
        if (Get-Autostart) { [void](Set-Autostart $true $script:cfg.startMin) }
    })
    [void](Add-SetRow $spSetGeneral 'Riduci a icona quando parte il gioco' 'Stellar si fa piccolo e usa meno risorse mentre giochi.' $script:cfg.minimizeOnGame { param($s, $e) $script:cfg.minimizeOnGame = [bool]$s.IsChecked; Save-Config })
    foreach ($n in @(@('ok', 'Notifiche di operazioni riuscite', 'Pulizie, backup, profili applicati.'), @('game', 'Notifiche di gioco', 'Inizio e fine sessione, ore giocate.'), @('update', 'Notifiche aggiornamenti', 'Nuove versioni di Stellar.'), @('err', 'Notifiche di errori', 'Quando qualcosa non riesce. Consigliato acceso.'))) {
        $sw = Add-SetRow $spSetGeneral $n[1] $n[2] $script:cfg.notify[$n[0]] { param($s, $e) $script:cfg.notify[$s.Tag] = [bool]$s.IsChecked; Save-Config }
        $sw.Tag = $n[0]
    }
    $lang = New-Object Windows.Controls.StackPanel; $lang.Margin = '12,12,12,12'
    [void]$lang.Children.Add((New-Text 'Lingua' 14 '#FFFFFF' 'SemiBold'))
    $lt = New-Text 'Italiano. Altre lingue non sono ancora tradotte.' 12 '#AFA3C7'; $lt.Margin = '0,3,0,0'; [void]$lang.Children.Add($lt)
    [void]$spSetGeneral.Children.Add($lang)

    # Aspetto
    $wpThemes.Children.Clear()
    foreach ($k in @('viola', 'ciano', 'blu', 'rosso', 'verde')) {
        $t = $Themes[$k]
        $b = New-Object Windows.Controls.Button; $b.Style = $win.Resources['Tile']; $b.Width = 120; $b.Height = 74; $b.Margin = '0,0,10,0'; $b.Tag = $k
        $sp = New-Object Windows.Controls.StackPanel; $sp.HorizontalAlignment = 'Center'; $sp.VerticalAlignment = 'Center'
        $el = New-Object Windows.Shapes.Ellipse; $el.Width = 26; $el.Height = 26; $el.Fill = New-Grad $t.Acc $t.Acl; $el.Margin = '0,0,0,6'
        if ($k -eq $script:cfg.theme) { $el.Stroke = Brush '#FFFFFF'; $el.StrokeThickness = 2 }
        [void]$sp.Children.Add($el)
        $tx = New-Text ((Get-Culture).TextInfo.ToTitleCase($k)) 12 $(if ($k -eq $script:cfg.theme) { '#FFFFFF' } else { '#AFA3C7' }); $tx.HorizontalAlignment = 'Center'
        [void]$sp.Children.Add($tx)
        $b.Content = $sp
        $b.Add_Click({ param($s, $e)
            if ($s.Tag -eq $script:cfg.theme) { return }
            $script:cfg.theme = $s.Tag; Save-Config; Refresh-SettingsPage
            Show-Dialog 'Tema cambiato' 'Il nuovo colore si vede dopo il riavvio di Stellar (due secondi).' 'Riavvia ora' { Restart-App } $null 'Dopo'
        })
        [void]$wpThemes.Children.Add($b)
    }
    New-ChipRow $wpGlow @(@('spenta', 'Spento'), @('bassa', 'Basso'), @('media', 'Medio'), @('alta', 'Alto')) ([string]$script:cfg.glow) {
        param($s, $e)
        $script:cfg.glow = $s.Tag; Save-Config
        $g = switch ($s.Tag) { 'spenta' { @(0, 0) } 'bassa' { @(0.3, 12) } 'alta' { @(0.85, 30) } default { @(0.55, 22) } }
        try { $glow.Effect.Opacity = $g[0]; $glow.Effect.BlurRadius = $g[1] } catch {}
        Refresh-SettingsPage
    }
    $spSetLook.Children.Clear()
    [void](Add-SetRow $spSetLook 'Animazioni' 'Transizioni, effetti al passaggio del mouse e onde al clic. Spente, Stellar è più leggero sui PC lenti.' $script:cfg.anim {
        param($s, $e) $script:cfg.anim = [bool]$s.IsChecked; Save-Config; Update-Led; Update-Motion
        Toast 'Animazioni' 'Alcuni effetti cambiano del tutto al prossimo riavvio.' 'info'
    })
    [void](Add-SetRow $spSetLook 'Titoli animati nella Home' 'Le frasi in grande che si alternano e la riga che scorre. Si fermano da sole quando non guardi la Home. Spente, resta un titolo fermo.' $script:cfg.titles {
        param($s, $e) $script:cfg.titles = [bool]$s.IsChecked; Save-Config; Update-Motion
    })
    [void](Add-SetRow $spSetLook 'Bordo luminoso' 'Una luce che gira lungo il bordo della finestra in 7 secondi. Si ferma da sola durante il gioco e quando Stellar non è in primo piano.' $script:cfg.led {
        param($s, $e) $script:cfg.led = [bool]$s.IsChecked; Save-Config; Update-Led
    } $true)

    # Finestra
    New-ChipRow $wpWinMode @(@('normal', 'Normale'), @('max', 'Ingrandita'), @('compact', 'Compatta')) ([string]$script:cfg.windowMode) {
        param($s, $e) $script:cfg.windowMode = $s.Tag; Save-Config; Apply-WindowMode $s.Tag; Refresh-SettingsPage
    }

    # Giochi
    $n = @($script:Library).Count
    $when = Parse-Date $script:lib.scannedAt
    $lblScanInfo.Text = ("{0} in libreria{1}." -f $(if ($n -eq 1) { '1 gioco' } else { "$n giochi" }), $(if ($when) { ', ultima ricerca ' + (Fmt-Ago $when) + $(if ($script:lib.scanMs) { " ({0:N1} s)" -f ($script:lib.scanMs / 1000) } else { '' }) } else { '' }))
    $spPaths.Children.Clear()
    $auto = @()
    $sr = Get-SteamRoot; if ($sr) { foreach ($d in @(Get-SteamLibDirs $sr)) { $auto += @(, @('Steam', $d)) } }
    foreach ($p in $auto) { [void]$spPaths.Children.Add((New-PathRow $p[0] $p[1] $false)) }
    [void]$spPaths.Children.Add((New-PathRow 'Altri negozi' 'Epic, GOG, Xbox, EA e Ubisoft: letti dai rispettivi programmi' $false))
    foreach ($d in @($script:cfg.extraDirs)) { if ($d) { [void]$spPaths.Children.Add((New-PathRow 'Tua cartella' $d $true)) } }
    # giochi aggiunti a mano il cui file non c'è più: restano qui finché non li togli (magari stanno su un disco staccato)
    foreach ($m in @($script:lib.manual | Where-Object { $_ -and $script:gone.ContainsKey([string]$_.Id) })) {
        $gr = New-PathRow 'Non trovato' "$($m.Name): $($m.Launch)" $false
        $x = New-Object Windows.Controls.Button; $x.Style = $win.Resources['BtnLink']; $x.Content = 'Rimuovi'; $x.Tag = [string]$m.Id
        $x.Add_Click({ param($s, $e) $script:lib.manual = @($script:lib.manual | Where-Object { $_.Id -ne $s.Tag }); $script:gone.Remove($s.Tag); Save-Library; Refresh-SettingsPage })
        [void]$gr.Children.Add((Set-Col $x 2)); [void]$spPaths.Children.Add($gr)
    }
    $spSetGames.Children.Clear()
    [void]$spSetGames.Children.Add((New-Text 'Ottimizzazioni predefinite all''avvio' 14 '#FFFFFF' 'SemiBold'))
    $pd = New-Text 'AVVIA OTTIMIZZATO usa questo profilo, salvo i giochi a cui ne hai dato uno diverso.' 12 '#AFA3C7'; $pd.TextWrapping = 'Wrap'; $pd.Margin = '0,3,0,8'
    [void]$spSetGames.Children.Add($pd)
    $wp = New-Object Windows.Controls.WrapPanel; $wp.Margin = '0,0,0,8'
    New-ChipRow $wp @(@('max', 'Massime prestazioni'), @('bal', 'Equilibrato'), @('custom', 'Come la pagina Ottimizzazioni')) ([string]$script:cfg.profile) {
        param($s, $e) if ($s.Tag -eq 'custom') { $script:cfg.profile = 'custom'; Save-Config; Update-ProfileCards; Update-Hero; Refresh-SettingsPage } else { Apply-Profile $s.Tag; Refresh-SettingsPage }
    }
    [void]$spSetGames.Children.Add($wp)
    $g2 = New-Object Windows.Controls.StackPanel; $g2.Margin = '-12,0,-12,0'
    [void](Add-SetRow $g2 'Riapri i programmi chiusi a fine partita' 'Quelli che Stellar ha chiuso per il gioco tornano aperti quando esci.' $script:cfg.opt.reopen { param($s, $e) $script:cfg.opt.reopen = [bool]$s.IsChecked; Save-Config })
    [void](Add-SetRow $g2 'Misura gli FPS da sola' 'Se PresentMon è presente, la misura parte con il gioco (Windows chiede il permesso ogni volta).' $script:cfg.fpsAuto { param($s, $e) $script:cfg.fpsAuto = [bool]$s.IsChecked; Save-Config } $true)
    [void]$spSetGames.Children.Add($g2)

    # Aggiornamenti
    $lblVerInst.Text = $AppVersion
    if ($script:remote) { $lblVerAvail.Text = [string]$script:remote.version }
    $chkAutoUpdate.IsChecked = [bool]$script:cfg.autoUpdate
    $txtUpdateUrl.Text = Get-UpdateBase
    $nb = @(Get-UpdateBackups).Count
    $btnRollback.IsEnabled = ($nb -gt 0 -or (Test-Path -LiteralPath (Join-Path $AppDir 'Stellar_Launcher.ps1.bak')))

    # Backup e informazioni
    Update-BackupLabels
    Update-AutoBackupUi
    $u = $script:cfg.usage
    $lblUsage.Text = ("Aperto {0} volte, {1} giochi avviati da Stellar. Ultima apertura in {2:N1} secondi (media {3:N1}). Dati in {4}." -f $u.opens, $u.launches, ($u.lastOpenMs / 1000), ($u.avgOpenMs / 1000), $DataDir)
}
function New-PathRow($kind, $path, $removable) {
    $gr = New-Object Windows.Controls.Grid; $gr.Margin = '0,0,0,6'
    Add-Cols $gr @('110', '*', 'Auto')
    [void]$gr.Children.Add((New-Text $kind 12 '#AFA3C7'))
    $t = New-Text $path 12 '#FFFFFF'; $t.TextTrimming = 'CharacterEllipsis'; $t.ToolTip = $path
    [void]$gr.Children.Add((Set-Col $t 1))
    if ($removable) {
        $b = New-Object Windows.Controls.Button; $b.Style = $win.Resources['BtnLink']; $b.Content = 'Rimuovi'; $b.Tag = $path
        $b.Add_Click({ param($s, $e)
            $script:cfg.extraDirs = @(@($script:cfg.extraDirs) | Where-Object { $_ -and $_ -ne $s.Tag }); Save-Config
            Refresh-SettingsPage; Start-Scan $true
        })
        [void]$gr.Children.Add((Set-Col $b 2))
    }
    return $gr
}
function Add-ScanDir {
    $fb = New-Object System.Windows.Forms.FolderBrowserDialog
    $fb.Description = 'Cartella che contiene giochi (una sottocartella per gioco)'
    if ($fb.ShowDialog() -ne 'OK') { return }
    $d = $fb.SelectedPath
    if (@($script:cfg.extraDirs) -contains $d) { return }
    if ($d.Length -le 3) { Toast 'Cartella troppo grande' 'Scegli la cartella dei giochi, non un disco intero.' 'warn'; return }
    $script:cfg.extraDirs = @(@($script:cfg.extraDirs) | Where-Object { $_ }) + @($d); Save-Config
    Refresh-SettingsPage
    Start-Scan $true
}

# ---------------------------------------------------------------- FINESTRA: ingrandita, normale, compatta
$script:compact = $false
function Set-Compact($on) {
    $script:compact = [bool]$on
    $colSide.Width = New-Object Windows.GridLength $(if ($on) { 78 } else { 232 })
    $vis = $(if ($on) { 'Collapsed' } else { 'Visible' })
    $logoText.Visibility = $vis; $profileText.Visibility = $vis
    $profileBox.Padding = $(if ($on) { '5,10' } else { '12,10' })
    foreach ($k in $PageKeys) { try { $sp = $Navs[$k].Content; if ($sp.Children.Count -gt 1) { $sp.Children[1].Visibility = $vis } } catch {} }
    $homeRightCol.Visibility = $vis
    $heroGameCol.Width = New-Object Windows.GridLength $(if ($on) { 290 } else { 318 })
    $btnLibHome.Visibility = $vis
    if ($heroTitle.Children.Count) { Set-HeroTitle $HeroTitles[$script:titleIx] $false }
    $win.MinWidth = $(if ($on) { 860 } else { 1080 })
}
function Apply-WindowMode($m) {
    switch ($m) {
        'compact' { if ($win.WindowState -eq 'Maximized') { $win.WindowState = 'Normal' }; Set-Compact $true; $win.Width = 940; $win.Height = 720 }
        'max'     { Set-Compact $false; Set-Max $true }
        default   { Set-Compact $false; if ($win.WindowState -eq 'Maximized') { $win.WindowState = 'Normal' }; if ($win.Width -lt 1080) { $win.Width = 1320; $win.Height = 840 } }
    }
}
# Ingrandita senza coprire la barra delle applicazioni, sullo schermo dove si trova la finestra
function Set-Max($on) {
    if ($on) {
        try {
            $h = (New-Object Windows.Interop.WindowInteropHelper $win).Handle
            $wa = [System.Windows.Forms.Screen]::FromHandle($h).WorkingArea
            $src = [Windows.PresentationSource]::FromVisual($win)
            $sx = 1.0; $sy = 1.0
            if ($src) { $sx = $src.CompositionTarget.TransformToDevice.M11; $sy = $src.CompositionTarget.TransformToDevice.M22 }
            $win.MaxWidth = $wa.Width / $sx + 2; $win.MaxHeight = $wa.Height / $sy + 2
        } catch {}
        $win.WindowState = 'Maximized'
    } else { $win.WindowState = 'Normal' }
}
function Toggle-Max { Set-Max ($win.WindowState -ne 'Maximized') }
$win.Add_StateChanged({
    $max = ($win.WindowState -eq 'Maximized')
    $rootGrid.Margin = $(if ($max) { '0' } else { '12' })
    $r = $(if ($max) { 0 } else { 22 })
    $frame.CornerRadius = $r; $nebula.CornerRadius = $r; $glow.CornerRadius = $r; $ledBorder.CornerRadius = $r
    $sidebar.CornerRadius = New-Object Windows.CornerRadius $r, 0, 0, $r
    $btnMax.Content = $(if ($max) { Ico 0xE923 } else { Ico 0xE922 })
    $btnMax.ToolTip = $(if ($max) { 'Ripristina' } else { 'Ingrandisci' })
    if (-not $max) { $win.MaxWidth = [double]::PositiveInfinity; $win.MaxHeight = [double]::PositiveInfinity }
    if ($win.WindowState -eq 'Minimized' -and $script:opened) { After 1500 { if ($win.WindowState -eq 'Minimized' -and $script:state -eq 'ready') { Free-Memory $true } } }
    elseif ($script:page -eq 'Lib' -and $script:libDirty) { Render-Library }
    Update-Timers
})
function Start-Drag($e) {
    if ($e.ChangedButton -ne 'Left') { return }
    if ($e.ClickCount -eq 2) { Toggle-Max; return }
    if ($win.WindowState -eq 'Maximized') {
        # trascinando una finestra ingrandita torna normale sotto il mouse
        $pt = $e.GetPosition($win); $ratio = $pt.X / [math]::Max(1, $win.ActualWidth)
        $scr = $win.PointToScreen($pt)
        $src = [Windows.PresentationSource]::FromVisual($win); $sx = 1.0; $sy = 1.0
        if ($src) { $sx = $src.CompositionTarget.TransformToDevice.M11; $sy = $src.CompositionTarget.TransformToDevice.M22 }
        $win.WindowState = 'Normal'
        $win.Left = $scr.X / $sx - $win.Width * $ratio; $win.Top = $scr.Y / $sy - 20
    }
    try { $win.DragMove() } catch {}
}
$topBar.Add_MouseLeftButtonDown({ param($s, $e) if ($e.OriginalSource -is [Windows.Controls.Grid] -or $e.OriginalSource -is [Windows.Controls.TextBlock] -or $e.OriginalSource -is [Windows.Controls.StackPanel]) { Start-Drag $e } })
$logoArea.Add_MouseLeftButtonDown({ param($s, $e) Start-Drag $e })

# ---------------------------------------------------------------- CRONOLOGIA E STATISTICHE AVANZATE
function Show-History {
    Show-Dialog 'Cronologia di gioco' '' '-' $null $null 'Chiudi' $true
    $all = @($script:sessions)
    $tot = [double]$script:stats.total
    $avg = $(if ($all.Count) { ($all | ForEach-Object { [double]$_.sec } | Measure-Object -Average).Average } else { 0 })
    $longest = $(if ($all.Count) { ($all | ForEach-Object { [double]$_.sec } | Measure-Object -Maximum).Maximum } else { 0 })
    $opt = @($all | Where-Object { $_.opt }).Count
    $strip = New-Object Windows.Controls.Grid; $strip.Margin = '0,0,0,18'
    Add-Cols $strip @('*', '*', '*', '*')
    $i = 0
    foreach ($kv in @(@('ore totali', (Fmt-Hours $tot)), @('sessioni', [string]$all.Count), @('durata media', (Fmt-Dur $avg)), @('la più lunga', (Fmt-Dur $longest)))) {
        $sp = New-Object Windows.Controls.StackPanel
        $b = New-Text $kv[1] 24 '#FFFFFF' 'SemiBold'; $b.FontFamily = $win.Resources['Disp']
        [void]$sp.Children.Add($b); [void]$sp.Children.Add((New-Text $kv[0] 11 '#AFA3C7'))
        [void]$strip.Children.Add((Set-Col $sp $i)); $i++
    }
    [void]$dlgBody.Children.Add($strip)
    # ultimi 7 giorni
    [void]$dlgBody.Children.Add((New-Text 'ultimi 7 giorni' 12 '#AFA3C7'))
    $days = @{}
    foreach ($s in $all) { $d = Parse-Date $s.start; if ($d) { $k = $d.Date.ToString('yyyyMMdd'); $days[$k] = [double]$days[$k] + [double]$s.sec } }
    $chart = New-Object Windows.Controls.Grid; $chart.Height = 120; $chart.Margin = '0,8,0,18'
    Add-Cols $chart @('*', '*', '*', '*', '*', '*', '*')
    $vals = @(); for ($j = 6; $j -ge 0; $j--) { $vals += [double]$days[(Get-Date).Date.AddDays(-$j).ToString('yyyyMMdd')] }
    $mx = [math]::Max(3600.0, ($vals | Measure-Object -Maximum).Maximum)
    $it = [Globalization.CultureInfo]::GetCultureInfo('it-IT')
    for ($j = 0; $j -lt 7; $j++) {
        $col = New-Object Windows.Controls.Grid; $col.Margin = '6,0'
        $rd1 = New-Object Windows.Controls.RowDefinition; $rd1.Height = New-Object Windows.GridLength 1, 'Star'; [void]$col.RowDefinitions.Add($rd1)
        $rd2 = New-Object Windows.Controls.RowDefinition; $rd2.Height = [Windows.GridLength]::Auto; [void]$col.RowDefinitions.Add($rd2)
        $bar = New-Object Windows.Controls.Border; $bar.CornerRadius = '6,6,2,2'; $bar.VerticalAlignment = 'Bottom'
        $bar.Height = [math]::Max(3, 90 * $vals[$j] / $mx); $bar.Background = $(if ($vals[$j] -gt 0) { $win.Resources['AccGrad'] } else { Brush '#1D1828' })
        $bar.ToolTip = $(if ($vals[$j] -gt 0) { Fmt-Dur $vals[$j] } else { 'nessuna sessione' })
        [void]$col.Children.Add($bar)
        $lb = New-Text ((Get-Date).Date.AddDays($j - 6).ToString('ddd', $it)) 11 '#7F739A'; $lb.HorizontalAlignment = 'Center'; $lb.Margin = '0,6,0,0'
        [Windows.Controls.Grid]::SetRow($lb, 1); [void]$col.Children.Add($lb)
        [void]$chart.Children.Add((Set-Col $col $j))
    }
    [void]$dlgBody.Children.Add($chart)
    # per gioco
    $two = New-Object Windows.Controls.Grid; Add-Cols $two @('*', '24', '*')
    $left = New-Object Windows.Controls.StackPanel
    [void]$left.Children.Add((New-Text 'giochi più giocati' 12 '#AFA3C7'))
    $top = @($script:stats.games.GetEnumerator() | Sort-Object Value -Descending | Select-Object -First 6)
    foreach ($kv in $top) {
        $g = Find-Game $kv.Key
        $nm = $(if ($g) { $g.Name } else { $s2 = @($all | Where-Object { $_.id -eq $kv.Key } | Select-Object -Last 1); if ($s2.Count) { $s2[0].name } else { $kv.Key } })
        $gr = New-Object Windows.Controls.Grid; $gr.Margin = '0,8,0,0'; Add-Cols $gr @('*', 'Auto')
        $t = New-Text $nm 13 '#FFFFFF'; $t.TextTrimming = 'CharacterEllipsis'; [void]$gr.Children.Add($t)
        [void]$gr.Children.Add((Set-Col (New-Text (Fmt-Hours $kv.Value) 13 $script:T.Acl) 1))
        [void]$left.Children.Add($gr)
    }
    if ($top.Count -eq 0) { [void]$left.Children.Add((New-Text 'Ancora niente.' 12 '#7F739A')) }
    [void]$two.Children.Add($left)
    $right = New-Object Windows.Controls.StackPanel
    [void]$right.Children.Add((New-Text 'ultime sessioni' 12 '#AFA3C7'))
    $last = @($all | Select-Object -Last 8); [array]::Reverse($last)
    foreach ($s in $last) {
        $d = Parse-Date $s.start
        $gr = New-Object Windows.Controls.Grid; $gr.Margin = '0,8,0,0'; Add-Cols $gr @('*', 'Auto')
        $sp = New-Object Windows.Controls.StackPanel
        $t = New-Text $s.name 13 '#FFFFFF'; $t.TextTrimming = 'CharacterEllipsis'; [void]$sp.Children.Add($t)
        $sub = $(if ($d) { $d.ToString('ddd d MMM, HH:mm', $it) } else { '' }) + $(if ($s.opt) { ', ottimizzato' } else { ', senza ottimizzazioni' }) + $(if ($s.fps) { (", {0:N0} FPS" -f $s.fps) } else { '' })
        [void]$sp.Children.Add((New-Text $sub 11 '#7F739A'))
        [void]$gr.Children.Add($sp)
        [void]$gr.Children.Add((Set-Col (New-Text (Fmt-Dur $s.sec) 13 '#AFA3C7') 1))
        [void]$right.Children.Add($gr)
    }
    if ($last.Count -eq 0) { [void]$right.Children.Add((New-Text 'Nessuna sessione registrata.' 12 '#7F739A')) }
    [void]$two.Children.Add((Set-Col $right 2))
    [void]$dlgBody.Children.Add($two)
    $u = $script:cfg.usage
    $foot = New-Text ("{0} sessioni su {1} avviate con le ottimizzazioni. Stellar aperto {2} volte, apertura media in {3:N1} secondi." -f $opt, $all.Count, $u.opens, ($u.avgOpenMs / 1000)) 11 '#7F739A'
    $foot.Margin = '0,18,0,0'; $foot.TextWrapping = 'Wrap'
    [void]$dlgBody.Children.Add($foot)
}

# ---------------------------------------------------------------- PANNELLI A COMPARSA: notifiche e impostazioni rapide
foreach ($p in @($pnlNotif, $pnlQuick)) { $p.RenderTransform = New-Object Windows.Media.TranslateTransform }
function Close-Popups {
    $popScrim.Visibility = 'Collapsed'
    $script:popSeq++; $script:popWait = $script:popSeq
    foreach ($p in @($pnlNotif, $pnlQuick)) { if ($p.Visibility -eq 'Visible') { $p.IsHitTestVisible = $false; Anim $p $OpacityDP 0 130; Anim $p.RenderTransform $TyDP -8 130 } }
    After $(if ($script:cfg.anim) { 140 } else { 1 }) { if ($script:popWait -eq $script:popSeq) { $pnlNotif.Visibility = 'Collapsed'; $pnlQuick.Visibility = 'Collapsed' } }
}
function Open-Popup($p) {
    $other = $(if ($p -eq $pnlNotif) { $pnlQuick } else { $pnlNotif })
    $other.Visibility = 'Collapsed'
    if ($p.Visibility -eq 'Visible' -and $p.IsHitTestVisible) { Close-Popups; return }
    $script:popSeq++
    $popScrim.Visibility = 'Visible'; $p.Visibility = 'Visible'; $p.IsHitTestVisible = $true
    Anim $p $OpacityDP 1 160 0
    Anim $p.RenderTransform $TyDP 0 200 -12
}
function Build-Quick {
    $spQuick.Children.Clear()
    $items = @(
        @('led', 'Bordo luminoso', { param($s, $e) $script:cfg.led = [bool]$s.IsChecked; Save-Config; Update-Led }),
        @('anim', 'Animazioni', { param($s, $e) $script:cfg.anim = [bool]$s.IsChecked; Save-Config; Update-Led; Update-Motion }),
        @('minimizeOnGame', 'Riduci a icona in gioco', { param($s, $e) $script:cfg.minimizeOnGame = [bool]$s.IsChecked; Save-Config })
    )
    foreach ($it in $items) {
        $gr = New-Object Windows.Controls.Grid; $gr.Margin = '0,0,0,10'; Add-Cols $gr @('*', 'Auto')
        $t = New-Text $it[1] 13 '#FFFFFF'; $t.VerticalAlignment = 'Center'; [void]$gr.Children.Add($t)
        $sw = New-Object Windows.Controls.CheckBox; $sw.Style = $win.Resources['Switch']; $sw.IsChecked = [bool]$script:cfg[$it[0]]
        $sw.Add_Click($it[2])
        [void]$gr.Children.Add((Set-Col $sw 1))
        [void]$spQuick.Children.Add($gr)
    }
    $ok = $true; foreach ($v in $script:cfg.notify.Values) { if (-not $v) { $ok = $false } }
    $gr = New-Object Windows.Controls.Grid; $gr.Margin = '0,0,0,12'; Add-Cols $gr @('*', 'Auto')
    $t = New-Text 'Tutte le notifiche' 13 '#FFFFFF'; $t.VerticalAlignment = 'Center'; [void]$gr.Children.Add($t)
    $sw = New-Object Windows.Controls.CheckBox; $sw.Style = $win.Resources['Switch']; $sw.IsChecked = $ok
    $sw.Add_Click({ param($s, $e) foreach ($k in @($script:cfg.notify.Keys)) { $script:cfg.notify[$k] = [bool]$s.IsChecked }; Save-Config })
    [void]$gr.Children.Add((Set-Col $sw 1))
    [void]$spQuick.Children.Add($gr)
    [void]$spQuick.Children.Add((New-Text 'profilo per AVVIA OTTIMIZZATO' 11 '#AFA3C7'))
    $wp = New-Object Windows.Controls.WrapPanel; $wp.Margin = '0,6,0,0'
    New-ChipRow $wp @(@('max', 'Massime'), @('bal', 'Equilibrato')) ([string]$script:cfg.profile) { param($s, $e) Apply-Profile $s.Tag; Build-Quick }
    [void]$spQuick.Children.Add($wp)
}
function Show-Profile {
    Show-Dialog $(if ($script:cfg.steamName) { $script:cfg.steamName } else { 'Il tuo profilo' }) '' '-' $null $null 'Chiudi'
    $u = $script:cfg.usage
    $lines = @(
        $(if ($script:cfg.steamLinked) { "Steam collegato: $($script:cfg.steamName)." } else { 'Steam non collegato: collegalo dalla Libreria per vedere ore giocate e copertine.' }),
        ("Ore di gioco totali registrate da Stellar: {0}." -f (Fmt-Hours ([double]$script:stats.total))),
        ("Sessioni: {0}. Giochi in libreria: {1}." -f @($script:sessions).Count, @($script:Library).Count),
        ("Stellar aperto {0} volte, {1} giochi avviati." -f $u.opens, $u.launches)
    )
    foreach ($l in $lines) { $t = New-Text $l 13 '#FFFFFF'; $t.TextWrapping = 'Wrap'; $t.Margin = '0,0,0,8'; [void]$dlgBody.Children.Add($t) }
    $b = New-Object Windows.Controls.Button; $b.Style = $win.Resources['BtnSmallAcc']; $b.HorizontalAlignment = 'Left'
    $b.Content = $(if ($script:cfg.steamLinked) { 'Aggiorna dati Steam' } else { 'Collega Steam' })
    $b.Add_Click({ Close-Dialog; Connect-Steam })
    [void]$dlgBody.Children.Add($b)
}
function Update-Online {
    $on = $false; try { $on = [Net.NetworkInformation.NetworkInterface]::GetIsNetworkAvailable() } catch {}
    $lblOnline.Text = $(if ($on) { 'Online' } else { 'Offline' })
    $lblOnline.Foreground = Brush $(if ($on) { '#00D26A' } else { '#FF4D4D' })
    $dotOnline.Fill = Brush $(if ($on) { '#00D26A' } else { '#FF4D4D' })
    $lblUser.Text = $(if ($script:cfg.steamName) { $script:cfg.steamName } else { $env:USERNAME })
    $lblAvatar.Text = ([string]$lblUser.Text).Substring(0, 1).ToUpper()
}
[Net.NetworkInformation.NetworkChange]::add_NetworkAvailabilityChanged({ try { $win.Dispatcher.BeginInvoke([Action]{ Update-Online }) | Out-Null } catch {} })

# ---------------------------------------------------------------- PRESTAZIONI (motore in background, vedi Stellar_Core.ps1)
$script:EN = [hashtable]::Synchronized(@{ Run = $true; Mode = 'off'; List = @(); Stamp = [long]0; Own = $null; Smart = $true; Limit = 12.0; Skip = @()
                                          GamePid = 0; GameDir = ''; MyPid = $PID; Session = [Diagnostics.Process]::GetCurrentProcess().SessionId
                                          Lowered = [System.Collections.ArrayList]::Synchronized((New-Object System.Collections.ArrayList)); Lock = (New-Object object) })
$script:perfSort = 'Cpu'; $script:perfStamp = -1; $script:perfRows = @()
$script:turbo = $null; $script:turboSwitch = $null; $script:smartSwitch = $null
# Chat, registrazione e simili: rallentarli rovinerebbe voce e video, quindi il controllo automatico li salta
$SmartSkip = @('discord', 'teams', 'ms-teams', 'slack', 'telegram', 'whatsapp', 'skype', 'zoom', 'obs', 'obs32', 'obs64', 'streamlabs', 'streamlabs obs', 'nvidia share', 'nvidia overlay', 'presentmon', 'taskmgr', 'teamspeak', 'ts3client_win64')
function Set-EngineMode($m) {
    if ($script:EN.Mode -eq $m) { return }
    [Threading.Monitor]::Enter($script:EN.Lock)
    try { $script:EN.Mode = $m } finally { [Threading.Monitor]::Exit($script:EN.Lock) }
    if ($m -ne 'off' -and -not (Test-Job 'engine')) { Start-Bg 'engine' { param($EN) Invoke-EngineLoop $EN } @(, $script:EN) $null }
}
# Il motore lavora solo se serve: pagina Prestazioni aperta oppure partita ottimizzata in corso
function Update-EngineMode {
    $m = 'off'
    if ($script:state -eq 'game') {
        if ($script:optimized -and $script:curOpts -and $script:curOpts.smart) {
            $script:EN.Skip = @(@($Protected) + @($AntiCheat) + $SmartSkip + @(@($script:cfg.programs) | Where-Object { $_.action -eq 'none' } | ForEach-Object { $_.name }) + @([string]$script:cur.Process) | Where-Object { $_ } | ForEach-Object { ([string]$_).ToLower() })
            $script:EN.GamePid = $script:curPid; $script:EN.GameDir = [string]$script:cur.Dir
            $m = 'game'
        }
    } elseif ($script:page -eq 'Perf' -and $win.WindowState -ne 'Minimized') { $m = 'watch' }
    Set-EngineMode $m
}
# Aggiunge ai dati di ripristino i programmi rallentati durante la partita
function Sync-SmartRestore {
    $l = @($script:EN.Lowered.ToArray())
    if ($l.Count -eq 0) { return 0 }
    if (-not $script:restore) { $script:restore = @{} }
    $script:restore.smart = $l
    return $l.Count
}
function Save-GameState($proc) {
    [void](Sync-SmartRestore)
    $g = $script:cur
    Save-RestoreState @{ restore = $script:restore; session = @{ id = $g.Id; name = $g.Name; pid = $script:curPid; proc = $proc; start = $script:sessionStart.ToUniversalTime().ToString('o'); last = (Get-Date).ToUniversalTime().ToString('o'); opt = $script:optimized; profile = $script:curProfile } }
}
function Build-Perf {
    $spPerfRows.Children.Clear()
    $r = New-SwitchRow 'Modalità prestazioni elevate' 'Mette subito il PC al massimo anche senza avviare un gioco: piano energetico, Modalità Gioco e programmi in lista rallentati. Torna tutto come prima quando la spegni, chiudi Stellar o avvii un gioco da qui.' ([bool]$script:turbo) $null { param($s, $e) if ([bool]$s.IsChecked) { Start-Turbo } else { Stop-Turbo } }
    $script:turboSwitch = $r.Switch; [void]$spPerfRows.Children.Add($r.Row)
    $r = New-SwitchRow 'Rallenta da solo chi disturba il gioco' 'Durante una partita ottimizzata Stellar controlla ogni 10 secondi. Se un programma usa più del 12% del processore gli abbassa la priorità fino a fine partita. Chat, registrazione, anti-cheat e Windows non vengono toccati.' $script:cfg.opt.smart $null {
        param($s, $e)
        $script:cfg.opt.smart = [bool]$s.IsChecked; $script:cfg.profile = Detect-Profile
        if ($script:optSwitches.ContainsKey('smart')) { $script:optSwitches['smart'].IsChecked = [bool]$s.IsChecked }
        Save-Soon; Update-ProfileCards
    } $true
    $script:smartSwitch = $r.Switch; [void]$spPerfRows.Children.Add($r.Row)
    Build-PerfSort
    $spPerfList.Children.Clear()
    $script:perfRows = @(foreach ($i in 0..9) {
        $gr = New-Object Windows.Controls.Grid; $gr.Margin = '0,0,0,8'; $gr.Height = 28; $gr.Visibility = 'Collapsed'
        Add-Cols $gr @('190', '*', '70', '90', '140')
        $t = New-Text '' 13 '#FFFFFF'; $t.TextTrimming = 'CharacterEllipsis'; $t.VerticalAlignment = 'Center'; [void]$gr.Children.Add($t)
        $bar = New-Object Windows.Controls.Grid; $bar.Height = 6; $bar.Margin = '8,0,12,0'; $bar.VerticalAlignment = 'Center'
        $b1 = New-Object Windows.Controls.Border; $b1.CornerRadius = 3; $b1.Background = Brush '#1D1828'; [void]$bar.Children.Add($b1)
        $b2 = New-Object Windows.Controls.Border; $b2.CornerRadius = 3; $b2.Background = $win.Resources['AccGrad']; $b2.HorizontalAlignment = 'Left'; $b2.Width = 0; [void]$bar.Children.Add($b2)
        [void]$gr.Children.Add((Set-Col $bar 1))
        $c = New-Text '' 13 '#FFFFFF'; $c.HorizontalAlignment = 'Right'; $c.VerticalAlignment = 'Center'; [void]$gr.Children.Add((Set-Col $c 2))
        $m = New-Text '' 12 '#AFA3C7'; $m.HorizontalAlignment = 'Right'; $m.VerticalAlignment = 'Center'; [void]$gr.Children.Add((Set-Col $m 3))
        $b = New-Object Windows.Controls.Button; $b.Style = $win.Resources['BtnLink']; $b.Content = 'Rallenta in gioco'; $b.HorizontalAlignment = 'Right'
        $b.Add_Click({ param($s, $e) Add-SlowProgram ([string]$s.Tag) })
        [void]$gr.Children.Add((Set-Col $b 4))
        [void]$spPerfList.Children.Add($gr)
        @{ Row = $gr; Name = $t; Bar = $b2; Cpu = $c; Mem = $m; Btn = $b }
    })
}
function Build-PerfSort {
    New-ChipRow $wpPerfSort @(@('Cpu', 'Processore'), @('Mb', 'RAM')) $script:perfSort { param($s, $e) $script:perfSort = [string]$s.Tag; $script:perfStamp = -1; Build-PerfSort; Update-PerfPage }
}
# Windows, antivirus e anti-cheat non si rallentano mai
function Test-CanSlow($name) { $n = ([string]$name).ToLower(); return -not (($Protected -contains $n) -or ($AntiCheat -contains $n)) }
function Update-PerfPage {
    if ($script:cpuHist.Count) { $lblPerfCpu.Text = ("{0:N0}%" -f $script:cpuHist[$script:cpuHist.Count - 1]) }
    if ($null -ne $script:lastRamPct) { $lblPerfRam.Text = ("{0:N0}%" -f $script:lastRamPct) }
    $o = $script:EN.Own
    if ($o) { $lblPerfOwn.Text = ("{0:N0} MB" -f $o.Mb); $lblPerfOwnCpu.Text = $(if ($null -ne $o.Cpu) { "{0:N1}% del processore" -f $o.Cpu } else { '' }) }
    # con il mouse sull'elenco le righe stanno ferme, così non si preme il pulsante sbagliato
    if ($script:perfStamp -eq $script:EN.Stamp -or ($script:perfStamp -ge 0 -and $spPerfList.IsMouseOver)) { return }
    $script:perfStamp = $script:EN.Stamp
    $k = $script:perfSort
    $top = @(@($script:EN.List) | Sort-Object { $_[$k] } -Descending | Select-Object -First 10)
    $inList = @(@($script:cfg.programs) | ForEach-Object { ([string]$_.name).ToLower() })
    $max = $(if ($k -eq 'Cpu') { 100.0 } elseif ($top.Count) { [math]::Max(1.0, $top[0].Mb) } else { 1.0 })
    for ($i = 0; $i -lt $script:perfRows.Count; $i++) {
        $u = $script:perfRows[$i]
        if ($i -ge $top.Count) { $u.Row.Visibility = 'Collapsed'; continue }
        $x = $top[$i]
        $u.Row.Visibility = 'Visible'
        $u.Name.Text = $x.Name + $(if ($x.Count -gt 1) { " ($($x.Count))" } else { '' })
        $u.Cpu.Text = ("{0:N1}%" -f $x.Cpu); $u.Mem.Text = ("{0:N0} MB" -f $x.Mb)
        $w = $u.Bar.Parent.ActualWidth
        $u.Bar.Width = [math]::Max(3, $w * [math]::Min(1.0, $x[$k] / $max))
        $low = $x.Name.ToLower()
        $u.Btn.Tag = $x.Name
        $u.Btn.Visibility = $(if (-not $x.User -or -not (Test-CanSlow $low) -or ($inList -contains $low)) { 'Hidden' } else { 'Visible' })
    }
}
function Add-SlowProgram($name) {
    if (-not $name -or -not (Test-CanSlow $name)) { return }
    if (@(@($script:cfg.programs) | Where-Object { ([string]$_.name) -ieq $name }).Count -eq 0) {
        $script:cfg.programs = @(@($script:cfg.programs) + @(@{ name = $name; cat = (Get-ProgramCategory $name); action = 'lower' })); Save-Config
        Write-Event "$name verrà rallentato durante le partite" 'ok'
        Toast "$name aggiunto" 'Durante le partite ottimizzate lascerà la precedenza al gioco.' 'ok' 'ok'
    }
    $script:perfStamp = -1; Update-PerfPage
}
function Start-Turbo {
    if ($script:state -ne 'ready' -or (Test-Job 'turbo')) { $script:turboSwitch.IsChecked = [bool]$script:turbo; if ($script:state -ne 'ready') { Toast 'Partita in corso' 'Ci pensa già il profilo del gioco.' 'info' }; return }
    $script:turboSwitch.IsEnabled = $false
    $o = @{ power = $true; close = $false; lower = $true; ram = $false; gamemode = $true; dvr = $false }
    Start-Bg 'turbo' { param($o, $progs, $pp, $prot) Invoke-Optimize $o $progs '' $pp $prot } @($o, @($script:cfg.programs), [string]$script:cfg.perfPlan, $Protected) {
        param($r)
        $script:turboSwitch.IsEnabled = $true
        if (-not $r) { $script:turboSwitch.IsChecked = $false; Toast 'Modalità non attivata' 'Dettagli nel registro.' 'err' 'err'; return }
        $script:turbo = $r
        Save-RestoreState @{ restore = $r }
        if ($r.perfPlan) { $script:cfg.perfPlan = $r.perfPlan; Save-Soon }
        $script:turboSwitch.IsChecked = $true
        Toast 'Prestazioni elevate attive' 'Restano attive finché le spegni o chiudi Stellar.' 'ok' 'ok'
        Update-ProfileCards
    }
}
function Stop-Turbo($quiet) {
    if (-not $script:turbo) { return }
    $r = $script:turbo; $script:turbo = $null
    Invoke-Restore $r $false
    Clear-RestoreState
    if ($script:turboSwitch) { $script:turboSwitch.IsChecked = $false }
    if (-not $quiet) { Toast 'Prestazioni elevate spente' 'Il PC è tornato come prima.' 'ok' 'ok'; Update-ProfileCards }
}

# ---------------------------------------------------------------- DISCORD
$script:DC = [hashtable]::Synchronized(@{ Run = $true; On = $false; ClientId = ''; Activity = $null; Ver = 0; Status = 'off'; Pid = $PID; CancelLogin = $false })
$script:online = @{ clientId = ''; guildId = ''; invite = ''; news = @() }
$script:discInvite = ''; $script:discWidgetAt = [datetime]::MinValue
function Load-OnlineConfig {
    $o = Read-Json $OnlineFile
    if (-not $o) { $o = Read-Json (Join-Path $AppDir 'stellar_online.json') }
    $script:online = Convert-OnlineConfig $o
    $script:DC.ClientId = $script:online.clientId
}
function Refresh-Online {
    if (Test-Job 'online') { return }
    Start-Bg 'online' { param($u) Get-OnlineConfig $u } @(Get-UpdateBase) {
        param($r)
        if (-not $r) { return }
        $script:online = $r; $script:DC.ClientId = $r.clientId
        $n = @($r.news)
        if ($n.Count) {
            $id = $n[0].date + ' ' + $n[0].title
            if ($script:cfg.lastNews -ne $id) {
                if ($script:cfg.lastNews) { Toast 'Novità di Stellar' $n[0].title 'info' 'update' }
                $script:cfg.lastNews = $id; Save-Soon
            }
        }
        if ($script:page -eq 'Disc') { Render-Discord; Load-Widget }
    }
}
function Update-Presence {
    $d = $script:cfg.discord
    $game = $null; $t = $null
    if ($script:state -eq 'game' -and $script:cur) {
        $game = $script:cur.Name
        if ($script:sessionStart) { $t = [long]($script:sessionStart.ToUniversalTime() - [datetime]'1970-01-01').TotalSeconds }
    }
    $script:DC.Activity = New-DiscordActivity $game $t ([bool]$d.showGame)
    $script:DC.Ver = [int]$script:DC.Ver + 1
    $script:DC.On = [bool]$d.presence
    if ($script:DC.On -and -not (Test-Job 'discord')) { Start-Bg 'discord' { param($DC) Invoke-DiscordLoop $DC } @(, $script:DC) $null }
}
function Update-DiscordStatus {
    $lblDiscPresence.Text = $(if (-not $script:cfg.discord.presence) { '' } elseif (-not $script:online.clientId) { 'Si attiva appena il collegamento ufficiale è pronto.' } else {
        switch ([string]$script:DC.Status) { 'ok' { 'Attivo: Discord mostra il tuo stato.' } 'refused' { 'Discord ha rifiutato il collegamento. Riprovo ogni minuto.' } default { 'In attesa dell''app Discord sul PC. Se è chiusa, aprila: Stellar si collega da solo.' } } })
    $lblDiscPresence.Visibility = $(if ($lblDiscPresence.Text) { 'Visible' } else { 'Collapsed' })
}
function Render-Discord {
    $d = $script:cfg.discord
    $ready = [bool]$script:online.clientId
    $cardDiscSetup.Visibility = $(if ($ready) { 'Collapsed' } else { 'Visible' })
    $linked = [bool]$d.id
    $lblDiscName.Text = $(if ($linked) { [string]$d.name } else { 'Non collegato' })
    $busy = Test-Job 'disc-login'
    $lblDiscInfo.Text = $(if ($busy) { 'Conferma nella pagina di Discord che si è aperta nel browser.' } elseif ($linked) { 'Stellar conosce solo il tuo nome e la tua immagine.' } else { 'L''accesso avviene sul sito di Discord. Stellar non vede mai la tua password.' })
    $btnDiscLogin.Visibility = $(if ($linked) { 'Collapsed' } else { 'Visible' })
    $btnDiscLogin.IsEnabled = ($ready -or $busy)
    $btnDiscLogin.Content = $(if ($busy) { 'Annulla' } else { 'Collega Discord' })
    $btnDiscLogout.Visibility = $(if ($linked) { 'Visible' } else { 'Collapsed' })
    $discAvatar.Fill = $null
    if ($linked -and [string]$d.id -match '^\d+$' -and [string]$d.avatar -match '^[A-Za-z0-9_]+$') {
        $bmp = Get-Bitmap "https://cdn.discordapp.com/avatars/$($d.id)/$($d.avatar).png?size=64" $null
        if ($bmp) { $discAvatar.Fill = New-Object Windows.Media.ImageBrush -ArgumentList $bmp }
    }
    $spDiscRows.Children.Clear()
    [void](Add-SetRow $spDiscRows 'Mostra lo stato di Stellar su Discord' 'Sul tuo profilo compare Stellar Launcher. Serve l''app Discord aperta sul PC.' $d.presence { param($s, $e) $script:cfg.discord.presence = [bool]$s.IsChecked; Save-Config; Update-Presence; Update-DiscordStatus })
    [void](Add-SetRow $spDiscRows 'Mostra il nome del gioco' 'Spento, gli altri vedono solo In partita.' $d.showGame { param($s, $e) $script:cfg.discord.showGame = [bool]$s.IsChecked; Save-Config; Update-Presence } $true)
    Update-DiscordStatus
    $spNews.Children.Clear()
    $first = $true
    foreach ($n in @($script:online.news)) {
        if (-not $n) { continue }
        $sp = New-Object Windows.Controls.StackPanel; $sp.Margin = $(if ($first) { '0' } else { '0,16,0,0' }); $first = $false
        $when = $n.date; try { $when = [datetime]::ParseExact($n.date, 'yyyy-MM-dd', $null).ToString('d MMMM yyyy', [Globalization.CultureInfo]::GetCultureInfo('it-IT')) } catch {}
        [void]$sp.Children.Add((New-Text $when 11 '#7F739A'))
        $t = New-Text $n.title 14 '#FFFFFF' 'SemiBold'; $t.TextWrapping = 'Wrap'; $t.Margin = '0,2,0,2'; [void]$sp.Children.Add($t)
        if ($n.text) { $x = New-Text $n.text 12 '#AFA3C7'; $x.TextWrapping = 'Wrap'; [void]$sp.Children.Add($x) }
        if ($n.url) { $b = New-Object Windows.Controls.Button; $b.Style = $win.Resources['BtnLink']; $b.Content = 'Leggi tutto'; $b.HorizontalAlignment = 'Left'; $b.Tag = $n.url; $b.Add_Click({ param($s, $e) Start-Process ([string]$s.Tag) }); [void]$sp.Children.Add($b) }
        [void]$spNews.Children.Add($sp)
    }
    if ($first) { [void]$spNews.Children.Add((New-Text 'Nessuna novità per ora.' 12 '#7F739A')) }
}
function Load-Widget {
    $script:discInvite = [string]$script:online.invite
    $btnDiscJoin.Visibility = $(if ($script:discInvite) { 'Visible' } else { 'Collapsed' })
    if (-not $script:online.guildId) {
        $lblDiscOnline.Text = ''; $wpDiscMembers.Children.Clear()
        $lblDiscServerInfo.Text = $(if ($script:discInvite) { 'Entra per parlare con gli altri giocatori, segnalare problemi e proporre idee.' } else { 'Il server della comunità non è ancora collegato.' })
        return
    }
    if (((Get-Date) - $script:discWidgetAt).TotalSeconds -lt 60 -or (Test-Job 'widget')) { return }
    $script:discWidgetAt = Get-Date
    $lblDiscServerInfo.Text = 'Leggo chi è online...'
    Start-Bg 'widget' { param($id) Get-DiscordWidget $id } @($script:online.guildId) {
        param($r)
        $wpDiscMembers.Children.Clear()
        if (-not $r -or -not $r.Ok) { $lblDiscOnline.Text = ''; $lblDiscServerInfo.Text = $(if ($r) { $r.Error } else { 'Discord non risponde in questo momento.' }); return }
        $lblDiscServer.Text = $r.Name; $lblDiscOnline.Text = "$($r.Online) online"
        $lblDiscServerInfo.Text = $(if (@($r.Members).Count) { '' } else { 'Nessuno online in questo momento.' })
        foreach ($m in @($r.Members)) {
            if (-not $m) { continue }
            $sp = New-Object Windows.Controls.StackPanel; $sp.Orientation = 'Horizontal'; $sp.Margin = '0,0,14,6'
            $dot = New-Object Windows.Shapes.Ellipse; $dot.Width = 7; $dot.Height = 7; $dot.Margin = '0,0,6,0'; $dot.VerticalAlignment = 'Center'
            $dot.Fill = Brush $(switch ($m.status) { 'online' { '#00D26A' } 'idle' { '#FFB547' } 'dnd' { '#FF4D4D' } default { '#4A4260' } })
            [void]$sp.Children.Add($dot)
            [void]$sp.Children.Add((New-Text ($m.name + $(if ($m.game) { " gioca a $($m.game)" } else { '' })) 12 '#E6DEF7'))
            [void]$wpDiscMembers.Children.Add($sp)
        }
        if (-not $script:discInvite -and $r.Invite -match '^https://(discord\.gg|discord\.com/invite)/') { $script:discInvite = $r.Invite; $btnDiscJoin.Visibility = 'Visible' }
    }
}
function Connect-Discord {
    if (Test-Job 'disc-login') { $script:DC.CancelLogin = $true; return }
    if (-not $script:online.clientId) { return }
    $script:DC.CancelLogin = $false
    Start-Bg 'disc-login' { param($id, $port, $DC) Invoke-DiscordLogin $id $port $DC } @($script:online.clientId, $DiscordPort, $script:DC) {
        param($r)
        if ($r -and $r.Ok) {
            $script:cfg.discord.id = $r.Id; $script:cfg.discord.name = $r.Name; $script:cfg.discord.avatar = $r.Avatar; Save-Config
            Write-Event 'Account Discord collegato' 'ok'
            Toast 'Discord collegato' "Ciao $($r.Name)" 'ok' 'ok'
            [void]$win.Activate()
        } elseif ($r -and $r.Error -ne 'annullato') { Write-Event "Discord non collegato: $($r.Error)" 'warn'; Toast 'Discord non collegato' $r.Error 'warn' }
        Render-Discord
    }
    Render-Discord
}
function Disconnect-Discord {
    $script:cfg.discord.id = ''; $script:cfg.discord.name = ''; $script:cfg.discord.avatar = ''; Save-Config
    Write-Event 'Account Discord scollegato' 'info'
    Render-Discord
}

# ---------------------------------------------------------------- BACKUP AUTOMATICO, CONTROLLO DEI FILE, RAPPORTO ERRORI
$script:autoState = ''
function Update-AutoBackupUi {
    $a = $script:cfg.autoBackup
    $chkAutoBackup.IsChecked = [bool]$a.on
    $txtAutoDir.Text = [string]$a.dir
    $last = Parse-Date $a.last
    $lblAutoState.Text = $(if ($script:autoState) { $script:autoState } elseif ($last) { 'Ultima copia automatica ' + (Fmt-Ago $last) + ' alle ' + $last.ToString('HH:mm') + '.' } else { 'Nessuna copia automatica ancora.' })
}
function Set-AutoDir($d) {
    $d = ([string]$d).Trim().Trim('"').TrimEnd('\')
    if ($d -and $d -notmatch '^(\\\\[^\\]+\\[^\\]+|[A-Za-z]:\\)') { Toast 'Cartella non valida' 'Scrivi un percorso completo, per esempio \\server\Stellar\Backup' 'warn'; Update-AutoBackupUi; return $false }
    if ($d -ne [string]$script:cfg.autoBackup.dir) { $script:cfg.autoBackup.dir = $d; $script:autoState = ''; Save-Config }
    return $true
}
function Run-AutoBackup($force) {
    $a = $script:cfg.autoBackup
    if (-not $a.dir) { if ($force) { Toast 'Manca la cartella' 'Scrivi o scegli prima dove salvare le copie.' 'warn' }; return }
    if (Test-Job 'autobackup') { return }
    if (-not $force) {
        if (-not $a.on -or $script:state -ne 'ready') { return }
        $last = Parse-Date $a.last
        if ($last -and ((Get-Date) - $last).TotalHours -lt 20) { return }
    }
    if ($force) { Save-Config; Save-Stats; Save-Sessions; $script:autoState = 'Copia in corso...'; Update-AutoBackupUi }
    $script:autoForced = [bool]$force
    Start-Bg 'autobackup' { param($root, $v) Invoke-AutoBackup $root $v 14 } @([string]$a.dir, $AppVersion) {
        param($r)
        if ($r -and $r.Ok) {
            $script:cfg.autoBackup.last = (Get-Date).ToUniversalTime().ToString('o'); Save-Config
            $script:autoState = ''
            Write-Event "Backup automatico fatto ($($r.Count) file)" 'ok'
            if ($script:autoForced) { Toast 'Copia fatta' $r.Dir 'ok' 'ok' }
        } else {
            $off = ($r -and $r.Offline)
            $script:autoState = $(if ($off) { 'Il server non risponde: riprovo più tardi.' } else { 'Ultima prova non riuscita: ' + $(if ($r) { $r.Error } else { 'errore sconosciuto' }) })
            Write-Log ("Backup automatico: " + $script:autoState) 'warn'
            if ($script:autoForced) { Toast 'Copia non riuscita' $script:autoState 'warn' }
        }
        Update-AutoBackupUi
    }
}
$autoTimer = New-Object Windows.Threading.DispatcherTimer
$autoTimer.Interval = [TimeSpan]::FromMinutes(45)
$autoTimer.Add_Tick({ Run-AutoBackup $false })

function Check-Integrity($show) {
    if (Test-Job 'integrity') { return }
    $script:integrityShow = [bool]$show
    if ($show) { $lblIntegrity.Text = 'Controllo in corso...' }
    # da solo non va su Internet se il controllo aggiornamenti è spento
    $u = $(if ($show -or $script:cfg.autoUpdate) { Get-UpdateBase } else { '' })
    Start-Bg 'integrity' { param($d, $v, $u) Invoke-IntegrityCheck $d $v $u } @($AppDir, $AppVersion, $u) {
        param($r)
        $btnRepair.Visibility = 'Collapsed'
        if (-not $r -or $r.State -eq 'unknown') { $lblIntegrity.Text = 'Impronte di questa versione non disponibili: il controllo non si può fare adesso.'; return }
        if ($r.State -eq 'ok') { $lblIntegrity.Text = 'Tutti i file sono integri.'; if ($script:integrityShow) { Toast 'File integri' 'Il programma è completo e non modificato.' 'ok' 'ok' }; return }
        $lblIntegrity.Text = 'File mancanti o modificati: ' + (@($r.Bad) -join ', ')
        $btnRepair.Visibility = 'Visible'
        Write-Event ('File del programma mancanti o modificati: ' + (@($r.Bad) -join ', ')) 'warn'
        Toast 'Alcuni file di Stellar sono cambiati' 'In Impostazioni, Aggiornamenti, premi Ripara per rimetterli a posto.' 'warn' 'err'
    }
}
function Repair-Install {
    if ($script:state -ne 'ready') { Toast 'Chiudi prima il gioco' '' 'warn'; return }
    if (Test-Job 'upd-dl') { return }
    $lblIntegrity.Text = 'Scarico i file originali...'
    Start-Bg 'upd-man' { param($u) Get-RemoteManifest $u } @(Get-UpdateBase) {
        param($m)
        if (-not $m) { $lblIntegrity.Text = 'GitHub non risponde: riprova più tardi.'; return }
        if (([string]$m.version) -ne $AppVersion -and -not (Test-NewerVersion $m.version $AppVersion)) { $lblIntegrity.Text = "Su GitHub c'è la $($m.version), più vecchia della tua: per riparare reinstalla dallo ZIP."; return }
        $script:remote = $m; Do-Update
    }
}
function Make-Report {
    try {
        $f = New-ErrorReport $AppVersion @($env:USERNAME, $env:COMPUTERNAME, $script:cfg.steamName, $script:cfg.discord.name)
        Start-Process explorer.exe ('/select,"' + $f + '"')
        Toast 'Rapporto creato' 'Si è aperta la cartella. Rileggilo e mandalo tu a chi ti aiuta.' 'ok' 'ok'
    } catch { Write-Event "Rapporto non creato: $_" 'err' }
}

# ---------------------------------------------------------------- COLLEGAMENTO DEI PULSANTI
# Barra in alto
$btnMin.Add_Click({ $win.WindowState = 'Minimized' })
$btnMax.Add_Click({ Toggle-Max })
$btnClose.Add_Click({ $win.Close() })
$btnBell.Add_Click({ Render-NotifPanel; $script:unseen = 0; $bellBadge.Visibility = 'Collapsed'; Open-Popup $pnlNotif })
$btnNotifClear.Add_Click({ $script:notifs.Clear(); Render-NotifPanel })
$btnQuick.Add_Click({ Build-Quick; Open-Popup $pnlQuick })
$btnQuickAll.Add_Click({ Close-Popups; Show-Page 'Set' })
$popScrim.Add_MouseLeftButtonDown({ Close-Popups })
$btnUpdIcon.Add_Click({ if ($script:remote -and (Test-NewerVersion $script:remote.version $AppVersion)) { Ask-Update } else { Show-Page 'Set'; Check-Update $false } })
$profileBox.Add_MouseLeftButtonUp({ Show-Profile })
# Home
$btnChange.Add_Click({ Show-GamePicker })
$heroPrev.Add_Click({ Move-Hero -1 })
$heroNext.Add_Click({ Move-Hero 1 })
$btnStart.Add_Click({ if ($script:state -eq 'wait') { Finish-Game 'Avvio annullato.' } else { Open-Launch $null } })
$btnLibHome.Add_Click({ Show-Page 'Lib' })
$btnFav.Add_Click({ Toggle-Fav $script:selected })
$btnProfileHome.Add_Click({ if (Is-Installed $script:selected) { Show-Page 'Lib'; Open-Detail $script:selected } else { Show-Page 'Opt' } })
$btnSeeAll.Add_Click({ Show-Page 'Lib' })
$btnUpdHome.Add_Click({ Ask-Update })
$btnHistory.Add_Click({ Show-History })
$btnLogAll.Add_Click({ Render-NotifPanel; $script:unseen = 0; $bellBadge.Visibility = 'Collapsed'; Open-Popup $pnlNotif })
$btnLaunchHide.Add_Click({ Hide-LaunchOverlay })
# Libreria
$txtSearch.Add_TextChanged({ $lblSearchHint.Visibility = $(if ($txtSearch.Text) { 'Collapsed' } else { 'Visible' }); $script:searchDue = Get-Date; After 220 { if (((Get-Date) - $script:searchDue).TotalMilliseconds -ge 200) { Render-Library } } })
foreach ($b in @($sName, $sHours, $sRecent)) { $b.Add_Click({ param($s, $e) $script:cfg.sort = $s.Tag; Save-Soon; Render-Library }) }
foreach ($b in @($vGrid, $vList)) { $b.Add_Click({ param($s, $e) $script:cfg.view = $s.Tag; Save-Soon; $script:libEnter = $true; Render-Library }) }
foreach ($b in @($fAll, $fTodo, $fFav, $fRecent, $fSteam, $fEpic, $fGog, $fXbox, $fEa, $fUbi, $fManual)) { $b.Add_Click({ param($s, $e) $script:cfg.filter = $s.Tag; Save-Soon; $script:libEnter = $true; $svLib.ScrollToTop(); Render-Library }) }
$sldCover.Value = [double]$script:cfg.coverSize
$sldCover.Add_ValueChanged({ param($s, $e)
    $script:cfg.coverSize = [int]$s.Value; Fit-Cards; $script:coverDue = Get-Date
    # a movimento finito ricarico le immagini alla misura giusta, altrimenti ingrandite sarebbero sfocate
    After 400 { if ($script:coverDue -and ((Get-Date) - $script:coverDue).TotalMilliseconds -ge 380) { $script:coverDue = $null; Save-Soon; Render-Library } }
})
$svLib.Add_SizeChanged({ param($s, $e) if ($e.WidthChanged) { Fit-Cards } })
$svLib.Add_ScrollChanged({ if ($script:libQueue.Count -and $svLib.VerticalOffset + $svLib.ViewportHeight -gt $svLib.ExtentHeight - 700) { Add-LibMore 18 } })
$btnScan.Add_Click({ Start-Scan $true })
$btnAddGame.Add_Click({ Add-ManualGame })
$btnSteamLink.Add_Click({ Show-Stores })
$btnDetailClose.Add_Click({ Close-Detail })
$detailScrim.Add_MouseLeftButtonDown({ Close-Detail })
$btnDStart.Add_Click({ $g = $script:libSel; Close-Detail; Start-Game $g $true })
$btnDInstall.Add_Click({ Install-Game $script:libSel })
$btnDPlain.Add_Click({ $g = $script:libSel; Close-Detail; Start-Game $g $false })
$btnDSelect.Add_Click({ Select-Game $script:libSel; Close-Detail; Show-Page 'Home' })
$btnDFav.Add_Click({ Toggle-Fav $script:libSel; Fill-Detail $script:libSel })
$btnDCover.Add_Click({ Pick-Cover $script:libSel })
$btnDFolder.Add_Click({ Open-GameFolder $script:libSel })
$btnDVerify.Add_Click({ $id = Get-SteamAppId $script:libSel; if ($id) { Open-Uri "steam://validate/$id" 'Steam' } elseif ($script:libSel.Source -eq 'Epic') { Open-Uri 'com.epicgames.launcher://library' 'Epic Games' } })
$btnDStore.Add_Click({ $id = Get-SteamAppId $script:libSel; if ($id) { Open-Uri "steam://store/$id" 'Steam' "https://store.steampowered.com/app/$id" } elseif ($script:libSel.Source -eq 'Epic') { Open-Uri 'com.epicgames.launcher://store' 'Epic Games' 'https://store.epicgames.com' } })
$btnDUninstall.Add_Click({ $g = $script:libSel; if ($g.Source -eq 'Manuale') { Close-Detail; Remove-Manual $g } else { Uninstall-Game $g } })
# Finestra AVVIA GIOCO
$btnLaunchBack.Add_Click({ Close-Launch; Show-Page 'Home' })
$launchScrim.Add_MouseLeftButtonDown({ Close-Launch })
$txtLaunchSearch.Add_TextChanged({ $script:launchDue = Get-Date; After 180 { if (((Get-Date) - $script:launchDue).TotalMilliseconds -ge 165 -and $launchLayer.Visibility -eq 'Visible') { Render-Launch } } })
$btnLOpt.Add_Click({ Start-FromLaunch $true })
$btnLPlain.Add_Click({ Start-FromLaunch $false })
$btnLaunchOpts.Add_Click({ Close-Launch; Show-Page 'Opt' })
$btnLaunchScan.Add_Click({ Start-Scan $true })
$btnLaunchAdd.Add_Click({ Add-ManualGame })
# Ottimizzazioni
$btnProfMax.Add_Click({ Apply-Profile 'max' })
$btnProfBal.Add_Click({ Apply-Profile 'bal' })
$btnProgPick.Add_Click({ Show-ProcPicker })
$btnProgSave.Add_Click({ Save-ProgForm })
$btnProgCancel.Add_Click({ $script:progEdit = -1; $txtProgName.Text = ''; $lblProgMsg.Text = ''; Render-ProgForm })
$btnRestorePt.Add_Click({
    Show-Dialog 'Creare un punto di ripristino?' 'Windows chiede il permesso di amministratore. Ci vuole qualche minuto e Windows ne crea al massimo uno ogni 24 ore: se ne esiste già uno recente non ne fa un altro.' 'Crea' {
        $cmd = "Enable-ComputerRestore -Drive '$env:SystemDrive\'; Checkpoint-Computer -Description 'Stellar Launcher' -RestorePointType MODIFY_SETTINGS"
        try {
            Start-Process powershell.exe -Verb RunAs -WindowStyle Hidden -ArgumentList "-NoProfile -ExecutionPolicy Bypass -Command `"$cmd`""
            Write-Event 'Richiesta di punto di ripristino inviata a Windows (controlla in Protezione sistema)' 'info'
        } catch { Write-Event 'Punto di ripristino annullato' 'warn' }
    } $null
})
$btnRestoreNow.Add_Click({
    if ($script:state -ne 'ready') { return }
    $o = Read-Json $StateFile
    $st = $(if ($o) { ConvertTo-Hash $o } else { $null })
    $script:turbo = $null; if ($script:turboSwitch) { $script:turboSwitch.IsChecked = $false }
    if (-not $st -or -not $st.restore) { Clear-RestoreState; Toast 'Niente da ripristinare' 'Le impostazioni sono già quelle di prima.' 'ok'; Update-ProfileCards; return }
    Start-Bg 'restore' { param($r) Invoke-Restore $r $false; Clear-RestoreState; $true } @(, $st.restore) {
        param($x) Update-ProfileCards; Toast 'Impostazioni ripristinate' 'Controlla il registro per i dettagli.' 'ok' 'ok'
    }
})
# Strumenti, PC, FPS
$btnTopRefresh.Add_Click({ Refresh-Top })
$btnPcRefresh.Add_Click({ Load-PcInfo $true })
$btnServices.Add_Click({ Start-Process 'services.msc' })
$btnFpsStart.Add_Click({ Start-Fps })
$btnFpsStop.Add_Click({ Stop-Fps $false })
$btnFpsPick.Add_Click({
    $dlg = New-Object Microsoft.Win32.OpenFileDialog
    $dlg.Filter = 'PresentMon (PresentMon*.exe)|PresentMon*.exe|Programmi (*.exe)|*.exe'
    $dlg.Title = 'Scegli PresentMon'
    if ($dlg.ShowDialog()) { $script:cfg.presentMon = $dlg.FileName; Save-Config; Update-FpsPage; Write-Event "PresentMon impostato: $($dlg.FileName)" 'ok' }
})
$btnFpsGet.Add_Click({ Start-Process 'https://github.com/GameTechDev/PresentMon/releases' })
$btnAltGameBar.Add_Click({ Open-Uri 'ms-gamebar:' 'Xbox Game Bar' })
$btnAltSteam.Add_Click({ Open-Uri 'steam://settings/ingame' 'Steam' })
# Cloud e backup
foreach ($b in @($btnBackup, $btnBackup2)) { $b.Add_Click({ [void](Create-Backup $false) }) }
foreach ($b in @($btnRestore, $btnRestore2)) { $b.Add_Click({ Show-RestoreBackup }) }
$btnBackupDir.Add_Click({ Pick-BackupDir })
$btnOneDrive.Add_Click({
    if ($env:OneDrive -and (Test-Path -LiteralPath $env:OneDrive)) {
        Show-Dialog 'Backup su OneDrive' "Uso la cartella $env:OneDrive\StellarBackup per i backup? Così vanno anche nel cloud." 'Usa OneDrive' {
            $script:cfg.backupDir = Join-Path $env:OneDrive 'StellarBackup'; Save-Config; Update-BackupLabels; Refresh-SettingsPage
        } $null
    } else { Start-Process 'https://onedrive.live.com' }
})
# Discord
$btnDiscLogin.Add_Click({ Connect-Discord })
$btnDiscLogout.Add_Click({ Disconnect-Discord })
$btnDiscOpen.Add_Click({ Open-Uri 'discord://' 'Discord' 'https://discord.com/app' })
$btnDiscJoin.Add_Click({ if ($script:discInvite) { Start-Process $script:discInvite } })
# Impostazioni
$chkAutoBackup.Add_Click({
    $on = [bool]$chkAutoBackup.IsChecked
    if ($on -and (-not (Set-AutoDir $txtAutoDir.Text) -or -not $script:cfg.autoBackup.dir)) { Toast 'Manca la cartella' 'Scrivi o scegli prima dove salvare le copie.' 'warn'; $chkAutoBackup.IsChecked = $false; return }
    $script:cfg.autoBackup.on = $on; Save-Config
    if ($on) { Run-AutoBackup $true }
})
$txtAutoDir.Add_LostFocus({ [void](Set-AutoDir $txtAutoDir.Text) })
$btnAutoNow.Add_Click({ if (Set-AutoDir $txtAutoDir.Text) { Run-AutoBackup $true } })
$btnAutoPick.Add_Click({
    $fb = New-Object System.Windows.Forms.FolderBrowserDialog
    $fb.Description = 'Dove salvare le copie automatiche (per esempio la cartella Backup del server di casa)'
    if ($fb.ShowDialog() -eq 'OK') { [void](Set-AutoDir $fb.SelectedPath); Update-AutoBackupUi }
})
$btnIntegrity.Add_Click({ Check-Integrity $true })
$btnRepair.Add_Click({ Repair-Install })
$btnReport.Add_Click({ Make-Report })
$btnSetScan.Add_Click({ Start-Scan $true })
$btnAddDir.Add_Click({ Add-ScanDir })
$chkAutoUpdate.Add_Click({ $script:cfg.autoUpdate = [bool]$chkAutoUpdate.IsChecked; Save-Config })
$txtUpdateUrl.Add_LostFocus({
    $u = $txtUpdateUrl.Text.Trim()
    if ($u -and $u -notmatch '^https://') { Toast 'Indirizzo non valido' 'Deve iniziare con https://' 'warn'; $txtUpdateUrl.Text = Get-UpdateBase; return }
    if ($u -ne [string]$script:cfg.updateUrl) { $script:cfg.updateUrl = $u; Save-Config }
})
$btnCheckUpdate.Add_Click({ Check-Update $false })
$btnUpdDownload.Add_Click({ Update-FromDownload })
$btnRollback.Add_Click({ Show-Rollback })
$btnOpenLog.Add_Click({ if (Test-Path -LiteralPath $LogFile) { Start-Process notepad.exe ('"' + $LogFile + '"') } })
$btnOpenData.Add_Click({ Start-Process explorer.exe ('"' + $DataDir + '"') })

# Tastiera: Esc chiude ciò che è aperto, Ctrl+F cerca in libreria
$win.Add_PreviewKeyDown({
    param($s, $e)
    if ($e.Key -eq 'Escape') {
        if ($dlgLayer.Visibility -eq 'Visible') { Close-Dialog; $e.Handled = $true }
        elseif ($launchLayer.Visibility -eq 'Visible') { Close-Launch; $e.Handled = $true }
        elseif ($pnlNotif.Visibility -eq 'Visible' -or $pnlQuick.Visibility -eq 'Visible') { Close-Popups; $e.Handled = $true }
        elseif ($detailLayer.Visibility -eq 'Visible') { Close-Detail; $e.Handled = $true }
        elseif ($launchOv.Visibility -eq 'Visible') { Hide-LaunchOverlay; $e.Handled = $true }
    } elseif ($e.Key -eq 'F' -and ([Windows.Input.Keyboard]::Modifiers -band [Windows.Input.ModifierKeys]::Control)) {
        Show-Page 'Lib'; [void]$txtSearch.Focus(); $e.Handled = $true
    } elseif ($e.Key -eq 'F11') { Toggle-Max; $e.Handled = $true }
})
$win.Add_Activated({
    $script:idle = $false
    Update-Timers
    # tornando su Stellar controllo se nel frattempo è stato installato o tolto qualcosa (solo i negozi cambiati)
    if ($script:opened -and $script:state -eq 'ready' -and $script:lastScan -ne [datetime]::MinValue -and ((Get-Date) - $script:lastScan).TotalSeconds -gt 60) { After 600 { Start-Scan $false } }
})
$win.Add_Deactivated({ Update-Timers })

# ---------------------------------------------------------------- APERTURA E CHIUSURA
$win.Add_ContentRendered({
    if ($script:opened) { return }
    $script:opened = $true
    Anim $win $OpacityDP 1 350 0
    Anim $rootShift $TyDP 0 350 14
    Anim $sideShift $TxDP 0 350 -26
    $i = 6; foreach ($c in @($homeRightCol.Children) + @($perfGrid.Children)) { Enter-Stagger $c $i; $i += 2 }
    if ($script:cfg.anim -and $script:cfg.titles) { Set-HeroTitle $HeroTitles[$script:titleIx] $true }
    if ($script:cfg.anim) {
        $a = New-Object Windows.Media.Animation.DoubleAnimation
        $a.From = [double]0.0; $a.To = [double]0.9; $a.Duration = New-Object Windows.Duration ([TimeSpan]::FromMilliseconds(700)); $a.AutoReverse = $true; $a.BeginTime = ([TimeSpan]::FromMilliseconds(250))
        $logoGlow.BeginAnimation([Windows.Media.Effects.DropShadowEffect]::OpacityProperty, $a)
    }
    $ms = [int]$script:swStart.ElapsedMilliseconds
    $u = $script:cfg.usage
    $u.opens = [int]$u.opens + 1
    $u.lastOpenMs = $ms
    $u.avgOpenMs = $(if ([double]$u.avgOpenMs -gt 0) { [math]::Round(([double]$u.avgOpenMs * 4 + $ms) / 5) } else { $ms })
    Write-Log ("Interfaccia pronta in {0} ms" -f $ms) 'info'
    try { $src = [Windows.PresentationSource]::FromVisual($win); if ($src) { $script:dpi = [math]::Max(1.0, $src.CompositionTarget.TransformToDevice.M11) } } catch {}
    $idleTimer.Start()
    After 400 { Start-Deferred }
})
# Lavori che partono dopo che la finestra è già visibile, così l'apertura resta veloce
function Start-Deferred {
    Init-Counters
    Start-GpuLoop
    Load-SteamData
    After 1200 { Start-Scan $false }
    After 1500 { Load-PcInfo $false }
    if ($script:cfg.autoUpdate) { After 3000 { Check-Update $true }; After 6000 { $script:onlineAsked = $true; Refresh-Online } }
    After 5000 { Start-Bg 'snapshot' { New-DataSnapshot } @() $null }
    After 9000 { Check-Integrity $false }
    After 12000 { Run-AutoBackup $false; $autoTimer.Start() }
    After 15000 { if ($script:state -eq 'ready') { Free-Memory $false } }
    Save-Soon
}
# Nella barra delle applicazioni Stellar si presenta con nome e icona propri (AppId uguale a quello dell'installer)
$win.Add_SourceInitialized({
    try {
        $script:taskHwnd = (New-Object Windows.Interop.WindowInteropHelper $win).Handle
        $cmd = '"{0}\System32\wscript.exe" "{1}"' -f $env:WINDIR, (Join-Path $AppDir 'Avvia_Stellar.vbs')
        [Stellar.Native]::SetTaskbar($script:taskHwnd, 'Pietrothegamer.StellarLauncher', $cmd, 'Stellar Launcher', ((Join-Path $AppDir 'Stellar.ico') + ',0'))
    } catch { Write-Log "Icona nella barra delle applicazioni non impostata: $_" 'warn' }
})
$win.Add_Closing({
    param($s, $e)
    if ($script:reallyClose) { return }
    $e.Cancel = $true
    if ($script:state -in @('game', 'wait') -and -not $script:skipCloseAsk) {
        Show-Dialog 'Il gioco è ancora aperto' 'Se chiudi Stellar adesso le ore smettono di contare e le impostazioni del PC tornano subito come prima. Il gioco resta aperto.' 'Chiudi Stellar' {
            Finish-Game 'Stellar chiuso durante la partita.'
            $script:skipCloseAsk = $true; $win.Close()
        } $null 'Resta'
        return
    }
    Close-Popups
    if ($script:cfg.anim) {
        $a = New-Object Windows.Media.Animation.DoubleAnimation
        $a.To = [double]0.0; $a.Duration = New-Object Windows.Duration ([TimeSpan]::FromMilliseconds(200))
        $a.Add_Completed({ $script:reallyClose = $true; $win.Close() })
        $win.BeginAnimation($OpacityDP, $a)
    } else { $script:reallyClose = $true; $win.Close() }
})
$win.Add_Closed({
    try { [Stellar.Native]::SetTaskbar($script:taskHwnd, $null, $null, $null, $null) } catch {}
    try {
        $script:HW.Run = $false; $script:EN.Run = $false; $script:DC.Run = $false
        foreach ($t in @($statTimer, $sessionTimer, $gameTimer, $fpsTimer, $artTimer, $discTimer, $autoTimer, $titleTimer, $idleTimer, $script:pump)) { try { $t.Stop() } catch {} }
        if ($script:fps) { Stop-Fps $false }
        if ($script:state -in @('game', 'wait')) { Finish-Game 'Stellar chiuso.' }
        Stop-Turbo $true
        if (-not $script:noSaveOnClose) { Save-Config; Save-Stats }
        foreach ($j in @($script:jobs)) { try { [void]$j.PS.BeginStop($null, $null) } catch {} }
        try { [void]$script:pool.BeginClose($null, $null) } catch {}
        Write-Log ("Stellar chiuso. Errori nella sessione: {0}" -f $Error.Count) 'info'
        foreach ($er in @($Error | Select-Object -First 15)) { Write-Log ("  " + [string]$er) 'warn' }
    } catch {}
})
# Un errore imprevisto nell'interfaccia non deve chiudere Stellar: lo registro e lo mostro
$win.Dispatcher.Add_UnhandledException({
    param($s, $e)
    $e.Handled = $true
    Write-Log ("Errore non gestito: {0}`r`n{1}" -f $e.Exception.Message, $e.Exception.StackTrace) 'err'
    try { Toast 'Si è verificato un errore' 'Stellar continua a funzionare. Dettagli nel registro.' 'err' 'err' } catch {}
})

# ---------------------------------------------------------------- AVVIO
try {
    if (-not $script:cfg.ContainsKey('fpsAuto')) { $script:cfg.fpsAuto = $false }
    $script:stats = Load-Stats
    $script:sessions = Load-Sessions
    $script:details = Load-Names
    $script:lib = Load-LibraryFile
    foreach ($f in @($script:cfg.favs)) { if ($f) { [void]$script:favs.Add([string]$f) } }
    Update-SessionIndex
    # controllo veloce prima di mostrare qualcosa: chi non è più sul disco non compare nemmeno per un attimo
    foreach ($g in @($script:lib.scanned) + @($script:lib.manual)) { if ($g -and -not (Test-GameInstalled $g $true)) { $script:gone[[string]$g.Id] = $true } }
    Rebuild-Library
    if ($script:cfg.selectedId) { $script:selected = [pscustomobject]@{ Id = [string]$script:cfg.selectedId } }
    Sync-Selection
    $sel = $script:selected
    $logo = Join-Path $AppDir 'Stellar_Logo.png'
    if (Test-Path -LiteralPath $logo) { $bmpLogo = Get-Bitmap $logo 96; if ($bmpLogo) { $imgLogo.Source = $bmpLogo } }
    $ico = Join-Path $AppDir 'Stellar.ico'
    if (Test-Path -LiteralPath $ico) { try { $win.Icon = [Windows.Media.Imaging.BitmapFrame]::Create((New-Object Uri $ico)) } catch {} }
    # Ogni parte si prepara da sola: se una fallisce lo scrivo nel registro e la finestra si apre lo stesso
    $steps = @(
        @('bordo luminoso', { Init-Led }),
        @('novità e Discord', { Load-OnlineConfig }),
        @('ottimizzazioni', { Build-OptRows; Render-ProgForm; Render-Programs; Update-ProfileCards }),
        @('gioco in evidenza', { Select-Game $sel $true }),
        @('stato', { Set-State 'ready' }),
        @('profilo', { Update-Online }),
        @('Home', { Show-Page 'Home' }),
        @('ripristino sessione', { Resume-OrRecover })
    )
    $script:startErrors = 0
    foreach ($st in $steps) {
        try { & $st[1] } catch {
            $script:startErrors++
            Write-Log ("Avvio, parte '{0}' non riuscita: {1}`r`n{2}" -f $st[0], $_, $_.ScriptStackTrace) 'err'
        }
    }
    if ($script:startErrors -gt 0) { After 1500 { Toast 'Alcune parti non si sono caricate' 'Stellar funziona, ma qualcosa può mancare. Dettagli nel registro (Impostazioni).' 'warn' } }
    if ($script:cfg.windowMode -eq 'compact') { Set-Compact $true; $win.Width = 940; $win.Height = 720 }
    if ($Minimized) { $win.WindowState = 'Minimized'; $win.Opacity = 1; After 1500 { if (-not $script:opened) { $script:opened = $true; $script:cfg.usage.opens = [int]$script:cfg.usage.opens + 1; Start-Deferred } } }
    elseif ($script:cfg.windowMode -eq 'max') { $win.Add_SourceInitialized({ Set-Max $true }) }
    Write-Log ("Stellar {0} avviato (PowerShell {1}, preparazione in {2} ms)" -f $AppVersion, $PSVersionTable.PSVersion, $script:swStart.ElapsedMilliseconds) 'info'
    Write-Event "Stellar $AppVersion pronto" 'ok'
} catch {
    Write-Log ("Errore durante la preparazione: {0}`r`n{1}" -f $_, $_.ScriptStackTrace) 'err'
    Show-Fatal $_
    try { $script:mutex.ReleaseMutex() } catch {}
    [Environment]::Exit(1)
}

[void]$win.ShowDialog()
try { $script:mutex.ReleaseMutex() } catch {}
[Environment]::Exit(0)
