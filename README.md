# NetMerge Studio

NetMerge Studio è un'applicazione macOS nativa in SwiftUI per installare, configurare e monitorare il motore ufficiale [Net-merge](https://github.com/net-merge/net-merge), senza modificarne il sorgente e senza richiedere Homebrew.

Il progetto richiede macOS 14 o successivo. Il bundle prodotto contiene eseguibili universali `arm64` e `x86_64` per Apple Silicon e Intel.

## Funzionalità implementate

- Dashboard SwiftUI con Dark/Light Mode, menu bar e grafici `Charts` in tempo reale.
- Icona macOS originale fornita come asset catalog multirisoluzione, con sorgente 1254×1254 e generazione ripetibile tramite `Scripts/generate-app-icon.sh`.
- Rilevamento di Wi-Fi, Ethernet, Thunderbolt e tethering USB (`enN`/`fethN`) usando le API Darwin e i contatori reali `if_data`.
- Telemetria per interfaccia: download, upload, byte totali e storico degli ultimi 120 campioni. Non esiste un generatore di dati demo.
- Qualità reale per link tramite sonde ICMP vincolate alla singola interfaccia: latenza media, jitter, perdita pacchetti e stato sintetico. Una sonda non disponibile resta esplicitamente tale.
- Profili locali per salvare e richiamare selezione dei link, pesi, limiti, IPv6 e raffreddamento hotspot, disponibili anche dalla menu bar.
- Notifiche macOS opzionali per disponibilità/perdita della route Internet sui link e arresto inatteso del motore.
- Lettura dello stato operativo ufficiale da `/var/run/net-merge/status.json`, con rifiuto dei dati più vecchi di 3,5 secondi.
- Selezione delle interfacce, pesi statici, limiti Mbit/s, modalità IPv6 e raffreddamento hotspot.
- Avvio headless con `net-merge run`; arresto e limiti attraverso i comandi ufficiali del motore.
- Ricerca di installazioni gestite, `/opt/net-merge`, `/usr/local/bin` e Homebrew, senza dipendere da Homebrew.
- Download dell'asset `net-merge-macos-universal.tar.gz` tramite GitHub Releases API.
- Verifica SHA-256 obbligatoria confrontando il file scaricato con il campo `digest` dell'asset GitHub.
- Installazione atomica, backup della versione precedente e rollback se la sostituzione non si completa.
- GUI e motore disaccoppiati: l'app non incorpora il binario Net-merge; il motore segue il proprio canale GitHub Releases e può essere aggiornato senza aggiornare la GUI.
- Helper privilegiato dedicato, log persistenti, diagnostica e messaggi di errore recuperabili.

## Architettura

| Modulo | Responsabilità |
| --- | --- |
| `EngineManager` | Trova installazioni esistenti, sceglie il binario, legge versione e stato ufficiale. |
| `EngineUpdater` | Interroga GitHub, seleziona l'asset universale, scarica, verifica SHA-256, estrae e installa. |
| `EngineController` | Avvia, arresta, applica limiti e richiede la pulizia delle route. |
| `NetworkMonitor` | Legge nomi hardware e contatori Darwin per produrre campioni reali per interfaccia. |
| `NetworkQualityMonitor` | Esegue sonde ICMP a bassa frequenza vincolate al link e interpreta esclusivamente l'output reale di macOS. |
| `PrivilegedHelper` | Esegue solo operazioni allowlistate su percorsi validati: installazione, rollback, avvio e cleanup. |

Il target `NetMergeCore` contiene modelli e servizi testabili. `NetMergeStudio` contiene l'interfaccia SwiftUI; `NetMergePrivilegedHelper` è un eseguibile separato inserito nel bundle.

## Contratto con Net-merge verificato

Prima dell'implementazione sono stati verificati il [README ufficiale](https://github.com/net-merge/net-merge/blob/main/README.md), [`docs/DEVELOPING.md`](https://github.com/net-merge/net-merge/blob/main/docs/DEVELOPING.md) e il sorgente di `cmd/net-merge` e `internal/state`.

NetMerge Studio usa soltanto questi contratti upstream:

```text
net-merge run
net-merge on | off | quit
net-merge status | list
net-merge limit <adapter> <Mbit/s>
net-merge cleanup
net-merge version

run: -include "Wi-Fi,Ethernet" -weight "Name=3"
     -ipv6 auto|on|off -phone-cooling -phone-cool 20
     -stats 0 -log <file>
```

La sorgente ufficiale conferma inoltre:

- scansione delle interfacce ogni 3 secondi;
- hardware macOS ammesso: `enN` e `fethN` con route predefinita;
- stato JSON aggiornato ogni secondo in `/var/run/net-merge/status.json`;
- limiti persistenti in `/Library/Application Support/net-merge/limits.json`;
- pesi automatici derivati dal traffico effettivamente inoltrato, senza speed test sintetici.

## Aggiornamento e rollback

1. `EngineUpdater` legge `releases/latest` con header GitHub ufficiali.
2. Accetta esclusivamente `net-merge-macos-universal.tar.gz` e richiede un digest `sha256:` di 64 cifre.
3. Scarica in `~/Library/Application Support/NetMergeStudio/Staging/<UUID>`.
4. Calcola SHA-256 in streaming con CryptoKit e interrompe l'operazione in caso di differenza.
5. Estrae con `/usr/bin/tar` e prova `net-merge version` prima di elevare i privilegi.
6. L'helper copia il file con `O_NOFOLLOW`, crea un candidato root-owned e ne prova nuovamente la versione.
7. `current` diventa `previous`; il candidato diventa `current` con rename atomici. Se un passaggio fallisce, `previous` viene ripristinato automaticamente.

Percorso gestito: `/Library/Application Support/NetMergeStudio/Engine/current/net-merge`.

Le installazioni preesistenti sono mostrate ma non sovrascritte. Per l'avvio privilegiato controllato dall'app è richiesta una copia gestita e verificata; l'installazione esistente continua a funzionare autonomamente.

## Modello dei privilegi

La UI non esegue comandi arbitrari come root. `PrivilegedHelperClient` presenta l'autenticazione amministratore di macOS e invoca l'eseguibile helper separato. L'helper:

- rifiuta l'esecuzione se non è root;
- espone solo `install-engine`, `restore-backup`, `start-engine` e `cleanup`;
- accetta per l'avvio solo il binario gestito esatto;
- valida lo staging con un percorso stretto, rifiuta link simbolici e apre la sorgente con `O_NOFOLLOW`;
- accetta log solo in `~/Library/Logs/NetMergeStudio`;
- costruisce internamente gli argomenti Net-merge, senza passare una shell arbitraria.

Il build locale è firmato ad hoc. Una distribuzione pubblica deve usare Developer ID, Hardened Runtime e notarizzazione; per un prodotto distribuito su larga scala il passaggio successivo consigliato è registrare lo stesso helper allowlistato come daemon `SMAppService`, mantenendo invariato il protocollo di operazioni.

## Compilazione

Aprire `Package.swift` in Xcode 16 o successivo, oppure:

```bash
swift build --disable-sandbox
swift test --disable-sandbox
Scripts/build-app.sh
```

In ambienti sandboxati può essere necessario spostare le cache dei moduli:

```bash
SWIFTPM_MODULECACHE_OVERRIDE=/tmp/netmergestudio-swiftpm-cache \
CLANG_MODULE_CACHE_PATH=/tmp/netmergestudio-clang-cache \
swift test --disable-sandbox
```

Il bundle risultante è `build/NetMerge Studio.app`. Lo script compila `arm64` e `x86_64`, inserisce l'helper nello stesso bundle e applica una firma ad hoc locale.

## Test e verifiche eseguite

- 9 test XCTest: schema JSON ufficiale, SHA-256, payload GitHub, argomenti privilegiati, monitor hardware, route attive, parser delle sonde e profili.
- Build Debug e Release completate.
- Verifica `lipo`: GUI e helper contengono `x86_64 arm64`.
- Verifica `codesign --verify --deep --strict` e `plutil -lint` completate.
- Integrazione release verificata scaricando l'asset ufficiale macOS, confrontando il digest API e provando `net-merge version`, senza installarlo.
- Controllo UI nativo su Dashboard, Connessioni, Motore e Diagnostica con dati reali del sistema.

I test usano fixture soltanto per verificare parsing e sicurezza. L'app in esecuzione non mostra mai statistiche simulate.

## Log e dati locali

- configurazione GUI: `~/Library/Application Support/NetMergeStudio/configuration.json`;
- profili operativi: `~/Library/Application Support/NetMergeStudio/profiles.json`;
- staging aggiornamenti: `~/Library/Application Support/NetMergeStudio/Staging`;
- log motore: `~/Library/Logs/NetMergeStudio/engine.log`;
- stato runtime upstream: `/var/run/net-merge/status.json`;
- stato persistente upstream: `/Library/Application Support/net-merge`.

## Qualità dei collegamenti e notifiche

`NetworkQualityMonitor` usa `/sbin/ping -b <interfaccia>` verso `1.1.1.1`, quattro pacchetti ogni 15 secondi per ciascun link Internet attivo. Il riepilogo di macOS fornisce perdita pacchetti, media e deviazione standard; quest'ultima viene mostrata come jitter. La sonda non modifica route o DNS e non richiede privilegi amministrativi. I dati di traffico continuano a provenire dai contatori Darwin e non vengono sostituiti dalla sonda.

Le notifiche sono disattivate finché l'utente non le abilita in Diagnostica e concede il permesso di macOS. L'arresto richiesto esplicitamente dall'utente non genera un avviso di errore.

I profili appartengono alla GUI e non alterano il formato di configurazione di Net-merge. Applicare un profilo aggiorna la configurazione locale; se il motore è già attivo, l'interfaccia indica che è necessario riavviarlo affinché selezione e pesi entrino in vigore.

## Decisioni UI

La struttura è volutamente nativa: `NavigationSplitView`, toolbar, form control macOS, `MenuBarExtra` e grafici Swift Charts. La palette usa ciano per il download, corallo per l'upload, verde per gli stati sani e ambra per quelli degradati. I controlli restano convenzionali e accessibili; la personalità visiva è concentrata nella traccia di flusso e nella gerarchia tipografica, non in widget proprietari.

L'icona riprende lo stesso linguaggio: i flussi ciano e corallo convergono in un nodo grafite e proseguono come un'unica connessione. Il master e il prompt di provenienza sono versionati; la build compila l'asset catalog con `actool` e incorpora `Assets.car` e `AppIcon.icns` nel bundle.
