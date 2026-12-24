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
$t.Restart(); [void](Measure-ProcessLoad $st); "       una misura richiede $($t.ElapsedMilliseconds) ms"
$fake = @(@{ Id = 10; Name = 'pesante'; Cpu = 40.0; Mb = 1; Sess = 1 }, @{ Id = 11; Name = 'Discord'; Cpu = 50.0; Mb = 1; Sess = 1 }, @{ Id = 12; Name = 'servizio'; Cpu = 50.0; Mb = 1; Sess = 0 }, @{ Id = 13; Name = 'leggero'; Cpu = 2.0; Mb = 1; Sess = 1 })
$hits = @{}
$a = Select-NoisyProcess $fake $hits 12 @('discord') 1
$b = Select-NoisyProcess $fake $hits 12 @('discord') 1
Check 'interviene solo alla seconda misura e solo sul programma giusto' (@($a).Count -eq 0 -and @($b).Count -eq 1 -and $b[0].Name -eq 'pesante')
Check 'profili con la nuova voce' ((Get-ProfileOptions 'max').smart -and -not (Get-ProfileOptions 'none').smart)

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

Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue
''
if ($script:bad) { "$($script:bad) prove non superate"; exit 1 }
'Tutte le prove superate'
exit 0
