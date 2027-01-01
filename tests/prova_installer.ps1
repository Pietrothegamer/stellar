# Prove dell'installer. Uso: powershell -File tests\prova_installer.ps1 [-Vera] [-Foto file.png]
# Senza -Vera lavora solo in una cartella temporanea. -Vera installa e disinstalla davvero: solo sui PC di prova.
param([switch]$Vera, [string]$Foto = '')
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot
$m = ConvertFrom-Json ([IO.File]::ReadAllText((Join-Path $root 'update.json')))
$exe = Join-Path $root "dist\Stellar_$($m.version).exe"
$files = @($m.files) + 'update.json', 'stellar_online.json'
$work = Join-Path ([IO.Path]::GetTempPath()) ('stellar inst ' + [guid]::NewGuid().ToString('N')); New-Item -ItemType Directory $work | Out-Null
$app = Join-Path $work 'app di prova'
$script:bad = 0
function Check($n, $ok) { if ($ok) { "  ok   $n" } else { $script:bad++; "  ERRORE   $n" } }
function Run($a) { $p = Start-Process -FilePath $exe -ArgumentList $a -PassThru; if (-not $p.WaitForExit(20000)) { $p.Kill(); return -1 }; return $p.ExitCode }
function Same($d) { @($files | Where-Object { -not (Test-Path "$d\$_") -or (Get-FileHash "$d\$_").Hash -ne (Get-FileHash "$root\$_").Hash }).Count -eq 0 }
$dir = '"/cartella=' + $app + '"'

Check 'installazione nuova' ((Run @('/silenzioso', $dir)) -eq 0 -and (Same $app))
Check 'nessun file provvisorio rimasto' (@(Get-ChildItem $app | Where-Object { $_.Name -match '\.(nuovo|vecchio)$' }).Count -eq 0)
[IO.File]::WriteAllText("$app\Stellar_Core.ps1", 'vecchia'); [IO.File]::WriteAllText("$app\mio.txt", 'mio')
Check 'sopra una versione vecchia' ((Run @('/silenzioso', $dir)) -eq 0 -and (Same $app) -and (Test-Path "$app\mio.txt"))
foreach ($f in $files) { [IO.File]::WriteAllText("$app\$f", 'vecchia') }
$lock = [IO.File]::Open("$app\Stellar_UI.ps1", 'Open', 'Read', 'None')
$c = Run @('/silenzioso', $dir); $lock.Dispose()
Check 'file bloccato: errore e versione di prima intatta' ($c -eq 1 -and @($files | Where-Object { [IO.File]::ReadAllText("$app\$_") -ne 'vecchia' }).Count -eq 0)
Check 'opzione sbagliata rifiutata' ((Run @('/boh')) -eq 87)
Check 'disinstallazione' ((Run @('/disinstalla', '/silenzioso', $dir)) -eq 0)
Start-Sleep -Seconds 4
Check 'tolti i file di Stellar, lasciati quelli miei' ((@(Get-ChildItem $app).Name -join ',') -eq 'mio.txt')

if ($Foto) {
    Add-Type -AssemblyName System.Windows.Forms, System.Drawing
    $as = [Reflection.Assembly]::LoadFile($exe)
    $as.GetType('Motore').GetField('Cartella').SetValue($null, (Join-Path $work 'foto')); $as.GetType('Motore').GetField('Prova').SetValue($null, $true)
    $w = [Activator]::CreateInstance($as.GetType('Finestra'), @([string]$m.version)); $w.StartPosition = 'Manual'; $w.Location = New-Object Drawing.Point -3000, -3000; $w.ShowInTaskbar = $false
    $w.Show(); [Windows.Forms.Application]::DoEvents()
    $b = New-Object Drawing.Bitmap $w.Width, $w.Height; $w.DrawToBitmap($b, (New-Object Drawing.Rectangle 0, 0, $w.Width, $w.Height)); $b.Save($Foto); $b.Dispose(); $w.Close()
}
if ($Vera) {
    $d = "$env:LOCALAPPDATA\Programs\StellarLauncher"; $k = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\StellarLauncher'
    if (Test-Path $d) { throw 'Stellar è già installato: prova vera non eseguita' }
    New-Item -ItemType Directory -Force "$env:APPDATA\StellarLauncher" | Out-Null; [IO.File]::WriteAllText("$env:APPDATA\StellarLauncher\settings.json", '{}')
    $ic = @([Environment]::GetFolderPath('Desktop'), [Environment]::GetFolderPath('Programs')) | ForEach-Object { Join-Path $_ 'Stellar Launcher.lnk' }
    Check 'installazione vera: file, icone e voce in App installate' ((Run @('/silenzioso')) -eq 0 -and (Same $d) -and (Test-Path $ic[0]) -and (Test-Path $ic[1]) -and (Get-ItemProperty $k).DisplayName -eq 'Stellar Launcher')
    $l = (New-Object -ComObject WScript.Shell).CreateShortcut($ic[0])
    Check 'icona collegata al programma' ($l.TargetPath -like '*wscript.exe' -and $l.Arguments -eq "`"$d\Avvia_Stellar.vbs`"")
    $si = (New-Object -ComObject Shell.Application).Namespace((Split-Path $ic[1])).ParseName('Stellar Launcher.lnk')
    Check 'icona con identita Stellar' ($si.ExtendedProperty('System.AppUserModel.ID') -eq 'Pietrothegamer.StellarLauncher')
    $mx = New-Object Threading.Mutex($true, 'Local\StellarLauncher3')
    Check 'con Stellar aperto si ferma' ((Run @('/silenzioso')) -eq 2)
    $mx.ReleaseMutex(); $mx.Dispose()
    Check 'disinstallazione vera: dati conservati' ((Run @('/disinstalla', '/silenzioso')) -eq 0 -and -not (Test-Path $ic[0]) -and -not (Test-Path $ic[1]) -and -not (Test-Path $k) -and (Test-Path "$env:APPDATA\StellarLauncher\settings.json"))
    Start-Sleep -Seconds 4
    Check 'cartella del programma tolta' (-not (Test-Path $d))
}
Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue
if ($script:bad) { "$($script:bad) prove non superate"; exit 1 }
'Tutte le prove superate'; exit 0
