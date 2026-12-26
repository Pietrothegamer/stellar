# Misura quanto processore usa Stellar da solo, in varie condizioni. Uso: powershell -STA -File tests\prova_consumo.ps1 -Out cartella
param([string]$Out = (Join-Path $env:TEMP 'stellar_consumo'), [string]$Root = (Split-Path $PSScriptRoot))
$tRoot = $Root
New-Item -ItemType Directory -Force -Path $Out | Out-Null
$env:APPDATA = Join-Path $Out 'appdata'
New-Item -ItemType Directory -Force -Path (Join-Path $env:APPDATA 'StellarLauncher') | Out-Null
$tRes = Join-Path $Out 'consumo.txt'
. (Join-Path $PSScriptRoot 'finto_steam.ps1')
[void](New-FakeSteam (Join-Path $Out 'steam') 40)
[IO.File]::WriteAllText($tRes, "incompleto`r`n")
$script:tLines = New-Object System.Collections.ArrayList
$script:tMs = 0.0
function T-Cpu { return [Diagnostics.Process]::GetCurrentProcess().TotalProcessorTime.TotalMilliseconds }
$script:tSteps = New-Object System.Collections.Queue
# ogni caso: preparo, aspetto 3 secondi, misuro per 6. Il valore è in percentuale di UN core.
function T-Case($name, [scriptblock]$prep) { $script:tSteps.Enqueue(@{ Wait = 0; Do = $prep }); $script:tSteps.Enqueue(@{ Wait = 3; Do = { $script:tMs = T-Cpu; $script:tW = [Diagnostics.Stopwatch]::StartNew() } }); $script:tSteps.Enqueue(@{ Wait = 6; Name = $name; Do = { } }) }
$script:tSteps.Enqueue(@{ Wait = 14; Do = { [void]$script:tLines.Add("grafica: livello $([Windows.Media.RenderCapability]::Tier -shr 16), finestra $([int]$win.ActualWidth)x$([int]$win.ActualHeight), attiva $($win.IsActive), core $([Environment]::ProcessorCount)") } })
function X-Loop($t, $dp, $a, $b, $fps) { $x = New-Object Windows.Media.Animation.DoubleAnimation $a, $b, (New-Object Windows.Duration ([TimeSpan]::FromSeconds(1.5))); $x.AutoReverse = $true; $x.RepeatBehavior = [Windows.Media.Animation.RepeatBehavior]::Forever; $x.SetValue([Windows.Media.Animation.Timeline]::DesiredFrameRateProperty, [object][int]$fps); $t.BeginAnimation($dp, $x) }
function X-Off { $heroTitleY.BeginAnimation($TyDP, $null); $heroTitle.BeginAnimation($OpacityDP, $null); $tickX.BeginAnimation($TxDP, $null) }
T-Case 'ferma, senza bordo' { $idleTimer.Stop(); $script:idle = $false; $script:cfg.titles = $false; $script:cfg.led = $false; Show-Page 'Home'; Update-Led; Update-Motion; $statTimer.Stop() }
T-Case 'solo bordo' { $script:cfg.led = $true; Update-Led; $statTimer.Stop() }
T-Case 'titolo Y 30' { $script:cfg.led = $false; Update-Led; X-Loop $heroTitleY $TyDP 0.0 -14.0 30 }
T-Case 'titolo opacita 30' { X-Off; X-Loop $heroTitle $OpacityDP 0.0 1.0 30 }
T-Case 'riga X 30' { X-Off; X-Loop $tickX $TxDP 0.0 70.0 30 }
T-Case 'titolo Y 30 con cache' { X-Off; $heroTitle.CacheMode = New-Object Windows.Media.BitmapCache; X-Loop $heroTitleY $TyDP 0.0 -14.0 30 }
T-Case 'titolo Y 30 cache senza ombra pulsante' { $script:xb = $btnStart.Template.FindName('bd', $btnStart); $script:xb.Effect = $null }
T-Case 'idem, sfondi in cache' { foreach ($k in 0..4) { $hero.Children[$k].CacheMode = New-Object Windows.Media.BitmapCache } }
T-Case 'idem, senza sfondi' { foreach ($k in 0..4) { $hero.Children[$k].Visibility = 'Collapsed' } }
T-Case 'idem, Y a 15' { X-Loop $heroTitleY $TyDP 0.0 -14.0 15 }
T-Case 'idem, finestra senza ombra' { X-Loop $heroTitleY $TyDP 0.0 -14.0 30; $script:xe = @(); $q = New-Object System.Collections.Queue; $q.Enqueue($win.Content); while ($q.Count) { $v = $q.Dequeue(); if ($v.Effect) { $script:xe += "$($v.Name)[$($v.Effect.GetType().Name) $([int]$v.ActualWidth)x$([int]$v.ActualHeight)]"; $v.Effect = $null }; for ($i = 0; $i -lt [Windows.Media.VisualTreeHelper]::GetChildrenCount($v); $i++) { $q.Enqueue([Windows.Media.VisualTreeHelper]::GetChild($v, $i)) } }; [void]$script:tLines.Add("effetti: $($script:xe -join ', ')") }
$script:tSteps.Enqueue(@{ Wait = 0; Do = { [IO.File]::WriteAllText($tRes, (($script:tLines -join "`r`n") + "`r`nFINE`r`n"), (New-Object Text.UTF8Encoding $true)); Remove-FakeSteam; $script:skipCloseAsk = $true; $win.Close() } })
Add-Type -AssemblyName PresentationFramework, WindowsBase
$tTimer = New-Object Windows.Threading.DispatcherTimer
$tTimer.Interval = [TimeSpan]::FromMilliseconds(500)
$script:tDue = $null
$tTimer.Add_Tick({
    if ($script:tSteps.Count -eq 0) { $tTimer.Stop(); return }
    $st = $script:tSteps.Peek()
    if (-not $script:tDue) { $script:tDue = (Get-Date).AddSeconds($st.Wait) }
    if ((Get-Date) -lt $script:tDue) { return }
    $script:tDue = $null; [void]$script:tSteps.Dequeue()
    if ($st.Name) {
        $v = 100.0 * ((T-Cpu) - $script:tMs) / $script:tW.ElapsedMilliseconds
        $tP = [Diagnostics.Process]::GetCurrentProcess()
        [void]$script:tLines.Add(("{0,-50} {1,6:N1}% di un core   RAM {3,4:N0} MB ({4:N0} privati){2}" -f $st.Name, $v, $(if ($v -gt 120) { '  TROPPO' } else { '' }), ($tP.WorkingSet64 / 1MB), ($tP.PrivateMemorySize64 / 1MB)))
    }
    try { & $st.Do } catch { [void]$script:tLines.Add("ERRORE $_") }
})
$tTimer.Start()
. (Join-Path $tRoot 'Stellar_Launcher.ps1')
