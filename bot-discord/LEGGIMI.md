# Bot Discord di Stellar

- **Stellar Giochi**: avvisa quando un gioco è gratis su Epic o Steam e, dal venerdì, elenca i 5 sconti più alti tra quelli in evidenza su Steam.
- **Stellar Sondaggi**: pubblica i sondaggi di `sondaggi.json` nel giorno indicato. I risultati li mostra Discord alla fine.

Li avvia GitHub ogni giorno nel tardo pomeriggio. Il Raspberry non serve.

## Collegarli
Gli indirizzi webhook sono segreti: mai in un file, solo in Settings > Secrets and variables > Actions, con questi nomi:
- `DISCORD_GIOCHI`: webhook del canale dei giochi
- `DISCORD_SONDAGGI`: webhook del canale dei sondaggi

Per farli partire subito: Actions > Bot Discord > Run workflow.
Per spegnere una parte basta cancellare il suo secret.

## Aggiungere un sondaggio
Aggiungi un blocco in `sondaggi.json`: data (anno-mese-giorno), domanda, da 2 a 10 risposte di massimo 55 caratteri, giorni di durata (1-32). Una sola domanda per data.
