# Sicurezza e Privacy (Spotlight per macOS)

## Architettura local-first

- Le ricerche ordinarie (app, finestre, file, cronologia appunti, calcolatrice, conversioni di unità, promemoria/eventi in linguaggio naturale e apprendimento frecency) avvengono interamente in locale sul tuo Mac, senza telemetria né tracciamento.
- Nessuna stringa digitata viene mai eseguita tramite `eval` o interprete shell (`sh -c`). La calcolatrice utilizza un parser ricorsivo dedicato e ogni sottoprocesso viene avviato con vettori `argv` fissi, limiti di byte e timeout.
- Le azioni distruttive di sistema (Esci dalla sessione, Riavvia, Spegni, Svuota il Cestino, disconnessione dispositivi Bluetooth attivi) richiedono una doppia pressione di Invio.
- Il monitoraggio degli appunti ignora automaticamente i contenuti contrassegnati come riservati dai gestori password di macOS (`org.nspasteboard.ConcealedType`, `org.nspasteboard.TransientType`).
- Le anteprime dei file nascondono il contenuto per cartelle e file sensibili (`.ssh`, `.gnupg`, `.env`, `*.pem`, `*.key`, `*.kdbx`, ecc.).

## Accesso di rete opzionale

- **Tassi di cambio** (`api.frankfurter.dev`): attivo di default per le conversioni di valuta esplicite; memorizzato in cache locale per 24 ore; disattivabile in **Impostazioni → Ricerca**.
- **Suggerimenti di ricerca** (Google o Kagi): **disattivati di default**; attivabili in **Impostazioni → Ricerca**.
- **Chiedi all'AI** (Claude CLI o Codex CLI): **disattivato di default**; attivabile in **Impostazioni → AI**. Le risposte AI sono validate contro lo schema prima del rendering, i comandi sono solo copiabili (mai eseguiti automaticamente) e le metriche del dashboard di sistema sono raccolte localmente dopo la risposta AI (mai inviate al modello).

## Archiviazione locale

- Impostazioni e dati di apprendimento: `~/Library/Application Support/Spotlight/`
- Cache valute, miniature appunti e anteprime galleria: `~/Library/Caches/Spotlight/`
- Sfondi salvati dalla galleria: `~/Pictures/Spotlight/`
