# Crea dist\Stellar_<versione>.exe con Inno Setup 6 (gratuito, https://jrsoftware.org).
# Uso: powershell -ExecutionPolicy Bypass -File installer\costruisci.ps1 [-Iscc percorso\ISCC.exe]
param([string]$Iscc = "${env:ProgramFiles(x86)}\Inno Setup 6\ISCC.exe")
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot
if (-not (Test-Path $Iscc)) { throw "Inno Setup 6 non trovato: $Iscc" }
$dist = Join-Path $root 'dist'; New-Item -ItemType Directory -Force -Path $dist | Out-Null
$m = ConvertFrom-Json ([IO.File]::ReadAllText((Join-Path $root 'update.json')))
$v = [string]$m.version
if ($v -notmatch '^\d+\.\d+(\.\d+)?$') { throw "Versione non valida: $v" }
foreach ($f in $m.files) {
    if ((Get-FileHash (Join-Path $root $f) -Algorithm SHA256).Hash -ne $m.sha256.$f) { throw "Impronta diversa da update.json: $f" }
}
$elenco = Join-Path $dist 'elenco.txt'
[IO.File]::WriteAllLines($elenco, [string[]](@($m.files) + 'update.json', 'stellar_online.json'))
& $Iscc /Qp "/DVersione=$v" "/DFileElenco=$elenco" (Join-Path $PSScriptRoot 'Stellar.iss')
if ($LASTEXITCODE) { throw 'Creazione non riuscita' }
Remove-Item $elenco
$exe = Join-Path $dist "Stellar_$v.exe"
"$exe`r`nSHA-256 $((Get-FileHash $exe -Algorithm SHA256).Hash.ToLower())"
