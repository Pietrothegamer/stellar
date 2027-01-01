# Misura la memoria di Stellar a riposo e con tanti giochi. Uso: powershell -STA -File tests\prova_memoria.ps1 -Out cartella -Inst 95 -Todo 0
param([string]$Out = (Join-Path $env:TEMP 'stellar_memoria'), [string]$Root = (Split-Path $PSScriptRoot), [int]$Inst = 95, [int]$Todo = 0)
$tRoot = $Root
New-Item -ItemType Directory -Force -Path $Out | Out-Null
$env:APPDATA = Join-Path $Out 'appdata'
New-Item -ItemType Directory -Force -Path (Join-Path $env:APPDATA 'StellarLauncher') | Out-Null
$tRes = Join-Path $Out 'memoria.txt'
. (Join-Path $PSScriptRoot 'finto_steam.ps1')
[void](New-FakeSteam (Join-Path $Out 'steam') $Inst $Todo (Join-Path $env:APPDATA 'StellarLauncher\steam_names.json'))
[IO.File]::WriteAllText((Join-Path $env:APPDATA 'StellarLauncher\settings.json'), '{ "steamLinked": true }')
[IO.File]::WriteAllText($tRes, "incompleto`r`n")
$script:tLines = New-Object System.Collections.ArrayList
$script:tSteps = New-Object System.Collections.Queue
# ogni caso: preparo, aspetto, leggo la memoria. "netti" = oggetti di PowerShell e della finestra dopo una pulizia, il resto è .NET e grafica.
function T-Read($name) {
    $p = [Diagnostics.Process]::GetCurrentProcess()
    $rs = 0; try { $rs = $script:pool.GetMaxRunspaces() - $script:pool.GetAvailableRunspaces() } catch {}
    [void]$script:tLines.Add(("{0,-46} in uso {1,4:N0} MB   privati {2,4:N0} MB   oggetti {3,4:N0} MB   schede {6}  lavori {4}  giochi {5}" -f $name, ($p.WorkingSet64 / 1MB), ($p.PrivateMemorySize64 / 1MB), ([GC]::GetTotalMemory($false) / 1MB), $rs, @($script:Library).Count, $wpGames.Children.Count))
}
function T-Case($name, $wait, [scriptblock]$prep) { $script:tSteps.Enqueue(@{ Wait = 0; Do = $prep }); $script:tSteps.Enqueue(@{ Wait = $wait; Do = [scriptblock]::Create("T-Read '$name'") }) }
T-Case 'Home, appena aperta' 12 { }
T-Case 'Libreria' 6 { Show-Page 'Lib' }
T-Case 'Libreria, da installare' 6 { if ($Todo) { $script:cfg.filter = 'todo'; $script:tW = [Diagnostics.Stopwatch]::StartNew(); Render-Library; [void]$script:tLines.Add("pagina disegnata in $($script:tW.ElapsedMilliseconds) ms") } }
T-Case 'Libreria, scorsa fino in fondo' 5 { for ($i = 0; $i -lt 12; $i++) { $svLib.ScrollToEnd(); $win.UpdateLayout(); [Windows.Threading.Dispatcher]::CurrentDispatcher.Invoke([Action]{ }, 'Background') } }
T-Case 'Prestazioni' 8 { Show-Page 'Perf' }
T-Case 'Home, dopo il giro delle pagine' 4 { Show-Page 'Home' }
T-Case 'Home, a riposo da 30 secondi' 30 { }
T-Case 'pulizia completa' 2 { [Runtime.GCSettings]::LargeObjectHeapCompactionMode = 'CompactOnce'; [GC]::Collect(); [GC]::WaitForPendingFinalizers(); [GC]::Collect() }
T-Case 'copertine tolte' 2 { $script:imgCache = @{}; $wpGames.Children.Clear(); [GC]::Collect(); [GC]::WaitForPendingFinalizers(); [GC]::Collect() }
T-Case 'spazi di lavoro chiusi' 4 { $script:HW.Stop = $true; $script:HW.Run = $false; $script:pool.Close(); [GC]::Collect(); [GC]::WaitForPendingFinalizers(); [GC]::Collect() }
T-Case 'ridotto a icona' 6 { $win.WindowState = 'Minimized' }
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
    try { & $st.Do } catch { [void]$script:tLines.Add("ERRORE $_") }
})
$tTimer.Start()
. (Join-Path $tRoot 'Stellar_Launcher.ps1')
