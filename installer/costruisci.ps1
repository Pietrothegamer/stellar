# Crea dist\Stellar_<versione>.exe con il compilatore già presente in Windows (.NET Framework 4).
# Uso: powershell -ExecutionPolicy Bypass -File installer\costruisci.ps1
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot
$dist = Join-Path $root 'dist'; New-Item -ItemType Directory -Force -Path $dist | Out-Null
$m = ConvertFrom-Json ([IO.File]::ReadAllText((Join-Path $root 'update.json')))
$v = [string]$m.version
if ($v -notmatch '^\d+\.\d+(\.\d+)?$') { throw "Versione non valida: $v" }
foreach ($f in $m.files) {
    if ((Get-FileHash (Join-Path $root $f) -Algorithm SHA256).Hash -ne $m.sha256.$f) { throw "Impronta diversa da update.json: $f" }
}
$n = $v; while ($n.Split('.').Count -lt 4) { $n += '.0' }
$info = Join-Path $dist 'versione.cs'
[IO.File]::WriteAllText($info, "using System.Reflection;[assembly: AssemblyTitle(`"Installer di Stellar Launcher`")][assembly: AssemblyProduct(`"Stellar Launcher`")][assembly: AssemblyVersion(`"$n`")][assembly: AssemblyFileVersion(`"$n`")][assembly: AssemblyInformationalVersion(`"$v`")]")
$exe = Join-Path $dist "Stellar_$v.exe"
$a = @('/nologo', '/target:winexe', '/optimize+', '/codepage:65001', "/out:$exe", "/win32icon:$(Join-Path $root 'Stellar.ico')", "/win32manifest:$(Join-Path $PSScriptRoot 'app.manifest')",
       '/r:System.dll', '/r:System.Drawing.dll', '/r:System.Windows.Forms.dll')
foreach ($f in @($m.files) + 'update.json', 'stellar_online.json') { $a += "/resource:$(Join-Path $root $f),file.$f" }
& (Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe') $a (Join-Path $PSScriptRoot 'Installer.cs') $info
if ($LASTEXITCODE) { throw 'Compilazione non riuscita' }
Remove-Item $info
"$exe`r`nSHA-256 $((Get-FileHash $exe -Algorithm SHA256).Hash.ToLower())"
