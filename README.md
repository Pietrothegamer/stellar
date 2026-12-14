# Stellar Launcher

Libreria giochi per Windows (Steam, Epic, GOG, Xbox e giochi aggiunti a mano) con ottimizzazione automatica del PC prima di giocare.

Funzioni principali (2.5.9): cruscotto con indicatori di CPU, RAM e GPU e punteggio di ottimizzazione, ottimizzazioni a interruttori (con mouse, trasparenze, animazioni e punto di ripristino), libreria con ordinamento e vista a elenco, copertine dei giochi, ore giocate e ultima partita, giocati di recente, preferiti, pulsanti del gioco (cartella, verifica file, negozio, disinstalla), giochi Steam del tuo account non installati, scorciatoie a Steam ed Epic, collegamento all'account Steam già aperto sul PC, finestra ingrandibile.

## Installazione (una volta sola)

1. Su questa pagina premi **Code** e poi **Download ZIP**.
2. Apri lo ZIP scaricato e premi **Estrai tutto**.
3. Nella cartella estratta fai doppio clic su **Installa_Stellar.vbs**.
4. Sul desktop compare l'icona **Stellar Launcher**: doppio clic per aprirlo.

Se Windows mostra "Windows ha protetto il PC", premi **Ulteriori informazioni** e poi **Esegui comunque**.

## Aggiornamenti

All'apertura il launcher controlla questo repository e, se c'è una versione più nuova, chiede se installarla. Per pubblicare una nuova versione basta aumentare `version` in `update.json` e `$AppVersion` in `Stellar_Launcher.ps1`.

## Dove sono i dati

`%APPDATA%\StellarLauncher\`: `library.json` (giochi), `stats.json` (ore di gioco e ultime partite), `settings.json` (impostazioni e preferiti), `steam_names.json` (nomi dei giochi Steam, si ricrea da solo). Gli aggiornamenti e la reinstallazione non li toccano.
