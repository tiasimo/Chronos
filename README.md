# Chronos · Personal Life OS

App Android nativa in **Flutter** progettata su misura per **Samsung Galaxy S26 Ultra** e **Samsung Galaxy Tab S10 Ultra**, costruita sullo stesso DNA visivo di [`tiasimo/Atlas`](https://github.com/tiasimo/Atlas).

## Funzionalità principali
- **Oggi**: cielo vivo *Re:Zero × Pianeta del Tesoro* che si illumina completando le Quest del giorno, score giornaliero, inserimento rapido in linguaggio naturale, feed automatico da **Atlas** e profilo RPG.
- **Agenda**: calendario mensile completo sempre visibile in vista *Giorno* e *Settimana*, **4 sfondi stagionali reali** (*Primavera, Estate, Autunno, Inverno*), creazione eventi & promemoria e sincronizzazione automatica da tutti i moduli + **Atlas**.
- **Palestra (Solo Leveling)**: gestione schede personalizzabili (*Push, Pull, Leg* o create da zero), tutti i gruppi muscolari + **Sessioni Cardio**, **reset settimanale automatico** (ogni lunedì) per vedere subito cosa hai allenato in settimana, timer di recupero e **mappa anatomica muscolare scolpita**.
- **Studio (Scienze Motorie)**: *Biblioteca Arcana* reattiva a 3 stadi (penombra → candele fluttuanti → volta stellata), esami con countdown e CFU, e registrazione sessioni di studio con materia, durata e note (sincronizzate automaticamente in Agenda e Oggi).
- **Atlas · Diario di Bordo**: tema *Pirati dei Caraibi*, lettura automatica dal Gist privato di **tiasimo/Atlas (`lorewatch-sync.json`)**, totali giornalieri di visione e lettura, barra oraria 24h e log storico immutabile.
- **Lavoro PT (J.A.R.V.I.S. / Iron Man)**: interfaccia olografica con nucleo Arc Reactor, schede clienti, telemetria carichi e archivio schede da fare con note persistenti (sincronizzate con Agenda e Oggi).
- **Salute (Pandora + Galaxy Watch Ultra)**: integrazione **Android Health Connect** per leggere Passi, Battito Cardiaco (grafico *Giornaliero / Settimanale / Mensile*), Sonno & fasi, SpO2, HRV, Stress, Composizione Corporea BIA, VO2 Max + bicchiere d'acqua animato a doppia onda, nutrizione & macro, mood ed energia.
- **Finanze (Il Pianeta del Tesoro)**: modulo separato dall'Agenda con *"Libero da spendere oggi"*, aggiunta/rimozione entrate e spese personalizzate, budget per categoria, salvadanaio visivo e **Anticipi per Altri** con divisione automatica su più partecipanti e spunta rimborso per persona.
- **Profilo (icona in alto a destra)**: dati personali, obiettivi giornalieri, **Connessioni & Sync** (*tiasimo/Atlas*, *Health Connect*, *Calendari Esterni* con aggiunta/rinomina/colore/spunta, *Sync multi-dispositivo S26 Ultra ↔ Tab S10 Ultra*) e attivazione/disattivazione di ogni modulo e sensore.

## Build APK automatica (GitHub Actions)
Ogni push su `main` (o avvio manuale da **Actions → Build Chronos Android**) verifica `flutter analyze` e compila gli APK release (`Chronos-arm64-v8a.apk`, `Chronos-armeabi-v7a.apk`) scaricabili dagli Artifact o dalle Release.
