# Prove dell'installer: installa e disinstalla davvero, quindi solo sui PC di prova.
# Uso: powershell -File tests\prova_installer.ps1 -Vera
param([switch]$Vera)
$ErrorActionPreference = 'Stop'
if (-not $Vera) { throw 'Installa e disinstalla davvero Stellar: aggiungi -Vera, solo su un PC di prova' }
$root = Split-Path $PSScriptRoot
$m = ConvertFrom-Json ([IO.File]::ReadAllText((Join-Path $root 'update.json')))
$exe = Join-Path $root "dist\Stellar_$($m.version).exe"
$files = @($m.files) + 'update.json', 'stellar_online.json'
$app = "$env:LOCALAPPDATA\Programs\StellarLauncher"; $dati = "$env:APPDATA\StellarLauncher"
$cv = 'HKCU:\Software\Microsoft\Windows\CurrentVersion'; $vecchia = "$cv\Uninstall\StellarLauncher"; $nuova = "$cv\Uninstall\StellarLauncher_is1"
if (Test-Path $app) { throw 'Stellar è già installato: prova non eseguita' }
$script:bad = 0
function Check($n, $ok) { if ($ok) { "  ok   $n" } else { $script:bad++; "  ERRORE   $n"; "::error::installer: $n" } }
$zitto = '/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART'
function Run($f) { $p = Start-Process -FilePath $f -ArgumentList $zitto -PassThru; $null = $p.Handle; if (-not $p.WaitForExit(60000)) { $p.Kill(); return -1 }; return $p.ExitCode }
function Same { @($files | Where-Object { -not (Test-Path "$app\$_") -or (Get-FileHash "$app\$_").Hash -ne (Get-FileHash "$root\$_").Hash }).Count -eq 0 }
$ic = @([Environment]::GetFolderPath('Desktop'), [Environment]::GetFolderPath('Programs')) | ForEach-Object { Join-Path $_ 'Stellar Launcher.lnk' }

# com'era con la 3.6.1
New-Item -ItemType Directory -Force $app, "$app\backup", $dati | Out-Null
foreach ($f in $files) { [IO.File]::WriteAllText("$app\$f", 'vecchia') }
[IO.File]::WriteAllText("$app\Disinstalla_Stellar.exe", 'x'); [IO.File]::WriteAllText("$app\backup\a.ps1", 'x'); [IO.File]::WriteAllText("$dati\settings.json", '{}')
New-Item -Force $vecchia | Out-Null; Set-ItemProperty $vecchia DisplayName 'Stellar Launcher'
if (-not (Test-Path "$cv\Run")) { New-Item "$cv\Run" | Out-Null }
Set-ItemProperty "$cv\Run" StellarLauncher 'x'

$lock = [IO.File]::Open("$app\Stellar_UI.ps1", 'Open', 'Read', 'None')
$c = Run $exe; $lock.Dispose()
Check 'file bloccato: errore e versione di prima intatta' ($c -ne 0 -and @($files | Where-Object { [IO.File]::ReadAllText("$app\$_") -ne 'vecchia' }).Count -eq 0)
$mx = New-Object Threading.Mutex($true, 'Local\StellarLauncher3')
$c = Run $exe; $mx.ReleaseMutex(); $mx.Dispose()
Check 'con Stellar aperto si ferma' ($c -ne 0 -and [IO.File]::ReadAllText("$app\Stellar_Core.ps1") -eq 'vecchia')

Check 'aggiorna una 3.6.1' ((Run $exe) -eq 0 -and (Same))
Check 'tolti disinstallatore e voce vecchi' (-not (Test-Path "$app\Disinstalla_Stellar.exe") -and -not (Test-Path $vecchia))
Check 'una voce in App installate, senza numero di versione' ((Get-ItemProperty $nuova).DisplayName -eq 'Stellar Launcher' -and -not (Get-ItemProperty $nuova).DisplayVersion)
Check 'avvio con Windows e dati non toccati' ((Get-ItemProperty "$cv\Run").StellarLauncher -eq 'x' -and (Test-Path "$dati\settings.json"))
Check 'licenza inclusa' (Test-Path "$app\LICENSE.txt")
foreach ($i in $ic) {
    $l = (New-Object -ComObject WScript.Shell).CreateShortcut($i)
    Check "icona collegata al programma: $i" ((Test-Path $i) -and $l.TargetPath -eq "$env:WINDIR\System32\wscript.exe" -and $l.Arguments -eq "`"$app\Avvia_Stellar.vbs`"")
    $si = (New-Object -ComObject Shell.Application).Namespace((Split-Path $i)).ParseName('Stellar Launcher.lnk')
    Check "icona con identita Stellar: $i" ($si.ExtendedProperty('System.AppUserModel.ID') -eq 'Pietrothegamer.StellarLauncher')
}
[IO.File]::WriteAllText("$app\Stellar_Core.ps1", 'aggiornata da Stellar'); [IO.File]::WriteAllText("$app\mio.txt", 'mio')
Check 'reinstallazione sopra' ((Run $exe) -eq 0 -and (Same) -and (Test-Path "$app\mio.txt"))

[IO.File]::WriteAllText("$app\Stellar_Core.ps1", 'aggiornata da Stellar')
$un = (Get-ItemProperty $nuova).UninstallString.Trim('"')
$mx = New-Object Threading.Mutex($true, 'Local\StellarLauncher3')
$null = Run $un; Start-Sleep 2
Check 'con Stellar aperto non disinstalla' (Test-Path "$app\Stellar_Core.ps1")
$mx.ReleaseMutex(); $mx.Dispose()
$null = Run $un
for ($t = 0; $t -lt 20 -and (Test-Path $un); $t++) { Start-Sleep -Milliseconds 500 }
Check 'disinstallazione: tolto Stellar, lasciati i file miei' ((@(Get-ChildItem $app).Name -join ',') -eq 'mio.txt')
Check 'tolte icone, voce e avvio con Windows' (-not (Test-Path $ic[0]) -and -not (Test-Path $ic[1]) -and -not (Test-Path $nuova) -and -not (Get-ItemProperty "$cv\Run").StellarLauncher)
Check 'dati conservati' (Test-Path "$dati\settings.json")
Remove-Item -LiteralPath "$app\mio.txt"

Check 'installazione nuova' ((Run $exe) -eq 0 -and (Same))
$null = Run $un
for ($t = 0; $t -lt 20 -and (Test-Path $app); $t++) { Start-Sleep -Milliseconds 500 }
Check 'cartella del programma tolta' (-not (Test-Path $app))
if ($script:bad) { "$($script:bad) prove non superate"; exit 1 }
'Tutte le prove superate'; exit 0
