# D. Clip maker Lab

Editor video open source (un'app Dom Studio, prima si chiamava ClipForge) per Android e iOS, in stile CapCut. È scritto in
Flutter e usa FFmpeg per l'esportazione.

## Cosa fa (v0.2)

- **Timeline in stile CapCut**: la testina resta fissa al centro e la timeline scorre sotto. Le clip mostrano le miniature dei fotogrammi. Con due dita fai lo zoom, tenendo premuto trascini una clip per spostarla, con le maniglie bianche tagli inizio e fine.
- **Montaggio**: dividi alla testina, duplica, elimina, cambia la velocità da 0,5× a 2×, regola il volume. Annulla e ripeti sono illimitati e il salvataggio è automatico.
- **Transizioni** (12 tipi): dissolvenza, nero, bianco, scorrimento, tendina, cerchio, zoom, pixel, sfocatura, schiaccia. Le tocchi dal quadratino tra due clip e puoi applicarle a tutte le clip in una volta.
- **Effetti** (10): zoom lento avanti e indietro, tremolio, glitch, VHS, vignetta, specchio, sfocato, flash.
- **Filtri** (9): B/N, seppia, vivace, contrasto, freddo, caldo, sbiadito, noir.
- **Testi**: stili rapidi, colori, sfondo e contorno, animazioni di entrata e uscita. Li sposti, ingrandisci e ruoti col dito direttamente sull'anteprima.
- **Sticker**: 64 emoji animate.
- **Sottotitoli automatici**: Whisper gira sul telefono, offline, in 6 lingue. I sottotitoli si correggono come testi e puoi applicare lo stesso stile a tutti.
- **Musica**: volume, ripetizione automatica se il brano è corto, dissolvenza finale.
- **Formati**: 9:16, 1:1, 16:9 e 4:5, con sfondo sfocato, nero o bianco ai lati.
- **Export**: MP4 1080p a 30 fps, salvato in galleria nell'album "ClipForge". Testi e sticker escono identici all'anteprima.

### Novità v0.3

- **Foto** come clip, con durata regolabile e zoom lento automatico.
- **Sovrapposizioni** (picture-in-picture) di video e foto: le trascini, le ridimensioni con due dita, cambi l'opacità.
- **Green screen** (chroma key) su verde, blu, nero e bianco.
- **Maschere**: cerchio, arrotondata, cuore, stella, rombo.
- **Keyframe di movimento** per testi, sticker e sovrapposizioni.
- **Voce fuori campo** registrata mentre il video scorre, ed **effetti sonori** da file.
- **Effetti voce**: scoiattolo, voce profonda, eco, radio, megafono, sala. C'è anche la **riduzione del rumore**.
- **Al contrario**, **ruota** di 90°, 180° o 270°.
- **7 modelli pronti**: Vlog, Sport, Cinematico, Ricordi, Retrò VHS, Social/Reel, Bianco e nero.
- Gli aggiornamenti si installano sopra la versione precedente, grazie alla chiave di firma fissa.

### Novità v0.4

- **Rimozione dello sfondo con l'IA**: ML Kit trova le persone fotogramma per fotogramma, direttamente sul telefono. Funziona sulle clip e sulle sovrapposizioni.
- **Tracciamento del movimento**: testi, sticker e sovrapposizioni seguono un oggetto nel video.
- **Curve di velocità**: Montaggio, Eroe, Proiettile, Salto, Lampo, Accelera, Rallenta. L'audio segue la curva.
- **Keyframe di zoom e rotazione**, oltre alla posizione: con due dita sull'anteprima.
- **Regola**: luminosità, contrasto, saturazione, temperatura e nitidezza, da applicare anche a tutte le clip.
- **Ritaglia** (ingrandimento e inquadratura), **Stabilizza**, **Fermo immagine**.
- **Estrai audio** dalla clip e **dissolvenze audio** in entrata e in uscita.
- **Esportazione** a 720p, 1080p, 2K o 4K, con 24, 25, 30 o 60 fps.

### Novità v0.5

- **Meme video**: scegli "Crea meme" nella schermata iniziale, oppure "Meme" nell'editor. Il video si restringe al centro, e sopra e sotto compaiono due fasce nere o bianche con il testo. Il testo si adatta da solo alla fascia, e puoi regolare l'altezza delle fasce e il formato.

### Novità v0.6

- **Spot prodotto** (stile pubblicità), pensato per gli orologi ma valido per ogni oggetto. Carichi le foto e l'app trova l'oggetto e i suoi dettagli più ricchi (quadrante, lancette, logo, corona). Poi monta da sola un video con zoom macro, carrellate, leggere rotazioni, riflessi di luce che scorrono, colori da pubblicità, transizioni e testi di apertura e chiusura. Ci sono 3 stili (Lusso scuro, Sportivo, Minimal), 3 durate (15, 20 o 30 s) e i formati 9:16, 4:5 e 1:1. Il risultato si modifica come qualsiasi altro progetto.

### Novità v0.7

- **Spot IA con Higgsfield**: le riprese vengono generate dall'IA a partire dalle tue foto, con il modello Kling 3.0 image-to-video tramite l'API di Higgsfield. Per ogni foto indichi cosa mostra (intero, quadrante, logo, corona, fondello, cinturino, scatola). L'app scrive i prompt in stile pubblicità di lusso, genera una ripresa per foto, e con una foto sola fa un'unica richiesta a più inquadrature. Poi monta tutto con tagli secchi e il marchio in chiusura. Serve una chiave API di Higgsfield (cloud.higgsfield.ai, pagamento a consumo), da salvare con l'icona a forma di chiave.

### Novità v0.8

- **Spot prodotto gratuito, rifatto in stile pubblicità di lusso**: funziona sul telefono, senza internet e senza costi. Le macro sono in low-key (lo sfondo va al nero e brillano metallo e oro). L'orologio intero viene ritagliato su nero con ML Kit Subject Segmentation (solo Android; il modello si scarica una volta). La camera si muove lenta e a velocità costante, i tagli sono secchi, i riflessi scorrono solo sul metallo e l'orologio emerge dal buio. In chiusura c'è il marchio, e la colonna sonora è generata sui tagli (ticchettio, salita, colpi bassi).

### Novità v0.11

- **Macro vere nello stile Vintage caldo**: l'app cerca l'orologio in ogni foto e clip (la zona più nitida e ricca di dettagli, cioè la cassa) e la corona (il punto più a destra della cassa, all'altezza del centro), poi ingrandisce sul dettaglio: corona, quadrante, logo, cinturino. Nella seconda metà dello spot i tagli veloci sono tutti in macro, anche se hai girato solo riprese intere. Lo zoom sulle clip riempie il quadro e si ferma dove si perderebbe nitidezza (1,6× per i video 1080p, fino a 3× per i 4K); le foto si leggono a risoluzione più alta.

Limiti: il rilevamento si basa sulla nitidezza. Se il bracciale è più dettagliato del quadrante, o lo sfondo è a fuoco, la macro può cadere nel punto sbagliato. La corona è cercata a destra della cassa (orologio dritto).

### Novità v0.10

- **Spot prodotto, nuovo stile "Vintage caldo"** (ora predefinito), ispirato ai reel dei commercianti di orologi d'epoca: luce dorata e vignettatura invece del fondo nero, tagli secchi a tempo di musica (4 battute, poi 2 nella seconda metà), racconto dalla presentazione in mano ai dettagli fino al polso, una riga di testo in alto con marchio, modello e anno in un carattere con le grazie (Cormorant Garamond), colonna sonora calda con piano elettrico, spazzole e fruscio di vinile. Lo stile "Lusso nero" resta disponibile.
- **Ruoli anche per le clip video**: in mano, quadrante, fondello, corona, cinturino, intero, al polso. Per le foto si aggiungono "In mano" e "Al polso".

### Novità v0.9

- **Nuovo nome: D. Clip maker Lab**, con l'icona della famiglia D. di Dom Studio. Il pacchetto interno non cambia, quindi l'aggiornamento si installa sopra la versione precedente.
- **Spot prodotto con clip video**: oltre alle foto puoi scegliere fino a 6 clip girate col telefono (polso che ruota, lancetta dei secondi, corona che si carica). Di ogni clip l'app usa il tratto centrale, evitando inizio e fine dove di solito la mano entra o trema, lo rallenta a 0,7×, toglie l'audio e applica lo stesso colore da pubblicità delle foto. Le clip si alternano alle macro, a tempo con la colonna sonora. Funziona anche con le sole clip, senza foto: la più lunga diventa la rivelazione finale.
- **Scheda del pezzo**: oltre al marchio puoi inserire modello, anno e calibro, che compaiono in sovrimpressione quando appare l'orologio intero.

Limiti: il "tratto migliore" di una clip è scelto per posizione (la parte centrale), non analizzando cosa succede nel video.

## Avvio rapido

Ti servono Flutter 3.27 o più recente, Android Studio e/o Xcode (per iOS
serve un Mac).

```bash
cd clipforge
./tool/setup_platforms.sh   # genera android/ e ios/, minSdk 24, iOS 14, permessi
flutter run                 # su un telefono collegato o un emulatore
flutter test                # test del generatore di comandi FFmpeg
```

Se `flutter pub get` segnala versioni incompatibili, prova
`flutter pub upgrade --major-versions`.

## Struttura

```
lib/
  main.dart                    tema e avvio
  models/project.dart          clip, testi, musica, filtri, formati
  services/export_command.dart costruisce il grafo FFmpeg (Dart puro, testato)
  services/ffmpeg_service.dart ffprobe, export con avanzamento, annulla
  screens/home_screen.dart     scelta del formato
  screens/editor_screen.dart   anteprima, riproduzione multi-clip, strumenti
  widgets/timeline.dart        tracce video / testi / musica e testina
  widgets/edit_sheets.dart     pannelli taglio, velocità, filtro, volume, testo
```

### Come funziona l'export

Per ogni clip la pipeline fa: `trim`, poi `setpts` per la velocità, poi
`scale`+`pad` per adattarla al formato, poi il filtro colore. L'audio fa
`atrim`, poi `atempo`, poi `volume`. Le clip senza audio ricevono un silenzio
generato con `anullsrc`, così `concat` funziona sempre. Dopo la
concatenazione si aggiungono `drawtext` per ogni testo (con `textfile`, che
evita i problemi di escape) e `amix` con la musica.

## Limiti noti e prossimi passi

- Nell'anteprima le transizioni sono un taglio netto e alcuni effetti (glitch, VHS) sono approssimati. Nel video esportato escono completi.
- La prima volta i sottotitoli devono scaricare il modello: circa 100–160 MB.
- Nell'anteprima il chroma key e gli effetti voce non si vedono e non si sentono: sono applicati al video esportato.
- La rimozione dello sfondo riconosce le persone, non gli oggetti, e si vede solo nel video esportato. Vale lo stesso per la stabilizzazione.
- Il tracciamento segue bene oggetti con contrasto e movimento regolare. Con movimenti molto veloci o oggetti che spariscono può perdersi.
- Lo spot prodotto usa solo i pixel delle tue foto: gli zoom macro sono nitidi quanto lo sono le foto.
- Mancano ancora rispetto a CapCut: sincronizzazione automatica col ritmo della musica, sintesi vocale (testo in voce), effetti IA di stile e la libreria online di modelli, musica ed effetti.

## Licenza

GPL-3.0-or-later. Serve per forza questa licenza: `ffmpeg_kit_flutter_new`
include componenti GPL (x264, x265), quindi l'app va distribuita sotto GPL 3.0.
Se vuoi una licenza più permissiva, passa a una variante LGPL del pacchetto e
cambia codec. Il font Poppins è distribuito con la SIL OFL 1.1 (vedi
`assets/fonts/`).
