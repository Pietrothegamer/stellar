# Prove del motore di Stellar (Stellar_Core.ps1), senza finestra. Funziona con Windows PowerShell 5.1.
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot
$work = Join-Path ([IO.Path]::GetTempPath()) ('stellar_test_' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Force -Path $work | Out-Null
$env:APPDATA = $work
if (-not $env:COMPUTERNAME) { $env:COMPUTERNAME = 'PC-PROVA' }
$AppDir = $root
. (Join-Path $root 'Stellar_Core.ps1')
$script:bad = 0
function Check($name, $ok) { if ($ok) { "  ok   $name" } else { $script:bad++; "  ERRORE   $name" } }
New-Item -ItemType Directory -Force -Path $DataDir, $CacheDir | Out-Null

'Impostazioni e recupero'
$script:cfg = Load-Config
Check 'nuove impostazioni presenti' ($script:cfg.opt.smart -and -not $script:cfg.discord.presence -and -not $script:cfg.autoBackup.on)
$script:cfg.steamName = 'Prova'; Save-Config; Save-Config
Check 'copia giornaliera creata' (New-DataSnapshot)
Check 'una sola copia al giorno' (-not (New-DataSnapshot))
[IO.File]::WriteAllText($SettingsFile, '{rotto'); [IO.File]::WriteAllText($SettingsFile + '.bak', '')
Check 'impostazioni recuperate dalla copia giornaliera' ((Load-Config).steamName -eq 'Prova')
$script:cfg = Load-Config; Save-Config
Remove-Item -LiteralPath ($DataDir + '/library.json') -ErrorAction SilentlyContinue
Check 'un file mai esistito resta vuoto' ($null -eq (Read-Json $LibFile))

'Backup automatico'
$dest = Join-Path $work 'server'
$r = Invoke-AutoBackup $dest '3.5' 2
Check 'copia riuscita' ($r.Ok -and (Test-Path (Join-Path $r.Dir 'settings.json')) -and $r.Dir.Contains((Get-PcFolder)))
foreach ($i in 1..3) { Start-Sleep -Milliseconds 1100; $r = Invoke-AutoBackup $dest '3.5' 2 }
$left = @(Get-ChildItem (Join-Path $dest (Get-PcFolder)) -Directory)
Check 'restano solo le ultime copie' ($left.Count -eq 2 -and @($left | Where-Object { $_.Name -like 'in_corso*' }).Count -eq 0)
$sw = [Diagnostics.Stopwatch]::StartNew()
$r = Invoke-AutoBackup '\\192.0.2.1\Stellar\Backup' '3.5' 2
Check 'server spento: risposta rapida e nessun errore' (-not $r.Ok -and $r.Offline -and $sw.ElapsedMilliseconds -lt 4000)

'File del programma'
$m = ConvertFrom-Json -InputObject ([IO.File]::ReadAllText((Join-Path $root 'update.json')))
$r = Test-Installation $root $m ([string]$m.version)
Check "impronte di update.json giuste ($($r.Bad -join ', '))" ($r.State -eq 'ok')
Check 'versione uguale nel programma e in update.json' ([IO.File]::ReadAllText((Join-Path $root 'Stellar_Launcher.ps1')).Contains('$AppVersion = "' + $m.version + '"'))
$copy = Join-Path $work 'app'; New-Item -ItemType Directory $copy | Out-Null
foreach ($f in $m.files) { Copy-Item (Join-Path $root $f) $copy }
[IO.File]::AppendAllText((Join-Path $copy 'Stellar_UI.ps1'), '# x'); Remove-Item (Join-Path $copy 'Stellar.ico')
$r = Test-Installation $copy $m ([string]$m.version)
Check 'file cambiato e file mancante trovati' ($r.State -eq 'changed' -and $r.Bad.Count -eq 2)
Check 'altra versione: nessun falso allarme' ((Test-Installation $copy $m '9.9').State -eq 'unknown')
Check 'online senza impronta: rifiutato' ([bool](Test-UpdateFile (Join-Path $root 'Stellar_UI.ps1') 'Stellar_UI.ps1' $null $true))
Check 'da ZIP senza impronta: accettato' (-not (Test-UpdateFile (Join-Path $root 'Stellar_UI.ps1') 'Stellar_UI.ps1' $null))

'Motore prestazioni'
$st = New-LoadState; [void](Measure-ProcessLoad $st)
$t = [Diagnostics.Stopwatch]::StartNew(); while ($t.ElapsedMilliseconds -lt 700) { [void][math]::Sqrt(2) }
$rows = Measure-ProcessLoad $st
$me = @($rows | Where-Object { $_.Id -eq $PID })
Check "misura questo processo ($([math]::Round($me[0].Cpu, 1))%)" ($me.Count -eq 1 -and $me[0].Cpu -gt 1 -and $me[0].Mb -gt 10)
Check 'raggruppa per nome' (@(Group-ProcessLoad $rows).Count -le $rows.Count)
$gr = Group-ProcessLoad @(@{ Id = 1; Name = 'mio'; Cpu = 1.0; Mb = 1; Sess = 2 }, @{ Id = 2; Name = 'servizio'; Cpu = 1.0; Mb = 1; Sess = 0 }) 2
Check 'i servizi di Windows sono riconosciuti' (@($gr | Where-Object { $_.User }).Count -eq 1 -and @($gr | Where-Object { -not $_.User })[0].Name -eq 'servizio')
Check 'touchpad, tastiera e audio nella lista protetta' (@('SynTPEnh', 'ETDCtrl', 'LGHUB', 'Razer Synapse Service', 'RtkAudUService64', 'NahimicService' | Where-Object { $Protected -notcontains $_ }).Count -eq 0)
Check 'Defender e grafica Intel nella lista protetta' (@('mpdefendercoreservice', 'msmpeng', 'securityhealthsystray', 'igfxhk', 'igfxcuiservice' | Where-Object { $Protected -notcontains $_ }).Count -eq 0)
Check 'touchpad e audio nella lista protetta' (@('syntpenh', 'syntpenhservice', 'syntphelper', 'syntplpr', 'etdctrl', 'etdctrlhelper', 'etdservice', 'apoint', 'apmsgfwd', 'ravcpl64', 'ravbg64', 'rtkngui64', 'rtkauduservice64', 'wavessvc64' | Where-Object { $Protected -notcontains $_ }).Count -eq 0)
if ($env:OS -eq 'Windows_NT') {
    $gs = @{}; $t.Restart(); $g1 = Read-WindowsGpu $gs; Start-Sleep -Milliseconds 300; $g2 = Read-WindowsGpu $gs
    "       scheda video: $(if ($g2) { "$([math]::Round($g2.Util, 1))%, $($gs.Count) contatori" } else { 'contatori non presenti su questo PC' }), due letture in $($t.ElapsedMilliseconds - 300) ms"
}
$t.Restart(); [void](Measure-ProcessLoad $st); "       una misura richiede $($t.ElapsedMilliseconds) ms"
$fake = @(@{ Id = 10; Name = 'pesante'; Cpu = 40.0; Mb = 1; Sess = 1 }, @{ Id = 11; Name = 'Discord'; Cpu = 50.0; Mb = 1; Sess = 1 }, @{ Id = 12; Name = 'servizio'; Cpu = 50.0; Mb = 1; Sess = 0 }, @{ Id = 13; Name = 'leggero'; Cpu = 2.0; Mb = 1; Sess = 1 })
$hits = @{}
$a = Select-NoisyProcess $fake $hits 12 @('discord') 1
$b = Select-NoisyProcess $fake $hits 12 @('discord') 1
Check 'interviene solo alla seconda misura e solo sul programma giusto' (@($a).Count -eq 0 -and @($b).Count -eq 1 -and $b[0].Name -eq 'pesante')
Check 'profili con la nuova voce' ((Get-ProfileOptions 'max').smart -and -not (Get-ProfileOptions 'none').smart)

'Programmi che si chiudono in ritardo'
$slow = Join-Path $work 'chiusuralenta.exe'
Add-Type -TypeDefinition 'public class L { public static void Main() { System.Threading.Thread.Sleep(60000); } }' -OutputAssembly $slow -OutputType ConsoleApplication
$sp = Start-Process -FilePath $slow -WindowStyle Hidden -PassThru
$r = Invoke-Optimize @{ close = $true } @(@{ name = 'chiusuralenta'; action = 'close' }) '' '' @() @{ Done = 0; Text = '' }
Check 'programma ancora aperto: segnato per il ripristino' (-not $sp.HasExited -and @($r.closed | Where-Object { $_.name -eq 'chiusuralenta' }).Count -eq 1)
Invoke-Restore $r $true; Start-Sleep -Milliseconds 300
Check 'se non si è mai chiuso non ne apro un secondo' (@(Get-Process chiusuralenta -ErrorAction SilentlyContinue).Count -eq 1)
Stop-Process -Id $sp.Id -Force; [void]$sp.WaitForExit(3000)
Invoke-Restore $r $true; Start-Sleep -Milliseconds 300
Check 'se si chiude dopo, a fine partita si riapre' (@(Get-Process chiusuralenta -ErrorAction SilentlyContinue).Count -eq 1)
Get-Process chiusuralenta -ErrorAction SilentlyContinue | Stop-Process -Force; Start-Sleep -Milliseconds 300

'Rapporto errori'
$env:USERPROFILE = 'C:\Users\Mario'
$t = Hide-PrivateText 'File C:\Users\Mario\x su \\casa\Stellar\a da 192.168.1.40 di mario rossi' @('Mario Rossi', 'pc')
Check "dati personali nascosti: $t" ($t -notmatch 'Mario|casa|192')

'Novità e Discord'
$c = Convert-OnlineConfig (ConvertFrom-Json '{"discord":{"clientId":"123456789012345678","guildId":"abc","invite":"https://cattivo.example/x"},"news":[{"date":"2026-12-30","title":"A","url":"file:///c:/x.exe"},{"date":"ieri","title":"B"}]}')
Check 'accetta solo dati validi' ($c.clientId -and -not $c.guildId -and -not $c.invite -and @($c.news).Count -eq 1 -and -not $c.news[0].url)
Check 'file delle novità leggibile' (@((Convert-OnlineConfig (ConvertFrom-Json ([IO.File]::ReadAllText((Join-Path $root 'stellar_online.json'))))).news).Count -ge 1)
Check 'PKCE come da specifica RFC 7636' ((Get-PkceChallenge 'dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk') -ceq 'E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM')

# risposta del browser: prima una richiesta estranea, poi una con codice falso, poi quella giusta
$DC = [hashtable]::Synchronized(@{ Run = $true; CancelLogin = $false })
$l = New-Object Net.Sockets.TcpListener([Net.IPAddress]::Loopback, 0); $l.Start(); $port = $l.LocalEndpoint.Port
$ps = [PowerShell]::Create().AddScript({ param($port) foreach ($u in '/favicon.ico', '/discord?code=x&state=falso', '/discord?code=abc%2B1&state=giusto') {
    $c = New-Object Net.Sockets.TcpClient('127.0.0.1', $port); $s = $c.GetStream(); $b = [Text.Encoding]::ASCII.GetBytes("GET $u HTTP/1.1`r`nHost: x`r`n`r`n"); $s.Write($b, 0, $b.Length); $r = New-Object IO.StreamReader($s); [void]$r.ReadToEnd(); $c.Close() } }).AddArgument($port)
$h = $ps.BeginInvoke(); $q = Wait-DiscordCallback $l 'giusto' 15 $DC; $l.Stop(); $ps.Dispose()
Check 'accesso: accetta solo la risposta giusta' ($q -and $q.code -eq 'abc+1')

# finto Discord sul canale locale: controllo collegamento, stato inviato e risposta al ping
$srv = [PowerShell]::Create().AddScript({
    $p = New-Object IO.Pipes.NamedPipeServerStream('discord-ipc-0', [IO.Pipes.PipeDirection]::InOut, 1, [IO.Pipes.PipeTransmissionMode]::Byte, [IO.Pipes.PipeOptions]::Asynchronous)
    function Get-Exact($n) { $b = New-Object byte[] $n; $g = 0; while ($g -lt $n) { $k = $p.Read($b, $g, $n - $g); if ($k -le 0) { throw 'chiuso' }; $g += $k }; return , $b }
    function Get-Frame { $h = Get-Exact 8; $op = [BitConverter]::ToInt32($h, 0); $t = [Text.Encoding]::UTF8.GetString((Get-Exact ([BitConverter]::ToInt32($h, 4)))); "$op $t" }
    function Put($op, $t) { $j = [Text.Encoding]::UTF8.GetBytes($t); $p.Write([BitConverter]::GetBytes([int]$op), 0, 4); $p.Write([BitConverter]::GetBytes([int]$j.Length), 0, 4); $p.Write($j, 0, $j.Length); $p.Flush() }
    $p.WaitForConnection()
    Get-Frame; Put 1 '{"cmd":"DISPATCH","evt":"READY","data":{"v":1}}'
    Get-Frame; Put 3 '{"a":1}'; Get-Frame
    $p.Dispose()
})
$hs = $srv.BeginInvoke()
$DC = [hashtable]::Synchronized(@{ Run = $true; On = $true; ClientId = '123456789012345678'; Activity = (New-DiscordActivity 'Città perduta' 1700000000 $true); Ver = 1; Status = 'off'; Pid = 42 })
$fn = (@('Write-Log', 'ConvertTo-DiscordFrame', 'Send-DiscordFrame', 'New-DiscordReader', 'Read-DiscordFrame', 'Invoke-DiscordLoop') | ForEach-Object { "function $_ {" + (Get-Item "function:$_").Definition + "}" }) -join "`n"
$cl = [PowerShell]::Create().AddScript($fn + "`nInvoke-DiscordLoop `$args[0]").AddArgument($DC)
$hc = $cl.BeginInvoke()
$okS = $hs.AsyncWaitHandle.WaitOne(20000)
$f = @(); if ($okS) { $f = @($srv.EndInvoke($hs)) }
$DC.Run = $false; $okC = $hc.AsyncWaitHandle.WaitOne(8000)
Check 'Discord: presentazione corretta' ($f.Count -eq 3 -and $f[0] -match '^0 ' -and $f[0] -match '123456789012345678')
Check 'Discord: stato del gioco inviato con gli accenti' ($f.Count -eq 3 -and (ConvertFrom-Json $f[1].Substring(2)).args.activity.details -eq 'Città perduta')
Check 'Discord: risponde al ping' ($f.Count -eq 3 -and $f[2] -match '^4 ')
Check 'Discord: il ciclo si chiude' $okC
Check 'nome del gioco nascosto se richiesto' ((New-DiscordActivity 'Segreto' 1 $false).details -eq 'In partita')

'Ore di gioco da Steam'
$sr = Join-Path $work 'steam'; $acc = '12345'; $sid = [string]([uint64]76561197960265728 + [uint64]$acc)
foreach ($x in 'config', "userdata/$acc/config") { New-Item -ItemType Directory -Force -Path (Join-Path $sr $x) | Out-Null }
[IO.File]::WriteAllText((Join-Path $sr 'config/loginusers.vdf'), ('"users" { "' + $sid + '" { "PersonaName" "Prova" "MostRecent" "1" } }'))
[IO.File]::WriteAllText((Join-Path $sr "userdata/$acc/config/localconfig.vdf"), '"UserLocalConfigStore" { "Software" { "Valve" { "Steam" { "apps" { "730" { "LastPlayed" "1700000000" "Playtime" "90" } "440" { } } } } } }')
Import-Native
function Get-SteamRoot { return $sr }
$ap = Read-SteamLocal
Check 'ore e ultima partita lette' ($ap.Count -eq 2 -and $ap['730'].Playtime -eq 90 -and $ap['730'].LastPlayed -eq 1700000000)

'Copertine verticali da Steam'
$pd = Join-Path $work 'verticali'; $script:wUrl = @()
function Invoke-RestMethod { param($Uri, $TimeoutSec, $ErrorAction) $script:rUrl = $Uri
    ConvertFrom-Json '{"response":{"store_items":[{"appid":11,"assets":{"asset_url_format":"steam/apps/11/${FILENAME}?t=5","library_capsule":"abc/library_capsule.jpg"}},{"appid":12,"assets":{"asset_url_format":"steam/apps/12/${FILENAME}?t=5"}},{"appid":13,"assets":{"asset_url_format":"steam/apps/13/${FILENAME}?t=5","library_capsule":"vuota.jpg"}},{"appid":14,"assets":{"asset_url_format":"steam/apps/14/${FILENAME}?t=5","library_capsule":"rotta.jpg"}}]}}' }
function Invoke-WebRequest { param($Uri, $OutFile, [switch]$UseBasicParsing, $TimeoutSec, $ErrorAction) $script:wUrl += $Uri
    if ($Uri -like '*rotta*') { throw 'rete' }; [IO.File]::WriteAllBytes($OutFile, (New-Object byte[] $(if ($Uri -like '*vuota*') { 1655 } else { 9000 }))) }
$pr = Get-SteamPortraits @('11', '12', '13', '14', 'x') $pd
Check 'copertina verticale salvata dal suo indirizzo esatto' ($pr.Saved -eq 1 -and (Test-Path (Join-Path $pd '11_portrait.jpg')) -and $script:wUrl[0] -eq 'https://shared.steamstatic.com/store_item_assets/steam/apps/11/abc/library_capsule.jpg?t=5')
Check 'riquadro vuoto scartato, niente file a metà' (@(Get-ChildItem $pd).Count -eq 1)
Check 'solo lo scaricamento fallito verrà riprovato' (($pr.Done -join ',') -eq '11,12,13' -and -not $pr.Offline)
function Invoke-RestMethod { throw 'rete' }
Check 'senza rete non segna niente come fatto' ((Get-SteamPortraits @('11') $pd).Offline)
Remove-Item function:Invoke-RestMethod, function:Invoke-WebRequest

'Programmi dei negozi'
$sa6 = @(Get-StoreApps)
Check 'sei negozi, ognuno con sito ufficiale sicuro' ($sa6.Count -eq 6 -and @($sa6 | Where-Object { $_.Url -notlike 'https://*' }).Count -eq 0)
Check 'negozio presente solo se si può aprire davvero' (@($sa6 | Where-Object { $_.Installed -and -not $_.Uri -and -not (Test-Path -LiteralPath $_.Exe) }).Count -eq 0)

'Solo giochi installati'
$sa = Join-Path $sr 'steamapps'
function New-SteamApp($id, $name, $flags, $build, $files) {
    New-Item -ItemType Directory -Force -Path (Join-Path $sa 'common') | Out-Null
    [IO.File]::WriteAllText((Join-Path $sa "appmanifest_$id.acf"), "`"AppState`" { `"appid`" `"$id`" `"name`" `"$name`" `"StateFlags`" `"$flags`" `"installdir`" `"$name`" `"buildid`" `"$build`" }")
    foreach ($f in @($files)) { $p = Join-Path (Join-Path $sa "common/$name") $f; New-Item -ItemType Directory -Force -Path (Split-Path $p) | Out-Null; [IO.File]::WriteAllText($p, ('x' * 50)) }
}
New-SteamApp 1 'Completo' 4 10 @('UnityCrashHandler64.exe', 'altro.exe', 'Completo.exe')
New-SteamApp 2 'In aggiornamento' 1026 10 @('Game/Binaries/Win64/gioco.exe')
New-SteamApp 3 'Mai finito' 1026 0 @('gioco.exe')
New-SteamApp 4 'Senza cartella' 4 10 @()
New-SteamApp 5 'Solo salvataggi' 1026 10 @('salvataggi/uno.sav')
New-SteamApp 6 'Senza exe' 4 10 @('avvia.bat')
$env:ProgramData = Join-Path $work 'pd'
$em = Join-Path $env:ProgramData 'Epic/EpicGamesLauncher/Data/Manifests'; New-Item -ItemType Directory -Force -Path $em | Out-Null
function New-EpicApp($app, $name, $dir, $exe, $inc) { [IO.File]::WriteAllText((Join-Path $em "$app.item"), (@{ DisplayName = $name; AppName = $app; MainGameAppName = $app; InstallLocation = $dir; LaunchExecutable = $exe; bIsIncompleteInstall = $inc; AppCategories = @('games') } | ConvertTo-Json)) }
$ed = Join-Path $work 'epic'; foreach ($x in 'A', 'B', 'C') { New-Item -ItemType Directory -Force -Path (Join-Path $ed $x) | Out-Null }
[IO.File]::WriteAllText((Join-Path $ed 'A/a.exe'), 'x'); [IO.File]::WriteAllText((Join-Path $ed 'C/c.exe'), 'x')
New-EpicApp 'ea' 'Epic installato' (Join-Path $ed 'A') 'a.exe' $false
New-EpicApp 'eb' 'Epic cancellato a mano' (Join-Path $ed 'B') 'b.exe' $false
New-EpicApp 'ec' 'Epic a meta' (Join-Path $ed 'C') 'c.exe' $true
New-EpicApp 'ed' 'Epic senza cartella' (Join-Path $ed 'D') 'd.exe' $false
$xd = Join-Path $work 'miei'; New-Item -ItemType Directory -Force -Path (Join-Path $xd 'Indie/bin'), (Join-Path $xd 'Vuota') | Out-Null; [IO.File]::WriteAllText((Join-Path $xd 'Indie/bin/indie.exe'), 'x')
$sp = [hashtable]::Synchronized(@{})
$r = Invoke-LibraryScan @($xd) @() @{} $true $sp
$names = @($r.Games | Where-Object { $_.Source -in @('Steam', 'Epic') -or $_.Extra } | ForEach-Object { $_.Name } | Sort-Object)
Check "trovati solo i giochi installati ($($names -join ', '))" (($names -join '|') -eq 'Completo|Epic installato|In aggiornamento|Indie|Senza exe')
$c1 = @($r.Games | Where-Object { $_.Id -eq 'steam:1' })[0]
Check 'programma del gioco riconosciuto' ($c1.Exe -like '*Completo.exe' -and @($r.Games | Where-Object { $_.Id -eq 'steam:2' })[0].Exe -like '*gioco.exe')
Check 'avanzamento reale, un passo per negozio' ($sp.Done -eq $Stores.Count -and $sp.Total -eq $Stores.Count)
$old = $r.Games; $sg = $r.Sigs
$r = Invoke-LibraryScan @($xd) $old $sg $false $null
Check "niente riletture se non cambia niente ($($r.Read -join ', '))" (@($r.Read).Count -eq 0 -and @($r.Games).Count -eq @($old).Count)
Remove-Item (Join-Path $sa 'appmanifest_1.acf')
$r = Invoke-LibraryScan @($xd) $old $sg $false $null
Check 'gioco disinstallato: rilegge solo Steam e lo toglie' (($r.Read -join ',') -eq 'Steam' -and ($r.Gone -join ',') -eq 'Completo')
Remove-Item (Join-Path $ed 'A') -Recurse
$r = Invoke-LibraryScan @($xd) $r.Games $r.Sigs $false $null
Check 'cartella cancellata a mano: il gioco sparisce' (($r.Gone -join ',') -eq 'Epic installato')
Check 'gioco aggiunto a mano senza file: non installato' (-not (Test-GameInstalled ([pscustomobject]@{ Id = 'manual:x'; Source = 'Manuale'; Launch = (Join-Path $work 'nonce.exe') })) -and (Test-GameInstalled ([pscustomobject]@{ Id = 'manual:y'; Source = 'Manuale'; Launch = (Join-Path $xd 'Indie/bin/indie.exe') })))
Check 'server spento: la finestra non aspetta' (Test-GameInstalled ([pscustomobject]@{ Id = 'manual:z'; Source = 'Manuale'; Launch = '\\192.0.2.1\g\x.exe' }) $true)

'Doppioni'
$mk = { param($id, $src, $name, $dir, $launch) [pscustomobject]@{ Id = $id; Name = $name; Source = $src; Dir = $dir; Launch = $launch } }
$lib = Build-Library @((& $mk 'ea:bf' 'EA' 'Battlefield 6' 'D:\Steam\BF6' ''), (& $mk 'steam:1' 'Steam' 'Battlefield 6' 'd:\steam\bf6\' ''), (& $mk 'steam:2' 'Steam' 'Uno' 'D:\S\HL' ''), (& $mk 'steam:3' 'Steam' 'Due' 'D:\S\HL' ''), (& $mk 'epic:u' 'Epic' 'UNO!' 'E:\Uno' '')) @((& $mk 'manual:a' 'Manuale' 'copia' '' 'E:\Uno\bin\uno.exe'), (& $mk 'manual:b' 'Manuale' 'mio' '' 'F:\mio.exe'))
Check "stessa cartella in due negozi: un gioco solo ($(@($lib).Id -join ', '))" ((@($lib | ForEach-Object { $_.Id }) -join '|') -eq 'steam:1|steam:2|steam:3|epic:u|manual:b')
$tw = Get-TwinStores $lib
Check 'installato due volte: lo segnalo' ($tw.Count -eq 2 -and $tw['steam:2'][0] -eq 'Epic')
$e0 = Build-Library @() @()
Check 'libreria vuota senza Battlefield 6 finto' ($(@($e0).Count) -eq 0)

'Giochi acquistati e non installati'
$det = @{ '730' = @{ name = 'Uno'; type = 'game' }; '440' = @{ name = 'Colonna sonora'; type = 'music' }; '570' = @{ name = 'Due'; type = 'game' } }
$ap = @{ '730' = @{ Playtime = 90; LastPlayed = 0 }; '440' = @{ Playtime = 0; LastPlayed = 0 }; '570' = @{ Playtime = 0; LastPlayed = 0 }; '220' = @{ Playtime = 0; LastPlayed = 0 } }
$o = Get-OwnedList $ap $det @([pscustomobject]@{ Id = 'steam:570' })
Check 'elenco: solo giochi, senza quelli già installati' (@($o.List).Count -eq 1 -and $o.List[0].Id -eq 'steam:730' -and $o.List[0].Installed -eq $false -and (@($o.Todo) -join ',') -eq '220')
$script:lib = @{ scanned = @(); manual = @(); owned = @($o.List); sigs = @{}; scannedAt = '' }; Save-Library
$e1 = Build-Library @() @()
Check 'elenco conservato e fuori dai giochi installati' (@((Load-LibraryFile).owned).Count -eq 1 -and @((Load-LibraryFile).owned)[0].Installed -eq $false -and @($e1).Count -eq 0)

'Temi e impostazioni vecchie'
Check 'colori del tema' ((Convert-SkinColor '#080611' $Themes.ciano) -eq '#05090C' -and (Convert-SkinColor '#B3080611' $Themes.ciano) -eq '#B305090C' -and (Convert-SkinColor '#080611' $Themes.viola) -eq '#080611')
$script:cfg = Load-Config; $script:cfg.filter = 'todo'; $script:cfg.covers['steam:1'] = 'x.jpg'; Save-Config; $k = Load-Config
Check 'la Libreria si riapre sui giochi installati, copertine scelte conservate' ($k.filter -eq 'all' -and $k.covers['steam:1'] -eq 'x.jpg')

Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue
''
if ($script:bad) { "$($script:bad) prove non superate"; exit 1 }
'Tutte le prove superate'
exit 0
