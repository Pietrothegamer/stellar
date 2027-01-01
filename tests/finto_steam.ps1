# Steam finto per le prove: giochi installati con cartella, programma, copertina e sfondo. Usato da prova_finestra e prova_consumo.
Add-Type -AssemblyName System.Drawing
$FakeKey = 'HKCU:\Software\Valve\Steam'
$FakeNames = @('Battlefield 6', 'Orbita Zero', 'Cometa Nera', 'Ultimo Settore', 'Vento Solare', 'Ombre di Titano', 'Rotta Polare', 'Citta Sommersa', 'Neon Rally')
function New-FakeImage($file, $w, $h, $text, $seed) {
    $r = New-Object Random $seed
    $b = New-Object Drawing.Bitmap $w, $h; $g = [Drawing.Graphics]::FromImage($b)
    $c = { [Drawing.Color]::FromArgb(255, $r.Next(20, 200), $r.Next(20, 160), $r.Next(60, 220)) }
    $br = New-Object Drawing.Drawing2D.LinearGradientBrush (New-Object Drawing.Rectangle 0, 0, $w, $h), (& $c), (& $c), 60.0
    $g.FillRectangle($br, 0, 0, $w, $h)
    for ($i = 0; $i -lt 14; $i++) { $d = $r.Next(30, [int]($w / 2)); $g.FillEllipse((New-Object Drawing.SolidBrush ([Drawing.Color]::FromArgb(50, (& $c)))), $r.Next(0, $w), $r.Next(0, $h), $d, $d) }
    if ($text) { $g.DrawString($text, (New-Object Drawing.Font 'Arial', ([single]($w / 13)), ([Drawing.FontStyle]::Bold)), [Drawing.Brushes]::White, (New-Object Drawing.RectangleF 20, ($h * 0.7), ($w - 40), ($h * 0.3))) }
    $b.Save($file, [Drawing.Imaging.ImageFormat]::Jpeg); $g.Dispose(); $b.Dispose()
}
# $owned: giochi acquistati e mai installati (uno su tre ha solo l'immagine orizzontale); $names è il file con i nomi già scaricati
function New-FakeSteam($sr, $n, $owned, $names) {
    $sa = Join-Path $sr 'steamapps'
    New-Item -ItemType Directory -Force -Path (Join-Path $sr 'config'), (Join-Path $sr 'userdata\12345\config'), (Join-Path $sa 'common') | Out-Null
    [IO.File]::WriteAllText((Join-Path $sr 'config\loginusers.vdf'), '"users" { "76561197960278073" { "PersonaName" "Prova" "MostRecent" "1" } }')
    $apps = '"9002" { "Playtime" "90" }'; $det = @{}
    for ($i = 0; $i -lt [int]$owned; $i++) {
        $id = [string](20000 + $i); $nm = "Gioco acquistato $($i + 1)"; $c = Join-Path $sr "appcache\librarycache\$id"
        New-Item -ItemType Directory -Force -Path $c | Out-Null
        if ($i % 3) { New-FakeImage (Join-Path $c $(if ($i % 3 -eq 1) { 'library_600x900.jpg' } else { 'library_capsule.jpg' })) 600 900 $nm $i } else { New-FakeImage (Join-Path $c 'header.jpg') 460 215 $nm $i }
        $apps += " `"$id`" { `"Playtime`" `"$($i * 7)`" `"LastPlayed`" `"$(if ($i) { 1700000000 + $i * 9000 } else { 0 })`" }"
        $det[$id] = @{ name = $nm; type = 'game'; desc = ''; at = (Get-Date).ToUniversalTime().ToString('o') }
    }
    if ($names) { [IO.File]::WriteAllText($names, (ConvertTo-Json $det -Depth 3)) }
    [IO.File]::WriteAllText((Join-Path $sr 'userdata\12345\config\localconfig.vdf'), ('"UserLocalConfigStore" { "Software" { "Valve" { "Steam" { "apps" { ' + $apps + ' } } } } }'))
    for ($i = 0; $i -lt $n; $i++) {
        $id = $(if ($i -eq 0) { '2807960' } else { [string](9000 + $i) }); $nm = $(if ($i -lt $FakeNames.Count) { $FakeNames[$i] } else { "Gioco numero $i" })
        $d = Join-Path $sa "common\$nm"; $c = Join-Path $sr "appcache\librarycache\$id"
        New-Item -ItemType Directory -Force -Path $d, $c | Out-Null
        [IO.File]::WriteAllText((Join-Path $d 'gioco.exe'), 'x')
        [IO.File]::WriteAllText((Join-Path $sa "appmanifest_$id.acf"), "`"AppState`" { `"appid`" `"$id`" `"name`" `"$nm`" `"StateFlags`" `"4`" `"installdir`" `"$nm`" `"buildid`" `"1`" }")
        New-FakeImage (Join-Path $c 'library_600x900.jpg') 600 900 $nm $i
        New-FakeImage (Join-Path $c 'library_hero.jpg') 1920 620 '' $i
    }
    # scaricamento mai finito: non deve comparire
    [IO.File]::WriteAllText((Join-Path $sa 'appmanifest_9999.acf'), '"AppState" { "appid" "9999" "name" "Mai scaricato" "StateFlags" "1026" "installdir" "Mai" "buildid" "0" }')
    New-Item -Path $FakeKey -Force | Out-Null; Set-ItemProperty $FakeKey SteamPath $sr
    return $sr
}
function Remove-FakeGame($sr, $id) {
    $f = Join-Path $sr "steamapps\appmanifest_$id.acf"
    $dir = [regex]::Match([IO.File]::ReadAllText($f), '"installdir"\s+"([^"]+)"').Groups[1].Value
    Remove-Item -LiteralPath $f; Remove-Item -LiteralPath (Join-Path $sr "steamapps\common\$dir") -Recurse
}
function Remove-FakeSteam { Remove-Item $FakeKey -Recurse -ErrorAction SilentlyContinue }
