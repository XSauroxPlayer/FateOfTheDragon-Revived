# Fate of the Dragon Revived (I Tre Regni)

*[Read in English](README.md)*

[![Support me on Ko-fi](https://ko-fi.com/img/githubbutton_sm.svg)](https://ko-fi.com/xsauroxplayer)

![La prima missione](docs/screenshot.png)

**I Tre Regni** (*Fate of the Dragon*; Object Software, pubblicato da Eidos nel 2001), strategico in tempo reale
ambientato nella Cina dei Tre Regni, funzionante su Windows 10 e 11 in italiano o in inglese. Sul Windows di oggi il
gioco si ferma ai controlli di DirectX e del CD. Le sue schermate DirectDraw a 16 bit, da 640x480 a 1024x768, non
sono più disponibili e i filmati Indeo 5 non hanno più il codec. In più corre a migliaia di fotogrammi al secondo,
così il menu passa ai riconoscimenti dopo un attimo. Questo progetto gli dà un `ddraw.dll` suo, che risolve tutto
senza installare niente.

I file del gioco restano quelli originali. La correzione è una DLL accanto a loro, un piccolo launcher e un file di
impostazioni.

## Giocare

1. Scarica `FateOfTheDragon-Revived.zip` dalla pagina [Releases](../../releases) ed estrailo.
2. Avvia `I Tre Regni\TreRegni.exe` e scegli **Italiano** o **English**.

Non serve installare niente, montare immagini o avere il CD. Testi, voci, filmato iniziale e manuale seguono la
lingua scelta. Spunta "Non chiedere più" per saltare la scelta; `TreRegni.exe --ask` la fa tornare.

Il gioco va in una finestra senza bordi a schermo intero. La sua immagine (800x600 nei menu e 1024x768 in battaglia,
la più grande che il gioco abbia) viene ingrandita alla misura del monitor, con le proporzioni 4:3 originali e i
pixel netti. Alt+Invio passa a una finestra e viceversa. Tieni la cartella in un posto dove si può scrivere (non in
Programmi): impostazioni, progressi della campagna (`Default.sty`) e quello che il gioco teneva nel registro restano
nella cartella.

## Cosa sistema

- **Lo schermo.** Il nuovo `ddraw.dll` realizza via software il DirectDraw usato dal gioco (IDirectDraw 1, 2 e 4,
  superfici a 16 bit). Disegna l'immagine con Direct3D 11 (GDI come riserva), la ingrandisce con un filtro bilineare
  nitido e riporta il mouse alle coordinate del gioco.
- **La velocità.** Il gioco disegna più veloce che può e i suoi menu contano i fotogrammi: il menu principale
  passava alla dimostrazione e ai riconoscimenti dopo circa un secondo. Ora i fotogrammi sono al massimo 60 al
  secondo (`fps` nelle impostazioni).
- **Controlli di DirectX e del CD.** La verifica di DirectX falliva sul Windows di oggi e il controllo del CD
  cercava il disco in ogni unità. Entrambi vengono saltati in memoria, solo per la versione nota di `sanguo.exe` e
  dopo aver verificato i byte originali.
- **I filmati.** Sono AVI Indeo 5, che il gioco riproduceva con DirectShow dentro il suo schermo DirectDraw. Oggi
  nessuna delle due cose funziona. La DLL li riproduce da sé (Video for Windows con il codec Indeo 5 `Ir50_32.dll`,
  registrato solo per il gioco), con l'audio, e Esc li salta come prima.
- **Passare ad altre finestre.** Quando perdeva il focus il gioco rilasciava lo schermo DirectDraw e si riduceva a
  icona, e se succedeva durante un filmato andava in crash. Lo schermo emulato non ne ha bisogno: il gioco non viene
  più avvisato e continua dietro le altre finestre (Spazio mette in pausa una battaglia).
- **Una finestra nera all'avvio.** Il gioco andava avanti solo mentre la sua finestra era quella attiva: avviato
  dietro un'altra finestra (un clic altrove mentre carica), aspettava per sempre. Ora gira sempre.
- **Sottotitoli italiani.** I sottotitoli italiani dei filmati hanno i codici di tempo come quelli inglesi
  (`015004In quel periodo...`), ma il gioco li legge solo in inglese e in cinese, così l'edizione italiana li
  mostrava sullo schermo. Ora il testo italiano passa per gli stessi sottotitoli a tempo.
- **Menu muti.** La libreria audio del gioco regola il volume del CD audio con il vecchio mixer di Windows e lo
  azzera nel menu principale e all'inizio di una missione. Su Windows 98 era solo la linea del CD; su Windows
  10/11 è il volume dell'intero gioco nel mixer, così il menu restava senza musica e senza suoni. Ora quei comandi
  del mixer vengono ignorati. Inoltre l'opzione della musica arrivava installata a 15 su 20, 15 dB sotto le voci:
  la cartella parte da 18 su 20 (il cursore della musica in Opzioni la regola come prima).
- **Registro.** Il gioco leggeva da `HKLM` percorso e lingua e vi teneva delle impostazioni. Ora quelle letture le
  risolve la DLL, e quello che il gioco scrive va in `[registry]` di `TreRegni.ini`. Nel registro di Windows non
  viene scritto niente.
- **Lingue.** Le edizioni italiana e inglese differiscono solo per le tabelle dei testi, le voci, il filmato
  iniziale e il manuale. Questi stanno in `lang\it\` e `lang\en\`, e la DLL apre i file della lingua scelta.

## Impostazioni

`TreRegni.ini`, accanto al gioco:

| Sezione | Chiave | Valori (predefinito per primo) | Effetto |
| --- | --- | --- | --- |
| `[game]` | `language` | `it`, `en` | la lingua (la scrive il launcher) |
| `[launcher]` | `ask` | `1`, `0` | il launcher chiede la lingua a ogni avvio |
| `[display]` | `mode` | `fullscreen`, `window` | fullscreen è una finestra senza bordi che copre il monitor |
| `[display]` | `filter` | `sharp`, `smooth`, `nearest` | ingrandimento: pixel netti e uniformi, bilineare, o semplice ripetizione dei pixel |
| `[display]` | `integer_scale` | `0`, `1` | ingrandisce solo per numeri interi (bordi neri) |
| `[display]` | `renderer` | `gpu`, `gdi` | Direct3D 11, o GDI se la scheda video dà problemi |
| `[display]` | `fps` | `60`, un numero, `0` | fotogrammi al secondo al massimo (0: nessun limite, ma i menu saltano ai riconoscimenti) |
| `[mouse]` | `capture` | `1`, `0` | a schermo intero tiene il cursore dentro l'immagine quando il gioco è in primo piano |
| `[debug]` | `log` | `1`, `0`, `2`, `3` | `ddraw_log.txt`: 0 niente, 1 avvio e problemi, 2 tutto, 3 anche i file aperti |

## Compilare

Servono Python 3, 7-Zip e Visual Studio 2022 con C++. Il gioco non è in questo repository:

- `I Tre Regni\`: il gioco italiano installato (`sanguo.exe`, `Mfx.dll`, `DATA`, `RES`, `LEVS`, `SCNS`, `Dialog`,
  `Help`), con dentro anche `FOR U 1.rar` (il gioco inglese installato) e `File for U 2.zip` (il setup Eidos in
  cinque lingue, per il filmato iniziale inglese). I file esatti sono in `NOTES.md`.
- `deps\Ir50_32.dll`: il codec video Indeo 5.04, che molti giochi dell'epoca avevano sul disco. Lo zip della
  release lo contiene, così il gioco funziona senza installare altro; senza questo file la compilazione si ferma.

```
powershell -ExecutionPolicy Bypass -File tools/make_dist.ps1
```

Lo script esegue `build.bat` (la DLL e il launcher), poi `tools\build.py` (la cartella del gioco: i file comuni più
`lang\it` e `lang\en`; gli archivi vengono estratti con 7-Zip in `extracted\`). Infine scrive `dist\I Tre Regni\` e
`dist\FateOfTheDragon-Revived.zip`. `python tools/build.py` da solo prepara la cartella di prova `game\`; le
impostazioni, i progressi e i log già presenti vengono mantenuti.

| Percorso | Contenuto |
| --- | --- |
| `wrapper\src\` | i sorgenti di `ddraw.dll` (C): `ddraw.c` DirectDraw; `surface.c` superfici e ritmo dei fotogrammi; `present.c` la finestra, la presentazione Direct3D 11 / GDI, il mouse; `game.c` patch, registro, lingue, Indeo 5; `video.c` il lettore dei filmati |
| `launcher\` | `TreRegni.exe`, la scelta della lingua |
| `wrapper\TreRegni.ini` | le impostazioni predefinite |
| `tools\` | `build.py`, `make_dist.ps1`, `run_test.ps1` (prove automatiche), `audio_meter.ps1` (quanto suona forte il gioco), `fn.py`, `flow.py`, `calls.py`, `disasm.py`, `xref.py` (lettura del codice decompilato), `ghidra\` script di esportazione |
| `NOTES.md` | come funzionano il gioco e il port, e le scoperte dietro ogni correzione |

## Prove

`tools\run_test.ps1` avvia il gioco in una finestra e preme tasti e clic ai secondi indicati (i clic nelle coordinate
del gioco; `-Mode` dà la misura del suo schermo). Salva delle schermate, lo chiude, controlla che non sia stato
scritto niente nel registro o fuori dalla cartella e stampa il log:

```
pwsh -File tools/run_test.ps1 -Seconds 60 -Shots 5 -Language en -Events "1.5:Escape;3:Escape;4.5:Escape;8:click 397,360"
```

Non parte se `sanguo.exe` è già in esecuzione. I clic inviati muovono il cursore e i pulsanti del gioco
(`TRG_TEST_INPUT=1`), quindi mouse e tastiera veri non vengono mai toccati, e la finestra di prova non prende mai
il fuoco. Le variabili d'ambiente lette da
`ddraw.dll` sono nella tabella "Testing" del [README inglese](README.md#testing).

## Licenza

Il codice di questo repository è sotto [licenza MIT](LICENSE). I Tre Regni e i suoi dati appartengono ai rispettivi
titolari dei diritti.

## Supporto

Questo progetto è gratuito. Se ti è utile, puoi [offrirmi un caffè su Ko-fi](https://ko-fi.com/xsauroxplayer).
