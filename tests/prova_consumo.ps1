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
T-Case 'Prestazioni, in primo piano' { Show-Page 'Perf' }
T-Case 'Home, in primo piano' { Show-Page 'Home' }
if ($null -ne (Select-String -Path (Join-Path $tRoot 'Stellar_Launcher.ps1') -Pattern 'function Update-Motion' -Quiet)) {
    T-Case 'Home, titoli e riga forzati (senza scheda video)' { $script:softRender = $false; $script:tickOn = $false; Update-Motion; if (-not $titleTimer.IsEnabled) { $titleTimer.Start(); Loop-Anim $tickX $TxDP 0 (-$script:tickW) ($script:tickW / 26.0 * 1000) $false 20 } }
    T-Case 'Finestra AVVIA GIOCO aperta' { $script:softRender = $true; $titleTimer.Stop(); $tickX.BeginAnimation($TxDP, $null); Open-Launch $null }
    T-Case 'Home, a riposo (nessuno al PC)' { Close-Launch; $script:idle = $true; Update-Timers }
}
T-Case 'Libreria aperta' { $script:idle = $false; Show-Page 'Lib' }
T-Case 'Home, senza bordo luminoso' { $script:cfg.led = $false; Show-Page 'Home'; Update-Led }
T-Case 'Impostazioni, in primo piano' { $script:cfg.led = $true; Update-Led; Show-Page 'Set' }
T-Case 'Impostazioni, senza bordo luminoso' { $script:cfg.led = $false; Update-Led }
T-Case 'Impostazioni, senza nessuna animazione' { $statusDot.BeginAnimation($OpacityDP, $null) }
T-Case 'Prestazioni, senza animazioni' { Show-Page 'Perf'; $statusDot.BeginAnimation($OpacityDP, $null) }
T-Case 'ridotto a icona' { $script:cfg.led = $true; $win.WindowState = 'Minimized' }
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
