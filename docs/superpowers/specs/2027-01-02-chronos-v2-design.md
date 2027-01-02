# Chronos v2.0 — Documento di Progetto (Design Specification)

**Data:** 2 Gennaio 2027  
**Destinatario:** Mattia (`tiasimo`)  
**Dispositivi target:** Samsung Galaxy S26 Ultra (smartphone, One UI) e Samsung Galaxy Tab S10 Ultra (tablet, One UI)  
**Repository:** `https://github.com/tiasimo/Chronos` (pubblico, CI Android + Release APK firmata stabilmente)  
**Design System di riferimento:** [docs/DESIGN.md](../../DESIGN.md)

---

## 1. Intento e Perché

Mattia vuole **un'unica applicazione personale fatta su misura**, abbastanza bella, viva e interattiva da invogliarlo ad aprirla ogni giorno, e abbastanza rapida e pratica da sostituire il calendario di sistema (con **Widget Android Calendario Mensile**, **notifiche locali** e **ricorrenze**) raccogliendo tutta la sua vita quotidiana in un posto solo: **impegni e task in arretrato**, **calendario (incluso AC Milan)**, **allenamento**, **studio universitario (Scienze Motorie)**, **appunti operativi e contatti per le schede clienti PT**, **dati del Samsung Galaxy Watch Ultra 2**, **resoconto giornaliero/settimanale da `tiasimo/Atlas`** e **finanze personali**.

---

## 2. Obiettivi, Non-Obiettivi e Anti-Obiettivi

### Obiettivi
- **Cabina di regia unica:** Home centrata su **Oggi + Task in arretrato**, così niente resta dimenticato e ogni modulo (eccetto Finanze) converge automaticamente in Agenda e Home.
- **Sostituire davvero il calendario Android:** calendario mensile grande sempre visibile in app + **Widget Android Calendario Mensile** nativo ridimensionabile su Galaxy S26 Ultra e Tab S10 Ultra + **notifiche locali Android** opzionali per ogni voce + **impegni/task ricorrenti** e `.ics` `RRULE`.
- **Bello, fluido e vivo:** `SliverAppBar` elastico con **Living Diorama Header** (12 artwork dark-AMOLED + overlay interattivo 60fps cliccabile + ciclo luce Alba/Giorno/Tramonto/Notte) fuso con una **Bento Grid vellutata** definita in `docs/DESIGN.md`, animazioni fisiche morbide e zero emoji di sistema.
- **Partenza 100% pulita:** al primo avvio nessun dato finto; un **Wizard guidato in 4 step** crea il profilo, sceglie moduli/sensori/notifiche e collega GitHub Gist (`Atlas` + sync multi-dispositivo), Watch Ultra 2, AC Milan e calendari esterni.
- **Manutenzione zero:** sincronizzazione bidirezionale S26 Ultra ↔ Tab S10 Ultra senza conflitti, lettura automatica `tiasimo/Atlas` (`lorewatch-sync.json`), partite e risultati **AC Milan** automatici in Agenda, e **auto-updater in-app** firmato stabilmente.

### Non-Obiettivi
- **Non è un software per compilare schede clienti complete:** Mattia compila già le schede dei clienti su un sito esterno; la sezione Lavoro gestisce **clienti + contatti rapidi (telefono/WhatsApp/email)** e le **schede da preparare** con scadenza e **note strutturate** (giorni/settimana, divisione allenamenti, durata, esigenze).
- **Non è un sostituto clinico di Samsung Health:** Salute legge automaticamente i dati dal Galaxy Watch Ultra 2 via Android Health Connect e li replica anche sul Tab S10 Ultra, senza obbligare inserimenti manuali complessi.
- **Finanze non entra mai in Agenda/Oggi:** movimenti e anticipi restano strettamente isolati nel modulo Finanze.
- **Nessuna Focus Room in Studio** e **nessuno scaffale libri in Atlas**.

### Anti-Obiettivi (cosa renderebbe l'app un fallimento)
- Diventare un "secondo lavoro" pieno di campi obbligatori o widget finti/riempitivi.
- Intasare gli arretrati con eventi passati (turni lavoro, partite Milan già giocate) o accumulare decine di copie di una stessa task ricorrente saltata.
- Perdere modifiche facendo sync tra telefono e tablet, o vedere il tablet azzerare i dati Salute letti dal Watch sull'S26 Ultra.
- UI pesante, scattosa, con testi poco leggibili sugli sfondi o layout rotti tra tablet e smartphone.

---

## 3. Approcci Valutati e Scelta

1. **Approccio A — "Living Diorama × Bento Unificato" *(SCELTO DA MATTIA)***  
   Un unico design system vellutato (`docs/DESIGN.md`) abbinato in cima a ogni modulo a un **Diorama Panoramico Vivo elastico (`SliverAppBar`)** con artwork dedicati ai mondi di Mattia + layer interattivo 60fps cliccabile (e switch *Tema Unico* nel Profilo).
2. **Approccio B — "Atmosfera Unica Naturale"**  
   Un solo paesaggio giorno/notte/stagioni senza temi dedicati ai mondi di Mattia. Scartato perché toglie personalità su misura.
3. **Approccio C — "Operativo Ultra-Denso (Diorama solo su Home e Agenda)"**  
   Header statici sugli altri 6 moduli. Scartato perché riduce interattività e il vantaggio di velocità è già garantito dallo `SliverAppBar` elastico dell'Approccio A.

---

## 4. Architettura Dati: `Task` vs `Evento`, Ricorrenze & Notifiche

### 4.1 `ChronosItem` (`kind: task | event`)
| Caratteristica | **`Task`** (scheda PT da preparare, sessione studio, promemoria, allenamento) | **`Evento`** (turno lavoro, partita Milan, appello esame, log Atlas, Google Calendar) |
|---|---|---|
| Ha spunta di completamento | Sì (`done: bool`, assegna XP) | No (informativo/storico) |
| Data + ora | Data obbligatoria, ora opzionale (e durata opzionale) | Data obbligatoria, ora opzionale (e ora fine opzionale) |
| Se scade prima di oggi e non è completata | **Sale automaticamente in "In arretrato" sulla Home** con 2 tap: **Fatto** o **Sposta a oggi** | **Mai in arretrato:** resta nello storico dell'Agenda |
| Notifica Android | Opzionale (`none`, `atTime`, `15m`, `30m`, `1h`, `1d`) | Opzionale (`none`, `atTime`, `15m`, `30m`, `1h`, `1d`) |
| Ricorrenza | Opzionale (`none`, `daily`, `weekly(weekdays)`, `monthly`, `untilIso`). Se saltata, in *Arretrati* appare **solo l'ultima occorrenza scaduta** (mai pile di duplicati). | Opzionale (`none`, `daily`, `weekly(weekdays)`, `monthly`, `untilIso`) + supporto espansione **`RRULE`** da calendari `.ics`. |
| Accoppiamento 2-way (`linkedId`) | Completare, spostare a oggi o modificare aggiorna automaticamente il record sorgente (`PtBrief`, `StudySession`). Eliminare la task non cancella mai l'anagrafica/contatti del cliente. | Modificare data/ora aggiorna l'esame sorgente se collegato. |

### 4.2 Notifiche Locali Android *(confermato da Mattia)*
- Permesso `POST_NOTIFICATIONS` (Android 13+) richiesto durante l'Onboarding (o dal Profilo), più `RECEIVE_BOOT_COMPLETED` per ripristinare automaticamente tutte le notifiche al riavvio del dispositivo.
- Ogni `ChronosItem` porta `reminderMinutesBefore: int?` (`null` = nessuna, `0` = all'orario, `15`, `30`, `60`, `1440`).
- Toggle nel Profilo per notifica automatica pre-partita AC Milan (es. 30 min prima del calcio d'inizio).
- Rischedulazione automatica locale su entrambi i dispositivi dopo ogni sync Gist.

---

## 5. Design System & Navigazione (`docs/DESIGN.md`)

- **Palette Dark-AMOLED vellutata:** sfondo `#090D21` / `#0E1226`, superfici tonali `#161A2F` → `#1A1E33` → `#25293E`, bordi 1px discreti, accenti **Astral Indigo** (`#7C83FF` / `#BFC2FF`), **Celestial Gold** (`#EEC063`), **Bioluminescent Teal** (`#3CDDC7`) e **Rose** (`#FFB4AB`).
- **Tipografia:** Serif editoriale per titoli/saluti, sans pulito per controlli, monospace tabulare per numeri/orari/biometria/Euro. Zero emoji di sistema (solo icone vettoriali sottili coerenti).
- **Shell adattiva:**
  - **Galaxy Tab S10 Ultra (`>= 840dp`):** Rail sinistra traslucida (`82dp`) + Bento Grid 2/3 colonne.
  - **Galaxy S26 Ultra (`< 840dp`):** Dock basso fluttuante satinato + layout 1–2 colonne.
  - **Profilo:** icona circolare con iniziale e pallino sync live fissata in alto a destra (con margine riservato negli header).
- **Diorama Elastico (`SliverAppBar`):** `260dp` (tablet) / `210dp` (telefono), si compatta fluidamente a `72dp` allo scroll. Ciclo luce automatico in base all'ora (`Alba`, `Giorno`, `Tramonto`, `Notte`).

---

## 6. Specifica dei Moduli

### I 4 Pilastri Quotidiani
1. **Home (`Oggi`) — Cielo di Lugunica (`home_sky.jpg`)**
   - Diorama vivo con lanterne cliccabili (1 per task di oggi) che sbocciano con particelle e `+XP`; fuochi d'artificio al 100%.
   - **Striscia "In arretrato"** (solo `Task` scadute non completate) con 2 bottoni immediati: **Fatto ✓** e **Sposta a oggi**.
   - **Bento Grid:** Tessere *Oggi* (tap = spunta task; tap dettaglio = **Note / Modifica / Elimina**; aggiunta rapida), **Onda del Giorno (Day Wave)** con eventi/Milan/Atlas sull'ora reale, **Mini-card Acqua** (caraffa animata), **Emblema RPG evolutivo**, **Anelli Equilibrio Vita** (*Corpo / Studio / Atlas*) e **Heatmap Costanza** 16 settimane.

2. **Agenda (`Calendario`) — 4 Stagioni Vive (`cal_spring/summer/autumn/winter.jpg`) + AC Milan + Widget Android**
   - Diorama stagionale reale + particelle (petali, lucciole, foglie, neve).
   - **Calendario Mensile grande SEMPRE visibile** sia in vista *Giorno* che *Settimana*, con pallini colorati per Task, Eventi, Milan, Esami e Atlas.
   - **Calendario automatico AC Milan:** partite e risultati di Serie A / Coppe (via feed pubblico gratuito ESPN Soccer con cache 6h) inseriti come `Evento` (mai in arretrati) con avversario, competizione, orario e punteggio finale.
   - **Creazione rapida (`+ Nuovo`):** bottom sheet per **Task** o **Evento** con data, ora opzionale, ricorrenza, notifica e note.

3. **Allenamento (`Palestra`) — Portale del Monarca (`gym_sololeveling.jpg`)**
   - Diorama con rune settimanali orbitanti cliccabili (1 per scheda).
   - **Reset settimanale automatico ogni lunedì** (più bottone *Reset settimana*).
   - **Schede personalizzabili (`+ Crea / Modifica`):** tutti gli **11 gruppi muscolari + Sessione Cardio** (*Pettorali, Dorsali & Trapezi, Spalle/Deltoidi, Bicipiti, Tricipiti, Avambracci, Addome/Core, Quadricipiti, Femorali, Glutei, Polpacci, Cardio*).
   - Allenamento attivo con steppers peso/reps/minuti, timer recupero circolare (`60s / 90s / 120s`), **Anatomia scolpita Anteriore/Posteriore** e log 1-tap in Agenda.

4. **Studio (`Scienze Motorie`) — Biblioteca Arcana (`study_library.jpg`)**
   - Diorama reattivo in 3 stadi + candele fluttuanti cliccabili (1 per sessione) che salgono fino alla volta stellata al 100%.
   - **Esami:** aggiunta esame (`Evento` in Agenda + card calda countdown giorni, CFU e progresso).
   - **Sessioni di Studio:** aggiunta sessione (`Task` collegata in Agenda con materia, argomento, durata, data, ora opzionale, notifica e **note persistenti**). Nessuna Focus Room.

### I 4 Moduli di Supporto & Automazione
5. **Lavoro PT — Console Operativa Schede (`work_jarvis.jpg`)**
   - Diorama Stark HUD con Arc Reactor e anelli rotanti.
   - **Modello 1:N `PtClient` → `PtBrief`:**
     - **Clienti:** nome + contatti rapidi (**telefono con tap per WhatsApp o Chiamata**, email/Instagram opzionali).
     - **Schede da preparare (`PtBrief`):** data di consegna (crea una **`Task`** collegata 2-way in Agenda/Oggi), stato (`Da iniziare` / `In lavorazione` / `Consegnata`) e **note strutturate sempre visibili** (*Giorni/settimana*, *Divisione allenamenti / Split*, *Durata sessione*, *Note libere*).

6. **Salute — Stagno di Pandora (`health_pandora.jpg`) + Watch Ultra 2**
   - Diorama con increspature e ninfee bioluminescenti + Woodsprites.
   - **Samsung Galaxy Watch Ultra 2 via Android Health Connect:** passi, battito cardiaco (**Giorno / Settimana / Mese**), battito riposo, HRV, SpO2, sonno, kcal attive, BIA (tutti nascondibili nel Profilo).
   - **Caraffa d'acqua animata che versa** + **Arco Luna del Sonno trascinabile** + umore/energia leggeri.
   - **Storico giornaliero & Sync Watch → Tablet:** ogni giorno ha il suo record (`YYYY-MM-DD`, reset pulito a mezzanotte per acqua/passi/umore); i dati letti dal Watch Ultra 2 sull'S26 Ultra si sincronizzano nel Gist verso il Tab S10 Ultra senza mai venire sovrascritti dagli zeri del tablet.

7. **Atlas — Galeone nella Notte (`atlas_pirates.jpg`)**
   - Solo sfondo Pirati dei Caraibi + lanterne dorate cliccabili sulle onde. Nessuno scaffale libri.
   - **Resoconto `Oggi` / `Questa Settimana` / `Tutti`:** grandi KPI **Visione Totale** e **Lettura Totale** (tempo + pagine), barra 24h e log importati automaticamente da `tiasimo/Atlas` (`lorewatch-sync.json`, `gz` + `progress` + `manga_read`), ciascuno salvato come `Evento` storico in Agenda.

8. **Finanze — Il Pianeta del Tesoro (`finances_treasure_planet.jpg`)** *(isolato dall'Agenda)*
   - Diorama *Pianeta del Tesoro* cliccabile (+€50 rapido nel salvadanaio).
   - *Libero oggi* (budget editabile), movimenti `+/-` con data e categoria, **Salvadanaio visuale**, **Anticipi per Altri** multi-partecipante con divisione equa (`Totale ÷ N`) e spunta `Ricevuto ✓` per persona.

### Profilo, Primo Avvio, Widget Android & Auto-Updater
- **Primo Avvio (Onboarding 4 step):** app completamente vuota (zero demo), configura profilo/obiettivi, moduli/stile/Milan, connessioni (GitHub Token `ghp_...` scope `gist`, Health Connect, permessi notifiche, calendari `.ics`) e avvia.
- **Profilo (`profile_sanctuary.jpg`):** icona circolare in alto a destra; modifica dati, connessioni, calendari esterni (aggiungi/rinomina/colore/URL `.ics`/toggle), toggle AC Milan, moduli/sensori Watch e controllo aggiornamenti.
- **Widget Android Calendario Mensile (nativo Kotlin):** `ChronosMonthWidgetProvider` (`AppWidgetProvider` + `RemoteViews`) ridimensionabile per S26 Ultra e Tab S10 Ultra, griglia mensile scura con pallini colorati per giorno, frecce mese `<` / `>`, evidenziazione oggi e tap sul giorno che apre Chronos su quella data.
- **Auto-Updater In-App:** firma release stabile (`CHRONOS_KEYSTORE_B64`), manifest `latest.json` con SHA-256, banner automatico e installazione 1-tap.

---

## 7. Scelte Tecniche *(proposte da me — correggimi se preferisci altro)*

- **Clean break v2:** nuovo file Gist **`chronos-v2-sync.json`** e storage locale `chronos.state.v3` così la v2 parte 100% pulita e non va mai in conflitto con i test v1.
- **Sync multi-dispositivo per singolo elemento (con tombstones):** ogni entità (`ChronosItem`, `WorkoutPlan`, `StudyExam`, `StudySession`, `PtClient`, `PtBrief`, `FinanceTransaction`, `SharedAdvance`, `DailyHealthLog`) ha `updatedAt` e `deletedAt`, così se completi una task su S26 Ultra mentre modifichi una scheda sul Tab S10 Ultra sopravvivono entrambe e gli elementi eliminati non tornano mai indietro. Sync automatico ad apertura/ripresa/salvataggio (niente daemon invasivi che drenano la batteria su One UI).
- **Widget & Notifiche nativi Kotlin:** implementati direttamente in `MainActivity.kt`, `ChronosMonthWidgetProvider.kt` e `ChronosReminderReceiver.kt` (via `AlarmManager` + `NotificationManager` + `BOOT_COMPLETED`) generati/patchati da `scripts/configure_android.py` — zero dipendenze plugin fragili, massima compatibilità Android 14/15/16 e One UI.
- **Contatti rapidi PT:** apertura diretta WhatsApp (`https://wa.me/...`) e telefono (`tel:...`) via `Intent.ACTION_VIEW` nativo.
- **Feed AC Milan:** endpoint pubblico gratuito ESPN Soccer (Serie A + UEFA Champions/Coppe) con cache 6 ore e parsing fuso orario locale.
- **CI Quality Gate:** `flutter analyze --no-fatal-infos` + `flutter test` (unit test su `Task` vs `Evento` arretrati, ricorrenze, merge sync, parser Atlas/Milan + widget layout test sia Tablet `1280×800` che Mobile `390×844`) prima di pubblicare ogni Release APK.
