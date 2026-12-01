// Spotlight's interface text in other languages. The code is written in
// English and logic compares those strings, so translation happens only where
// text reaches the screen (see Commons/I18n.qml). A string with no entry is
// shown as it is, which also keeps file names, app names and other content
// untouched.

var owned = Object.prototype.hasOwnProperty

// The first of LANGUAGE / LC_ALL / LC_MESSAGES / LANG that is set decides.
function language(values) {
  for (var i = 0; i < values.length; i++) {
    var value = String(values[i] || "").split(":")[0].toLowerCase()
    if (value) return /^it([_.@-]|$)/.test(value) ? "it" : "en"
  }
  return "en"
}

var IT = {
  // result list, footer
  "Search for apps and commands…": "Cerca app e comandi…",
  "Applications": "Applicazioni", "Windows": "Finestre", "Commands": "Comandi", "Files": "File",
  "Clipboard": "Appunti", "Calendar": "Calendario", "Reminders": "Promemoria",
  "Calculator": "Calcolatrice", "Conversions": "Conversioni", "Conversion": "Conversione",
  "Currency": "Valuta", "Direct links": "Link diretti", "Results": "Risultati",
  "Views": "Viste", "View": "Vista", "Command help": "Guida ai comandi",
  "More information": "Altre informazioni",
  "App": "App", "Window": "Finestra", "Action": "Azione", "Plugin": "Plugin", "Web": "Web",
  "Folder": "Cartella", "File": "File", "Hint": "Suggerimento", "Reminder": "Promemoria",
  "Needs a time": "Manca l’orario",
  "Open": "Apri", "Run": "Esegui", "Open folder": "Apri cartella", "Open in browser": "Apri nel browser",
  "Open in terminal": "Apri nel terminale", "Open settings": "Apri impostazioni",
  "Open view": "Apri vista", "Open panel": "Apri pannello", "Open URL": "Apri URL",
  "Open mount": "Apri volume", "Open plugin panel": "Apri il pannello del plugin",
  "Copy": "Copia", "Copy result": "Copia risultato", "Copy when ready": "Copia quando è pronto",
  "Copy command": "Copia comando", "Copy to clipboard": "Copia negli appunti",
  "Copy path": "Copia percorso", "Copy endpoint": "Copia indirizzo", "Copy ID": "Copia ID",
  "Copy unit name": "Copia nome unità",
  "Focus window": "Vai alla finestra", "Close window": "Chiudi finestra",
  "Set reminder": "Imposta promemoria", "Clear": "Cancella", "Connect": "Connetti",
  "Disconnect": "Disconnetti", "Follow logs": "Segui i log", "Manage network": "Gestisci rete",
  "Current default": "Predefinito attuale", "Set as default": "Imposta come predefinito",
  "Add to Google Calendar": "Aggiungi a Google Calendar", "Save .ics file": "Salva file .ics",
  "Open Spotify Jam": "Apri Spotify Jam", "Open Jam in Spotify": "Apri la Jam in Spotify",
  "Convert and join the Jam in Spotify": "Converti il link ed entra nella Jam in Spotify",
  "Turn on": "Attiva", "Turn off": "Disattiva",
  "Press ↵ again to confirm": "Premi di nuovo ↵ per confermare",
  "→  Browse folder": "→  Sfoglia cartella", "⌃C  Copy path": "⌃C  Copia percorso",
  "Settings not saved": "Impostazioni non salvate",
  "Set a reminder": "Imposta un promemoria",
  "Add a time — “in 20m”, “at 15:30”, “tomorrow at 9”": "Aggiungi un orario in inglese: “in 20m”, “at 15:30”, “tomorrow at 9”",
  "All day": "Tutto il giorno",
  "No active reminders": "Nessun promemoria attivo",
  "Try “remind me in 20m to …”": "Prova “remind me in 20m to …”",
  "Clear all reminders": "Cancella tutti i promemoria",
  "Loading exchange rate…": "Carico il tasso di cambio…",
  "Exchange rate unavailable": "Tasso di cambio non disponibile",
  "Ask AI": "Chiedi all’AI", "Ask AI…": "Chiedi all’AI…",
  "Enable AI in Spotlight Settings": "Attiva l’AI nelle impostazioni di Spotlight",
  "Floating": "Mobile", "Fullscreen": "Schermo intero", "Pinned": "Fissata",
  "Showing the first 200 items": "Mostro i primi 200 elementi",
  "Folder unavailable": "Cartella non disponibile", "Empty folder": "Cartella vuota",
  "Not a folder": "Non è una cartella",
  "Contents hidden for private files": "Contenuto nascosto per i file privati",

  // views
  "Listening ports": "Porte in ascolto", "SSH hosts": "Host SSH",
  "Docker containers": "Container Docker", "System and user services": "Servizi di sistema e utente",
  "Mounted filesystems": "Volumi montati", "Audio outputs and inputs": "Uscite e ingressi audio",
  "Audio outputs": "Uscite audio", "Audio inputs": "Ingressi audio",
  "Wi-Fi networks": "Reti Wi-Fi", "Paired Bluetooth devices": "Dispositivi Bluetooth associati",
  "Output": "Uscita", "Input": "Ingresso",
  "Default": "Predefinito", "Available": "Disponibile", "Muted": "Muto",
  "Connected": "Connesso", "Paired": "Associato", "Known host": "Host noto", "Saved host": "Host salvato",
  "partial list": "elenco parziale",
  "No saved SSH hosts · type a hostname": "Nessun host SSH salvato · scrivi un nome host",
  "Docker unavailable · check daemon access": "Docker non disponibile · controlla l’accesso al demone",
  "No loaded services": "Nessun servizio caricato",
  "Manage Wi-Fi…": "Gestisci Wi-Fi…",
  "No Wi-Fi networks · open Network panel": "Nessuna rete Wi-Fi · apri il pannello Rete",
  "Pair another device…": "Associa un altro dispositivo…",
  "No paired devices · open Bluetooth panel": "Nessun dispositivo associato · apri il pannello Bluetooth",

  // preview pane
  "Unit conversion": "Conversione di unità", "hex": "esadecimale", "octal": "ottale",
  "binary": "binario", "scientific": "notazione scientifica",
  "Loading other currencies…": "Carico le altre valute…",
  "European Central Bank": "Banca centrale europea",
  "Preview unavailable": "Anteprima non disponibile", "Loading preview…": "Carico l’anteprima…",
  "Binary file": "File binario", "Kind": "Tipo", "Size": "Dimensione", "Modified": "Modificato",
  "Lines": "Righe", "Entry no longer in history": "La voce non è più nella cronologia",
  "Loading entry…": "Carico la voce…", "excerpt": "estratto",
  "Category": "Categoria", "Runs": "Esegue", "Desktop ID": "ID desktop",
  "Workspace": "Workspace", "Monitor": "Monitor", "State": "Stato",
  "Endpoint": "Indirizzo", "Command": "Comando", "User": "Utente", "Started": "Avviato",
  "Host": "Host", "HostName": "Nome host", "Port": "Porta", "Identity": "Identità",
  "Image": "Immagine", "Status": "Stato", "Ports": "Porte", "Unit": "Unità", "Scope": "Ambito",
  "Since": "Da", "Main PID": "PID principale", "Memory": "Memoria", "Mounted at": "Montato in",
  "Used": "Usato", "Free": "Libero", "Device": "Dispositivo", "Yes": "Sì", "No": "No",
  "Network": "Rete", "Signal": "Segnale", "Security": "Sicurezza", "Address": "Indirizzo",
  "output": "uscita", "input": "ingresso", "user": "utente", "system": "sistema",
  "Loading details…": "Carico i dettagli…", "No preview": "Nessuna anteprima",
  "Image could not be loaded": "Impossibile caricare l’immagine",
  "Cached": "Dalla cache", "refresh unavailable": "aggiornamento non disponibile",
  "refreshing": "aggiornamento in corso",

  // languages for "tr … to …"
  "Arabic": "arabo", "Bulgarian": "bulgaro", "Czech": "ceco", "Danish": "danese", "German": "tedesco",
  "Greek": "greco", "English": "inglese", "Spanish": "spagnolo", "Estonian": "estone",
  "Finnish": "finlandese", "French": "francese", "Hebrew": "ebraico", "Hungarian": "ungherese",
  "Indonesian": "indonesiano", "Italian": "italiano", "Japanese": "giapponese",
  "Georgian": "georgiano", "Korean": "coreano", "Lithuanian": "lituano", "Latvian": "lettone",
  "Norwegian": "norvegese", "Dutch": "olandese", "Polish": "polacco", "Portuguese": "portoghese",
  "Portuguese (Brazilian)": "portoghese (brasiliano)", "Romanian": "rumeno", "Russian": "russo",
  "Slovak": "slovacco", "Slovenian": "sloveno", "Swedish": "svedese", "Turkish": "turco",
  "Ukrainian": "ucraino", "Vietnamese": "vietnamita", "Chinese": "cinese",
  "Chinese (traditional)": "cinese (tradizionale)",

  // panels and AI cards
  "Settings not saved: ": "Impostazioni non salvate: ",
  "Check the file": "Controlla il file",
  ". Retry after fixing it.": ". Correggilo e riprova.",
  "Changes save as you make them.": "Le modifiche si salvano subito.",
  "Retry save": "Riprova a salvare",
  "Edit file": "Modifica file",
  "General": "Generali",
  "Search": "Ricerca",
  "Appearance": "Aspetto",
  "APPEARANCE": "ASPETTO",
  "SOURCES": "FONTI",
  "CURRENCY": "VALUTA",
  "RESULTS": "RISULTATI",
  "SHORTCUT": "SCORCIATOIA",
  "MAINTENANCE": "MANUTENZIONE",
  "ARTIFACTS": "SCHEDE",
  "Vertical position": "Posizione verticale",
  "0% is the top, 50% is the default, 100% is the bottom. Results grow downward; small screens limit movement.": "0% in alto, 50% predefinito, 100% in basso. Puoi anche trascinare la finestra; sugli schermi piccoli il margine è ridotto.",
  "Horizontal position": "Posizione orizzontale",
  "0% is the left, 50% is the center, 100% is the right. Narrow screens limit movement.": "0% a sinistra, 50% al centro, 100% a destra. Puoi anche trascinare la finestra; sugli schermi stretti il margine è ridotto.",
  "Preview pane": "Riquadro di anteprima",
  "Show details for the selected result beside the list: conversions, file contents, clipboard entries and more.": "Mostra accanto all’elenco i dettagli del risultato selezionato: conversioni, contenuto dei file, appunti e altro.",
  "Reduce motion": "Riduci animazioni",
  "Skip Spotlight's opening, closing and resizing animations.": "Salta le animazioni di apertura, chiusura e ridimensionamento.",
  "Files and folders": "File e cartelle",
  "Find files in your home directory by name.": "Cerca per nome i file nella tua cartella Home.",
  "Include files in every search": "Includi i file in ogni ricerca",
  "When off, files only appear after you type f, f: or a path.": "Se disattivato, i file compaiono solo dopo f, f: o un percorso.",
  "Clipboard history": "Cronologia degli appunti",
  "Search what you copied earlier and copy it again with Enter.": "Cerca ciò che hai copiato e ricopialo con Invio.",
  "Include clipboard in every search": "Includi gli appunti in ogni ricerca",
  "When off, clipboard entries only appear after you type cb, cb: or clip.": "Se disattivato, gli appunti compaiono solo dopo cb, cb: o clip.",
  "Learn from your choices": "Impara dalle tue scelte",
  "Results you pick often move up over time. Nothing leaves this machine.": "I risultati che scegli spesso salgono col tempo. Nulla lascia questo computer.",
  "Search suggestions": "Suggerimenti di ricerca",
  "Complete your query while you type. Queries are sent to ": "Completa la ricerca mentre scrivi. Il testo viene inviato a ",
  ", so this is off by default.": ", perciò di norma è disattivato.",
  "Search suggestions shown": "Suggerimenti mostrati",
  "How many suggestions the web provider may add. Zero hides them.": "Quanti suggerimenti può aggiungere il motore di ricerca. Zero li nasconde.",
  "Web search engine": "Motore di ricerca",
  "Where the web search result opens when you press Enter, and which provider answers search suggestions.": "Dove si apre la ricerca web con Invio e chi fornisce i suggerimenti.",
  "Currency rates": "Tassi di cambio",
  "Fetch rates from Frankfurter for complete currency queries.": "Scarica i tassi da Frankfurter per le conversioni di valuta complete.",
  "Default currency": "Valuta predefinita",
  "Type a 3-letter currency code, or leave blank. Explicit targets take priority.": "Scrivi un codice di 3 lettere o lascia vuoto. La valuta indicata nella ricerca ha la precedenza.",
  "Enter a supported 3-letter currency code, or clear the field.": "Inserisci un codice di 3 lettere supportato o svuota il campo.",
  "Results shown": "Risultati mostrati",
  "How many rows the list holds before it stops adding more.": "Numero massimo di righe nell’elenco.",
  "Applications shown": "Applicazioni mostrate",
  "How many application matches a query can contribute.": "Numero massimo di applicazioni per ricerca.",
  "Open Spotlight": "Apri Spotlight",
  "The shortcut that opens this launcher from anywhere.": "La scorciatoia che apre Spotlight da ovunque.",
  "No shortcut is set yet. Pick one to open Spotlight from anywhere.": "Nessuna scorciatoia impostata. Scegline una per aprire Spotlight da ovunque.",
  "None": "Nessuna",
  "Change": "Cambia",
  "Setup and data": "Configurazione e dati",
  "Run the tour again, open the folder holding the learning data, or clear that data.": "Ripeti la guida, apri la cartella dei dati appresi o cancellali.",
  "Run setup tour": "Avvia la guida",
  "Data folder": "Cartella dati",
  "Press again to reset": "Premi di nuovo per azzerare",
  "Learning data cleared": "Dati appresi cancellati",
  "Reset learning data": "Azzera i dati appresi",
  "Esc closes": "Esc chiude",
  "Done": "Fine",
  "open an app": "apri un’app",
  "find a file": "trova un file",
  "calculate": "calcola",
  "convert units": "converti unità",
  "set a reminder": "imposta un promemoria",
  "translate": "traduci",
  "Welcome to Spotlight": "Benvenuto in Spotlight",
  "Choose your shortcut": "Scegli la scorciatoia",
  "What should Spotlight search?": "Cosa deve cercare Spotlight?",
  "You're all set": "Tutto pronto",
  "One search box for apps, files, your clipboard, quick calculations and the web. Five short steps, skip any of them.": "Un’unica casella per app, file, appunti, calcoli rapidi e web. Cinque brevi passaggi, tutti facoltativi.",
  "This key combination opens Spotlight from anywhere. Pick a preset or press your own.": "Questa combinazione apre Spotlight da ovunque. Scegline una pronta o premi la tua.",
  "You can change all of this later under Spotlight Settings.": "Potrai cambiare tutto più avanti nelle impostazioni di Spotlight.",
  "AI is optional. Each ai: request is sent to your selected provider only after you press Enter.": "L’AI è facoltativa. Ogni richiesta ai: viene inviata al fornitore scelto solo dopo Invio.",
  "Open Spotlight and start typing. A few things to try:": "Apri Spotlight e inizia a scrivere. Alcune cose da provare:",
  "Your current shortcut": "La scorciatoia attuale",
  "Spotlight has no shortcut yet. Pick one below.": "Spotlight non ha ancora una scorciatoia. Scegline una qui sotto.",
  "This is already your shortcut.": "È già la tua scorciatoia.",
  "Currently opens ": "Ora apre ",
  "Already assigned": "Già assegnata",
  ". Spotlight will take it over.": ". Passerà a Spotlight.",
  "Free to use.": "Libera.",
  "Get started": "Inizia",
  "Continue": "Continua",
  "Replace and set": "Sostituisci e imposta",
  "Set shortcut": "Imposta",
  "Finish": "Termina",
  "Saving...": "Salvataggio…",
  "Shortcut set to ": "Scorciatoia impostata: ",
  "Restored ": "Ripristinata: ",
  "Shortcut removed": "Scorciatoia rimossa",
  "Shortcut saved, but Hyprland could not reload it.": "Scorciatoia salvata, ma Hyprland non è riuscito a ricaricarla.",
  "Could not write the shortcut. Edit ~/.config/hypr/hyprland.conf by hand.": "Impossibile salvare la scorciatoia. Modifica a mano ~/.config/hypr/hyprland.conf.",
  "Skip tour": "Salta la guida",
  "Search everything": "Cerca tutto",
  "Find apps, windows, files, clipboard entries and commands from a single search box.": "Trova app, finestre, file, appunti e comandi da un’unica casella.",
  "Get answers inline": "Risposte immediate",
  "Calculate, convert units, set reminders, translate text or search the web without opening anything.": "Calcola, converti unità, imposta promemoria, traduci o cerca sul web senza aprire altro.",
  "Keyboard first": "Tutto da tastiera",
  "Enter opens the result, Ctrl + Enter runs the secondary action, Tab completes, Esc closes.": "Invio apre il risultato, Ctrl + Invio esegue l’azione secondaria, Tab completa, Esc chiude.",
  "Press your shortcut": "Premi la scorciatoia",
  "Click here to record a shortcut": "Clicca qui per registrare una scorciatoia",
  "Listening. If nothing happens, Hyprland already uses that combination.": "In ascolto. Se non succede nulla, Hyprland usa già quella combinazione.",
  "Or pick a preset below.": "Oppure scegline una qui sotto.",
  "Presets": "Predefinite",
  "Undo": "Annulla",
  "Restore ": "Ripristina ",
  "Apps, windows and commands are always included.": "App, finestre e comandi sono sempre inclusi.",
  "opens Spotlight from anywhere": "apre Spotlight da ovunque",
  "󰁍  Back": "󰁍  Indietro",
  "Send ai: queries to your selected CLI. Answers and commands stay in Spotlight; commands run only when you press Enter in a terminal.": "Invia le richieste ai: alla CLI scelta. Risposte e comandi restano in Spotlight; i comandi partono solo quando premi Invio in un terminale.",
  "AI provider": "Fornitore AI",
  "Use an installed and signed-in Claude or Codex CLI. Queries are sent to that provider.": "Usa la CLI di Claude o Codex installata e con accesso effettuato. Le richieste vengono inviate a quel fornitore.",
  "AI model": "Modello AI",
  "Available models from the selected CLI's local catalog.": "Modelli disponibili nel catalogo locale della CLI scelta.",
  "Thinking level": "Livello di ragionamento",
  "Levels supported by the selected model; choose a model to set one.": "Livelli supportati dal modello; scegli un modello per impostarlo.",
  "AI web search": "Ricerca web dell’AI",
  "Allow the selected AI provider to search the web for current information.": "Consenti al fornitore scelto di cercare sul web informazioni aggiornate.",
  "Image action failed": "Operazione sull’immagine non riuscita",
  "Saving…": "Salvataggio…",
  "Applying…": "Applicazione…",
  "← Results": "← Risultati",
  "Cancel": "Annulla",
  "Cancel AI request": "Annulla la richiesta AI",
  "Copy answer": "Copia risposta",
  "Weather": "Meteo",
  "Weather default location": "Località meteo predefinita",
  "Used only for weather questions without a place. A place in your question wins.": "Usata solo per domande sul meteo senza località. Se la domanda ne indica una, vale quella.",
  "City, region": "Città, regione",
  "Weather cards need AI web search. Spotlight does not fetch weather data itself.": "Le schede meteo richiedono la ricerca web dell’AI. Spotlight non scarica dati meteo da sé.",
  "No shortcut yet": "Nessuna scorciatoia",
  "󰆏  Copy": "󰆏  Copia",
  "None or USD": "Vuoto o USD",
  "Checked ": "Verificato ",
  "Total": "Totale",
  "Hover or use ← → for exact values": "Passa sopra o usa ← → per i valori esatti",
  "All done": "Tutto fatto",
  "Your progress": "Avanzamento",
  "Copy checklist": "Copia elenco",
  "Reset": "Azzera",
  "Reset checklist progress": "Azzera l’avanzamento",
  "✓ Suggested pick": "✓ Scelta consigliata",
  "Option": "Opzione",
  "Source ↗": "Fonte ↗",
  "Copy comparison": "Copia confronto",
  "Measured locally · snapshot, not live monitoring": "Misurato in locale · istantanea, non monitoraggio in tempo reale",
  " logical CPUs · 200 ms sample": " CPU logiche · campione di 200 ms",
  " available of ": " disponibili su ",
  " used of ": " usati su ",
  "Sizes include hidden folders. A partial scan may omit larger folders not reached within three seconds.": "Le dimensioni includono le cartelle nascoste. Una scansione parziale può saltare cartelle grandi non raggiunte in tre secondi.",
  "System services": "Servizi di sistema",
  "User services": "Servizi utente",
  " active · ": " attivi · ",
  " · partial list": " · elenco parziale",
  "Copy snapshot": "Copia istantanea",
  "Previous connection": "Collegamento precedente",
  "Next connection": "Collegamento successivo",
  ": show outgoing connection": ": mostra il collegamento in uscita",
  "Copy diagram": "Copia diagramma",
  "PREVIEW ONLY · NO FILES CHANGED": "SOLO ANTEPRIMA · NESSUN FILE MODIFICATO",
  "No changes": "Nessuna modifica",
  "Copy proposed config": "Copia configurazione proposta",
  "Copy proposed configuration for ": "Copia la configurazione proposta per ",
  "Copy diff": "Copia diff",
  "Copy diff for ": "Copia il diff di ",
  "Save": "Salva",
  "Save ": "Salva ",
  "Apply": "Applica",
  "Apply ": "Applica ",
  " as wallpaper": " come sfondo",
  "Save keeps a copy in Pictures/Spotlight. Apply saves it and changes your wallpaper. Check the source license before reuse.": "Salva ne conserva una copia in Immagini/Spotlight. Applica la salva e cambia lo sfondo. Controlla la licenza della fonte prima di riusarla.",
  "Map preview unavailable": "Anteprima mappa non disponibile",
  "Loading map…": "Carico la mappa…",
  "Open in OpenStreetMap ↗": "Apri in OpenStreetMap ↗",
  "Select a swatch to copy its HEX value": "Scegli un colore per copiarne il codice HEX",
  "Copy ": "Copia ",
  "A little preview": "Una piccola anteprima",
  "Background · accent · action": "Sfondo · accento · azione",
  "Button": "Pulsante",
  "Copy palette": "Copia palette",
  "Rating · ": "Valutazione · ",
  "Rating not verified": "Valutazione non verificata",
  "View map ↗": "Vedi mappa ↗",
  "View ": "Vedi ",
  "Copy address": "Copia indirizzo",
  "Open source for ": "Apri la fonte di ",
  "Completed": "Completato",
  "Current": "In corso",
  "Copy timeline": "Copia cronologia",
  "Forecast unavailable": "Previsioni non disponibili",
  "Rain probability": "Probabilità di pioggia",
  "FORECAST · ": "PREVISIONI · ",
  "Checked": "Verificato",
  "MEMORY": "MEMORIA",
  "% used": "% usato",
  "LARGEST HOME FOLDERS": "CARTELLE PIÙ GRANDI NELLA HOME",
  " · PARTIAL SCAN": " · SCANSIONE PARZIALE",
  "%1 of %2 completed": "%1 di %2 completati",
  "CONNECTION %1 OF %2": "COLLEGAMENTO %1 DI %2",
  "Checked %1 UTC": "Verificato alle %1 UTC",
  "THINKING": "STO PENSANDO",
  "ERROR": "ERRORE",
  "ANSWER": "RISPOSTA",
  "COMMAND %1": "COMANDO %1",
  "Starting…": "Avvio…",
  "Set one any time in Spotlight Settings.": "Puoi impostarla quando vuoi dalle impostazioni di Spotlight.",
  "Spotlight answer is ready": "La risposta di Spotlight è pronta",
  "Spotlight AI could not finish": "L’AI di Spotlight non ha completato",
  "Open Spotlight to read your answer.": "Apri Spotlight per leggere la risposta.",
  "Open Spotlight to review the error.": "Apri Spotlight per vedere l’errore.",
  "Could not start AI": "Impossibile avviare l’AI",
  "AI did not return an answer": "L’AI non ha restituito una risposta",
  "AI stopped before returning an answer": "L’AI si è interrotta prima di rispondere",
  "AI did not return a structured answer": "L’AI non ha restituito una risposta strutturata",
  "AI returned an invalid response": "L’AI ha restituito una risposta non valida",
  "AI response exceeded its time or size limit": "La risposta dell’AI ha superato il limite di tempo o dimensione",
  "AI query must be 1–512 characters": "La domanda deve avere da 1 a 512 caratteri",
  "Collecting local system snapshot…": "Raccolgo i dati del sistema…",
  "Loading image previews…": "Carico le anteprime delle immagini…",
  "Wallpaper applied": "Sfondo applicato",
  "Saved to Pictures/Spotlight": "Salvata in Immagini/Spotlight",
  "CLI default": "Predefinito della CLI",
  "Model default": "Predefinito del modello",
  "recommended": "consigliata",
  "current": "attuale",

  // command catalogue
  "Spotlight Settings": "Impostazioni di Spotlight",
  "Search, AI, weather location and result limits": "Ricerca, AI, località meteo e numero di risultati",
  "Edit spotlight.json": "Modifica spotlight.json",
  "Open Spotlight Folder": "Apri la cartella di Spotlight",
  "Open the installed Spotlight files": "Apri i file di Spotlight installati",
  "Open Spotlight Data Folder": "Apri la cartella dati di Spotlight",
  "Open local ranking data": "Apri i dati locali sull’ordine dei risultati",
  "Run Setup Tour": "Avvia la configurazione guidata",
  "Shortcut, search sources and a quick try-out": "Scorciatoia, fonti di ricerca e una breve prova",
  "Screenshot Region": "Schermata di un’area",
  "Select an area": "Seleziona un’area",
  "Screenshot Window": "Schermata della finestra",
  "Capture focused window": "Cattura la finestra attiva",
  "Screenshot Full Screen": "Schermata intera",
  "Whole display": "Tutto lo schermo",
  "Capture Text (OCR)": "Cattura testo (OCR)",
  "Read text off the screen": "Leggi il testo sullo schermo",
  "Color Picker": "Contagocce",
  "Pick a hex color off screen": "Preleva un colore dallo schermo",
  "Start Screen Recording": "Avvia registrazione schermo",
  "Record a region": "Registra un’area",
  "Record Full Screen": "Registra schermo intero",
  "Record the whole display": "Registra tutto lo schermo",
  "Stop Screen Recording": "Ferma registrazione schermo",
  "End the active recording": "Termina la registrazione in corso",
  "Toggle Dark Mode": "Modalità scura",
  "Switch Macish dark / light": "Passa tra tema chiaro e scuro",
  "Change Theme": "Cambia tema",
  "Change Background": "Cambia sfondo",
  "Open Pictures folder": "Apri la cartella Immagini",
  "Toggle Night Light": "Luce notturna",
  "Warm the screen (hyprsunset)": "Scalda i colori dello schermo (hyprsunset)",
  "Toggle Status Bar": "Barra di stato",
  "Show or hide Waybar": "Mostra o nascondi Waybar",
  "Keybindings": "Scorciatoie da tastiera",
  "Inspect Hyprland keybindings": "Elenco delle scorciatoie di Hyprland",
  "Toggle Window Gaps": "Spazi tra le finestre",
  "Zero gaps or default": "Nessuno spazio o predefinito",
  "Toggle Window Transparency": "Trasparenza finestra",
  "For the focused window": "Per la finestra attiva",
  "Toggle Workspace Layout": "Layout del workspace",
  "Master instead of dwindle": "Master invece di dwindle",
  "Toggle Tiled Fullscreen": "Schermo intero affiancato",
  "Toggle Do Not Disturb": "Non disturbare",
  "Silence notifications": "Silenzia le notifiche",
  "Toggle Stay Awake": "Resta attivo",
  "Pause hypridle and auto-lock": "Sospende hypridle e il blocco automatico",
  "Toggle Bluetooth": "Bluetooth",
  "Radio on or off": "Accendi o spegni la radio",
  "Toggle Wi-Fi": "Wi-Fi",
  "Toggle Speaker": "Altoparlanti",
  "Mute or unmute output": "Attiva o disattiva l’audio in uscita",
  "Toggle Microphone": "Microfono",
  "Mute or unmute input": "Attiva o disattiva il microfono",
  "Open Nautilus file manager": "Apri il gestore file Nautilus",
  "Terminal": "Terminale",
  "Open a terminal": "Apri un terminale",
  "Editor": "Editor",
  "Open the default editor": "Apri l’editor predefinito",
  "About This System": "Informazioni sul sistema",
  "fastfetch system info": "Dettagli del sistema con fastfetch",
  "Update Ubuntu Packages": "Aggiorna i pacchetti Ubuntu",
  "apt update & upgrade": "apt update e upgrade",
  "Restart Spotlight": "Riavvia Spotlight",
  "Reload Quickshell overlay": "Ricarica l’interfaccia Quickshell",
  "Reload Hyprland Config": "Ricarica la configurazione di Hyprland",
  "Re-read hyprland.conf": "Rilegge la configurazione di Hyprland",
  "Lock Screen": "Blocca schermo",
  "Lock with hyprlock": "Blocca con hyprlock",
  "Suspend": "Sospendi",
  "Put the machine to sleep": "Metti il computer in sospensione",
  "Log Out": "Esci dalla sessione",
  "Exit Hyprland session": "Chiudi la sessione di Hyprland",
  "Restart": "Riavvia",
  "Reboot the machine": "Riavvia il computer",
  "Shut Down": "Spegni",
  "Power off": "Spegni il computer",
  "Ubuntu Docs": "Documentazione di Ubuntu",
  "Ubuntu Packages": "Pacchetti Ubuntu",
  "Hyprland Wiki": "Wiki di Hyprland"
}

// A view's plural noun, as lib/Views.js builds sentences around it.
var NOUNS = {
  "listening ports": "porte in ascolto", "SSH hosts": "host SSH", "containers": "container",
  "services": "servizi", "mounts": "volumi", "audio devices": "dispositivi audio",
  "Wi-Fi networks": "reti Wi-Fi", "Bluetooth devices": "dispositivi Bluetooth"
}

var DAYS = { today: "oggi", tomorrow: "domani", Sun: "domenica", Mon: "lunedì", Tue: "martedì",
             Wed: "mercoledì", Thu: "giovedì", Fri: "venerdì", Sat: "sabato" }

function noun(value) {
  var text = String(value)
  if (owned.call(NOUNS, text)) return NOUNS[text]
  var lower = text.charAt(0).toLowerCase() + text.slice(1)
  return owned.call(NOUNS, lower) ? NOUNS[lower] : null
}

// NaturalTime's "tomorrow at 09:00".
function when(value) {
  return String(value).replace(/^(today|tomorrow|Sun|Mon|Tue|Wed|Thu|Fri|Sat)\b/,
    function(day) { return DAYS[day] }).replace(/ at (\d)/, " alle $1")
}

// Sentences with a variable part. A handler returns null to pass.
var PATTERNS_IT = [
  [/^Showing the first (\d+) entries$/, function(m) { return "Mostro i primi " + m[1] + " elementi" }],
  [/^Search (.+) for “(.*)”$/, function(m) { return "Cerca “" + m[2] + "” su " + m[1] }],
  [/^Search (.+)$/, function(m) { return "Cerca su " + m[1] }],
  [/^Translate to (.+)$/, function(m) { return "Traduci in " + (IT[m[1]] || m[1]) }],
  [/^Ask (Claude|Codex)$/, function(m) { return "Chiedi a " + m[1] }],
  [/^Type a search after “(.*)”$/, function(m) { return "Scrivi cosa cercare dopo “" + m[1] + "”" }],
  [/^This filter searches (\w+) results only$/, function(m) { return "Questo filtro cerca solo tra i risultati di tipo " + m[1] }],
  [/^No tldr page for “(.*)”$/, function(m) { return "Nessuna pagina tldr per “" + m[1] + "”" }],
  [/^Connect to (.+)$/, function(m) { return "Connetti a " + m[1] }],
  [/^Notify ([^·]+)$/, function(m) { return "Avviso " + when(m[1]) }],
  [/^in (\d.*)$/, function(m) { return "tra " + m[1] }],
  [/^at (\d.*)$/, function(m) { return "alle " + m[1] }],
  [/^((today|tomorrow|Sun|Mon|Tue|Wed|Thu|Fri|Sat)( at \d.*)?)$/, function(m) { return when(m[1]) }],
  [/^(\d+) active$/, function(m) { return m[1] === "1" ? "1 attivo" : m[1] + " attivi" }],
  [/^(\d+)% signal$/, function(m) { return "segnale " + m[1] + "%" }],
  [/^Port (\d+)$/, function(m) { return "Porta " + m[1] }],
  [/^(\d+\+?) items$/, function(m) { return m[1] + " elementi" }],
  [/^(\d+) characters$/, function(m) { return m[1] + " caratteri" }],
  [/^(\d+) lines?$/, function(m) { return m[1] === "1" ? "1 riga" : m[1] + " righe" }],
  [/^(.+) of (.+) \((\d+)%\)$/, function(m) { return m[1] + " di " + m[2] + " (" + m[3] + "%)" }],
  [/^(Rates: )?European Central Bank, (.+)$/, function(m) { return (m[1] ? "Tassi: " : "") + "Banca centrale europea, " + m[2] }],
  [/^Loading (.+)…$/, function(m) { var n = noun(m[1]); return n ? "Caricamento " + n + "…" : null }],
  [/^No matching (.+)$/, function(m) { var n = noun(m[1]); return n ? "Nessun risultato tra: " + n : null }],
  [/^Could not list all (.+)$/, function(m) { var n = noun(m[1]); return n ? "Impossibile elencare tutto: " + n : null }],
  [/^No (.+)$/, function(m) { var n = noun(m[1]); return n ? "Nessun elemento: " + n : null }],
  [/^(.+) unavailable$/, function(m) { var n = noun(m[1]); return n ? "Elenco non disponibile: " + n : null }],
  [/^Spotlight settings not saved(.*)$/, function(m) { return "Impostazioni di Spotlight non salvate" + m[1] }],
  [/^(Claude|Codex) CLI is not installed$/, function(m) { return "La CLI di " + m[1] + " non è installata" }],
  [/^(Claude|Codex) CLI failed(?:: (.*))?$/, function(m) { return "La CLI di " + m[1] + " ha dato errore" + (m[2] ? ": " + m[2] : "; controlla l’accesso e la connessione") }]
]

function lookup(text) {
  if (owned.call(IT, text)) return IT[text]
  for (var i = 0; i < PATTERNS_IT.length; i++) {
    var match = PATTERNS_IT[i][0].exec(text)
    if (!match) continue
    var out = PATTERNS_IT[i][1](match)
    if (out !== null) return out
  }
  return null
}

// translate("it", "Opens %1", "x") — a template first looks itself up, then
// takes its arguments. Joined captions ("Connected · 70% signal") translate
// part by part.
function translate(lang, text) {
  var value = String(text === undefined || text === null ? "" : text)
  var args = Array.prototype.slice.call(arguments, 2)
  var out = value
  if (lang === "it" && value) {
    var found = lookup(value)
    if (found === null && value.indexOf(" · ") >= 0)
      found = value.split(" · ").map(function(part) {
        var hit = lookup(part)
        return hit === null ? part : hit
      }).join(" · ")
    if (found !== null) out = found
  }
  return args.length ? out.replace(/%(\d)/g, function(all, n) {
    return args[n - 1] === undefined ? all : String(args[n - 1])
  }) : out
}

// A catalogue command in the user's language. Its English title stays
// searchable.
function command(lang, entry) {
  if (lang !== "it") return entry
  var copy = {}
  for (var key in entry) copy[key] = entry[key]
  copy.title = translate(lang, entry.title)
  copy.subtitle = translate(lang, entry.subtitle || "")
  if (entry.secondaryLabel) copy.secondaryLabel = translate(lang, entry.secondaryLabel)
  copy.keywords = (entry.keywords || "") + " " + String(entry.title).toLowerCase()
  return copy
}

// Rows whose title is Spotlight's own wording. Every other title is content.
var OWN_TITLE = /^(web\.fallback|filter\.hint|reminder\.(none|clear|hint)|url\.jam|ai\.ask|tldr\.none|ssh\.direct:.*|[a-z]+\.(status|none|manage))$/
// Row kinds whose subtitle is content: paths, app descriptions, tldr text.
var CONTENT_SUBTITLE = /^(app|window|file|clipcopy)$/

function rowTitle(lang, row) {
  var key = String(row.key || "")
  return OWN_TITLE.test(key) || /^port:/.test(key) && /^Port \d+$/.test(row.title)
    ? translate(lang, row.title) : row.title
}

function rowSubtitle(lang, row) {
  var key = String(row.key || "")
  if (CONTENT_SUBTITLE.test(row.kind) || /^(url\.open|tldr\.head|calc|unit|ai\.ask|cmd:|port:|docker:|mount:)/.test(key))
    return row.subtitle
  return translate(lang, row.subtitle)
}

// A preview pane's blocks. Headings and captions translate; names, file text
// and field values pass through unless they are one of Spotlight's own words.
function preview(lang, built) {
  if (lang !== "it" || !built || !built.blocks) return built
  function copy(object, changes) {
    var out = {}
    for (var key in object) out[key] = object[key]
    for (var changed in changes) out[changed] = changes[changed]
    return out
  }
  return { blocks: built.blocks.map(function(block) {
    if (block.type === "label" || block.type === "status" || block.type === "meta")
      return copy(block, { text: translate(lang, block.text) })
    if (block.type === "fields") return copy(block, { items: block.items.map(function(item) {
      return copy(item, { label: translate(lang, item.label),
                          value: item.mono ? item.value : translate(lang, item.value) })
    }) })
    if (block.type === "lines") return copy(block, { items: block.items.map(function(item) {
      return copy(item, { note: translate(lang, item.note) })
    }) })
    return block
  }) }
}

if (typeof module !== "undefined") {
  module.exports = { IT: IT, language: language, translate: translate, command: command,
    rowTitle: rowTitle, rowSubtitle: rowSubtitle, preview: preview }
}
