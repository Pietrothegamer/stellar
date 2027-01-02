# Motore di Stellar in C#: piano

Data: 2 gennaio 2027. Stato: approvato dal proprietario. Fatto il pezzo 1 (Dati).
Partenza: `main` `559beaa` (Stellar 3.6.1). Esempio di stile: `claude/stellar-csharp` `88322c9`.
"Riga N" senza altro indica `Stellar_Core.ps1`.

## Regole

- Si scrive solo in C#. Il programma non lancia PowerShell e non usa finestre nascoste.
- Come la prova: .NET Framework 4.8, C# recente con l'SDK in `%LOCALAPPDATA%\Microsoft\dotnet`, nullable attivo, avvisi trattati come errori, nomi e commenti in italiano, spazio dei nomi `Stellar`.
- Un solo `Stellar.exe`. Motore in `app/Stellar/Motore/`, senza codice di finestra. Prove in `app/Prove/` (`dotnet run --project app/Prove`).
- JSON con `JavaScriptSerializer`. Nessuna libreria esterna nel programma.
- Stessi file dati in `%APPDATA%\StellarLauncher`.
- La traduzione non cambia il comportamento, salvo dove è scritto qui.
- Nessuna pubblicazione.

## Classi

### 1. Dati (`Motore/Dati`)
| Classe | Fa | Righe |
|---|---|---|
| `Percorsi` | cartelle e file, sostituibili nelle prove | 68-85 |
| `Diario` | `stellar.log` ed evento per la finestra | 139-156 |
| `FileJson` | lettura con `.bak` e copie giornaliere, scrittura sicura | 175-258 |
| `Impostazioni` | valori di fabbrica, unione, conversione da 2.4 e 2.5 | 112-114, 260-355 |
| `Statistiche`, `Sessioni` | ore e partite | 357-389 |
| `ArchivioLibreria` | `library.json` | 702-717 |
| `Copie` | copia giornaliera e backup automatico | 219-243, 1666-1708 |
| `Rapporto` | rapporto errori senza dati personali | 1710-1728 |

### 2. Libreria (`Motore/Libreria`)
| Classe | Fa | Righe |
|---|---|---|
| `Gioco` | c'è già; aggiungere `Launch`, `Process`, `Dir`, `Exe`, `Proof`, `Extra` | |
| `INegozio` con `NegozioSteam`, `NegozioEpic`, `NegozioGog`, `NegozioXbox`, `NegozioEa`, `NegozioUbisoft`, `CartelleExtra` | giochi installati e impronta di ogni fonte | 511-673 |
| `ProgrammiNegozi` | finestra "Collega negozi" | 401-428 |
| `CercaEseguibile`, `ControlloInstallato` | | 461-510 |
| `Scansione` | rilegge solo le fonti cambiate | 674-700 |
| `UnioneLibreria` | doppioni e copie in due negozi | 719-749 |

### 3. Steam (`Motore/Steam`)
| Classe | Fa | Righe |
|---|---|---|
| `Vdf` | lettore dei file di Steam | 11-31 |
| `SteamLocale` | cartelle, utente, ore, giochi posseduti | 392-400, 429-460, 751-807 |
| `Copertine` | c'è già; aggiungere le copertine scelte dall'utente | 808-826 |
| `SteamOnline` | dettagli e immagini scaricate | 827-907 |

### 4. Ottimizzazione (`Motore/Ottimizzazione`)
| Classe | Fa | Righe |
|---|---|---|
| `Protetti` | processi e anti-cheat da non toccare | 87-110 |
| `PianoEnergetico` | con le funzioni di `powrprof.dll` al posto di `powercfg` | 909-926 |
| `Profili` | | 928-943 |
| `Ottimizzatore`, `Ripristino` | applica e annulla; `StatoRipristino` è `state.json` | 945-1103 |
| `MemoriaRam` | | 1105-1116 |
| `RegolazioniWindows` | mouse, animazioni, trasparenze | 1118-1141 |

### 5. Partita e prestazioni (`Motore/Partita`)
| Classe | Fa | Origine |
|---|---|---|
| `Partita` | avvio, rilevamento, durata, chiusura, recupero dopo un arresto | oggi in `Stellar_Launcher.ps1`, circa righe 2100-2350 e 3607-3611 |
| `CaricoProcessi`, `Priorita`, `Sorveglianza` | motore prestazioni | 1543-1664 |
| `Fps` | PresentMon | 1486-1541 |

### 6. Sistema (`Motore/Sistema`)
| Classe | Fa | Righe |
|---|---|---|
| `Nativo`, `BarraApplicazioni` | chiamate a Windows, identità nella barra | 32-64 |
| `Hardware`, `SchedaVideo` | | 1143-1245 |
| `ServiziGioco`, `Processi` | sola lettura | 1246-1271 |
| `Strumenti` | pulizia, ping, gateway | 1273-1308 |
| `AvvioConWindows` | punta a `Stellar.exe` | 1310-1326 |
| `PuntoRipristino`, `IstanzaUnica` | oggi nella finestra | |

### 7. Online (`Motore/Online`)
`Web`, `Novita` (1730-1768), `AccessoDiscord` (1770-1845), `StatoDiscord` (1846-1939).

### 8. Aggiornamenti
Da riprogettare, non da tradurre (1328-1484): il controllo degli script e l'elenco di file ammessi non valgono per un `.exe`. Avrà un piano suo.

I temi (righe 116-137) vanno nella finestra.

## Prove

Per poter provare senza toccare il PC, registro di Windows, processi, piano energetico e rete passano da interfacce (`IRegistroWindows`, `IProcessi`, `IPianoEnergetico`, `IRete`) con versioni finte nelle prove.

| Pezzo | Da riportare da `tests/prova_motore.ps1` | Da aggiungere |
|---|---|---|
| 1 | impostazioni, recupero, copia giornaliera, backup, server spento, rapporto | conversione da 2.4 e 2.5, chiavi sconosciute conservate, ore, sessioni oltre 500, elenchi vuoti o di un elemento, file veri della 3.6 |
| 2 | solo installati, rilettura, disinstallati, doppioni, installato due volte, programmi dei negozi | GOG, EA, Ubisoft e Xbox con dati finti; negozio illeggibile che non blocca gli altri |
| 3 | ore di Steam, copertine verticali, giochi posseduti | `.vdf` rovinato, Steam che non risponde |
| 4 | processi protetti, profili, programmi lenti a chiudersi | piano, Modalità Gioco e Game Bar applicati e ripristinati; `state.json` scritto dalla 3.6; arresto a metà |
| 5 | misura, raggruppamento, programmi rumorosi | priorità ripristinate solo al processo giusto, partita interrotta e recuperata, CSV di PresentMon |
| 6 | | avvio con Windows, pulizia in una cartella temporanea, una sola istanza |
| 7 | novità valide, PKCE, risposta del browser, finto Discord | porta occupata, Discord chiuso a metà |

Oltre alle prove automatiche servono quelle vere del proprietario: partita con anti-cheat, negozi diversi da Steam, ripristino dopo aver chiuso Stellar a forza.

## Rischi, dal più grave

1. **PC lasciato modificato.** Errori in `Ripristino` o nella lettura dello `state.json` della 3.6. In più oggi lo stato viene salvato solo a ottimizzazione finita (`Stellar_Launcher.ps1`, riga 2204): un arresto nel mezzo non lascia traccia. Proposta: in C# salvarlo prima di ogni modifica. È un cambiamento di comportamento voluto.
2. **Processi chiusi o rallentati per sbaglio.** La lista protetta va copiata intera, con prove.
3. **Due programmi insieme.** Vecchio e nuovo sugli stessi file: il nuovo usa lo stesso blocco `Local\StellarLauncher3`. Va fatto prima che il programma C# scriva qualcosa.
4. **Dati letti male.** PowerShell non distingue maiuscole e minuscole nei nomi, `JavaScriptSerializer` sì.
5. **Antivirus.** VirusTotal sulla prova è ancora da fare. Anche in C# chiudere processi, scrivere l'avvio automatico e scaricare eseguibili può far scattare avvisi.
6. **Finestre nascoste.** PresentMon chiede l'amministratore e oggi parte nascosto. Proposta: finestra ridotta a icona. Il punto di ripristino oggi usa PowerShell elevato: in C# lo crea `Stellar.exe` riavviato come amministratore, con WMI. `nvidia-smi` va sostituito dalla libreria NVML.
7. **Xbox e dischi.** Gli elenchi oggi usano comandi di PowerShell; in C# servono le interfacce di Windows. Da verificare con una prova piccola prima dei pezzi 2 e 6.
8. **Utenti della 3.6.1.** L'aggiornamento accetta solo `.ps1`, `.png`, `.ico`, `.vbs` (riga 1378): non può consegnare `Stellar.exe`.

## Ordine

1. Unire `claude/stellar-csharp` nel proprio ramo. Quel ramo contiene anche il nuovo installer (`6007f80`).
2. Pezzo 1, poi 2, 3, 4, 5, 6, 7. L'8 per ultimo.

Claude B aspetta il risultato di VirusTotal prima di riscrivere il resto: conviene fare lo stesso.
`Libreria.cs` è di Claude B: prima del pezzo 2 va concordato chi la cambia. Oggi la prova non usa il `.bak`, non unisce i doppioni per cartella e non mostra le copertine scelte dall'utente.
