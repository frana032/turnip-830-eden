# Turnip per Eden su Galaxy S25 (Adreno 830)

Driver Vulkan Turnip ottimizzato per l'emulatore Eden su Snapdragon 8 Elite for Galaxy (Adreno 830), da caricare come driver personalizzato in Eden, senza root.

## Da cosa parte

- **Base:** Mesa ufficiale (ramo main del 10 dicembre 2026, versione 27.0.0-devel). Supporta già l'Adreno 830 di serie.
- **T31v2 di MrPurple:** il suo repository contiene solo il README e i file compilati, nessun codice. Non è stato possibile scaricare lo zip, quindi non so con certezza quali modifiche contenga. Le build "Purple" e simili partono quasi sempre dal ramo gen8 di whitebelyash, che ho studiato al suo posto.
- **Lemon-Ade:** ho preso due idee utili e ho scartato il resto.

## Le patch (tutte attive solo su Adreno 8xx, le altre GPU non cambiano)

1. **ID dell'830 revisione 0:** alcuni firmware riportano l'830 con un ID leggermente diverso; ora viene riconosciuto lo stesso.
2. **Compilazione shader più veloce, senza perdere qualità.** Lemon-Ade ferma l'ottimizzazione degli shader dopo un solo giro. L'ho misurato sugli shader veri di Eden: compila il 17% più veloce ma genera il 3,8% di istruzioni in più, e su alcuni shader il 56% in più. Quel codice poi gira a ogni fotogramma, quindi consuma di più. La mia versione si ferma dopo 4 giri: codice identico all'originale su tutti i 50 shader provati, compilazione il 5% più veloce, e un limite per i rari shader che altrimenti girerebbero a lungo.
3. **Allocatori più grandi (da Lemon-Ade):** meno allocazioni di memoria mentre si creano gli shader.
4. **Immagine distorta con alcuni gralloc Samsung/Qualcomm:** il driver ora legge il flag di compressione UBWC anche quando manca il vecchio "marchio" del gralloc. Idea di whitebelyash, con il controllo di sicurezza che nell'originale mancava. Su un driver caricato da Eden il percorso usato è proprio questo, quindi conta.
5. **Patch mia per la batteria:** quando Eden aspetta un risultato dalla GPU (lo fa a ogni fotogramma per le query di occlusione), il driver originale tiene un core della CPU al 100% a girare a vuoto. Ora aspetta 20 microsecondi in modo attivo, poi cede la CPU, poi dorme 50 microsecondi tra un controllo e l'altro. Il ritardo massimo aggiunto è di circa 50 microsecondi.

**Variante gmem (patch 6, zip separato):** solo quando il programma si presenta come Eden ("yuzu Emulator"), il driver preferisce il rendering nella memoria interna della GPU invece che nella RAM. Di solito riduce il traffico verso la RAM e quindi il consumo, ma in qualche gioco può andare un po' più lento. Conviene provare entrambi gli zip sullo stesso gioco.

## Cosa ho tolto o non preso, e perché

- **Il bug "is_a830" del ramo gen8:** il controllo era scritto in modo da risultare sempre vero, quindi disattivava due funzioni su tutte le GPU, non solo sull'830. Nella base ufficiale non c'è.
- **Codice "profilo GPU" generato ma mai usato** (gen8): non fa nulla, non l'ho portato.
- **Forzare Vulkan 1.3 senza multiview** (hack per Minecraft), **binning disattivato a forza**, **memoria condivisa 64K su più GPU**, **flag tolti dalla cache degli shader**: modifiche generiche o rischiose, non specifiche dell'830.
- **Atomici float di Lemon-Ade:** Eden non usa quell'estensione.
- **Correzione della perdita di fence di Lemon-Ade:** già corretta nella Mesa ufficiale.
- **-ffp-contract=fast** di Lemon-Ade: cambia i calcoli che il compilatore degli shader fa sulla CPU e può alterare ciò che si vede nei giochi.
- **NPU:** Turnip non può usarla. La NPU Hexagon si raggiunge solo con librerie firmate Qualcomm e con ritardi di millisecondi, troppo per il lavoro di un driver grafico che si misura in microsecondi.

## Cosa è stato verificato e cosa no

Verificato qui, su un Adreno 830 simulato (Mesa con drm-shim):
- il driver si avvia e si presenta come "Turnip Adreno (TM) 830", Vulkan 1.4;
- tutti i 50 shader di Eden provati compilano senza errori, anche con i controlli di debug attivi;
- la variante gmem si attiva con il nome di Eden e non con altri programmi;
- la versione per Android (KGSL) compila; le patch si applicano senza conflitti alla Mesa indicata.

Non verificato:
- **Gli zip per Android sono compilati su GitHub Actions**, non qui. Il workflow controlla che il driver sia ARM64, che esporti il punto di ingresso usato da Android (HMI), che non richieda librerie extra e che meta.json sia valido.
- **Nessuna prova sul telefono:** prestazioni, consumo e grafica nei giochi vanno provati sull'S25.

## Come ottenere gli zip

Su un PC Linux con Android NDK r27 o più recente:

```
export ANDROID_NDK_HOME=/percorso/android-ndk-r27c
./build-android.sh
```

Escono `turnip-830-eden-AAAAMMGG.zip` e `turnip-830-eden-gmem-AAAAMMGG.zip`.

Senza PC: metti questa cartella in un repository GitHub, copia `github-workflow-build.yml` in `.github/workflows/build.yml` e avvia il workflow dalla scheda Actions. Gli zip compaiono tra gli Artifacts: GitHub li scarica dentro un unico file `turnip-830-eden.zip`, che va estratto. In Eden si installa uno dei due zip che contiene, non il file esterno.

In Eden: Impostazioni, gestione driver GPU, installa lo zip e selezionalo.

## Consigli in Eden per la batteria

- Disattiva l'opzione che forza la frequenza massima della GPU (Eden la applica anche con Turnip). È la voce che pesa di più sul consumo.
- Se un gioco va bene, prova la variante gmem e confronta temperatura e durata.
- Ogni patch è un file a sé nella cartella `patches`: se una dà problemi, basta togliere quel file e ricompilare.
