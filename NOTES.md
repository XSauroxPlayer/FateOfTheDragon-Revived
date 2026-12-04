# I Tre Regni / Fate of the Dragon (Object Software, Eidos, 2001) on Windows 11: notes

Goal: the original game runs on Windows 10/11 from a folder, no installer, no CD, never writes to Windows
(registry, VirtualStore), Italian or English at the player's choice. Route: our own `ddraw.dll` next to the
game exe (same family as `../gatto topo port`).

Not to be confused with *Dragon Throne: Battle of Red Cliffs* (2002, Strategy First), the sequel on the same engine
(`AdSanguo.exe`): a different game, kept in `../dragon throne port`.

## Material

| Path | Contents |
| --- | --- |
| `I Tre Regni/` | the Italian game, already installed (2001). Italian text and **Italian dub** (`Dialog\*.mp3`). Its `sanguo.exe` is a no-CD crack: identical to the one in `I Tre Regni/sanguo.rar`. |
| `I Tre Regni/FOR U 1.rar` → `extracted/en/` | English game installed, MYTH release (2004 dates): same build of `sanguo.exe`, cracked differently; `SetupReg.exe` (writes the registry), empty `*.AFP` CD-check files. **Missing**: the movies (`fod.avi`, `gpm1..3.avi`, `GPMEIDOS.AVI`, `GPMOM.AVI`) and `RES\NAN.LIB`. |
| `I Tre Regni/File for U 2.zip` → `extracted/nsis/` | `FateoftheDragonSetup_2.exe`, NSIS 2.25 (2005): the 5-language Eidos digital release (EN root + `Local\FRENCH|GERMAN|ITALIAN|SPANISH\`: data text, `fod.avi`, Dialog dub, manual, readme). Its `sanguo.exe` is a later build (PE time stamp 0x3abff3bf, 2001-03-27) wrapped by Trymedia ActiveMARK (`aminstall.dll`, packed sections): not usable. Its `LEVS`, `SCNS`, `RES\*.lib` differ from the 2001-02 build's. Its `Local\ITALIAN` files are byte-identical to `I Tre Regni/`; its root English text and Dialog are identical to the MYTH ones. |
| `decomp/` | `sanguo.exe` (= the Italian one), `sanguo_en_myth.exe`, `Mfx.dll`; `decomp/sanguo/` = Ghidra export |
| `ghidra_project/` | Ghidra project `TreRegni` (JAVA_HOME = a JDK) |

Ghidra: `"<ghidra>\support\analyzeHeadless.bat" <project dir> TreRegni -import decomp\sanguo.exe
-scriptPath tools\ghidra -postScript ExportDecomp.java decomp\sanguo`.

## The exe

- `sanguo.exe`: 2400256 bytes, PE time stamp 0x3a8d5aab (2001-02-16), MFC (static), image base 0x400000.
  No original (uncracked) copy is available. The Italian (`I Tre Regni`) and English (MYTH) copies differ in 102 bytes,
  all in the CD check (0x487ae1..0x4886f3, 0x569076, 0x5d0eb5..0x5d0ef5) and in the strings `d:\YAMF.AFP`,
  `d:\CMAL.AFP`, `d:\WLMM.AFP`, `d:\AMAK.AFP`, `a:\` (0x646040..0x6460f0). The language comes from the registry,
  not from the exe, so one exe serves every language. MD5 IT d21e461394467142d3452cc5fb9489af,
  EN 181bf4cedd897380ad02a3072f5315a3.
- Imports: DDRAW (`DirectDrawCreate`; also loads `DDRAW.DLL`/`DirectDrawCreateEx` and `DINPUT.DLL` by name),
  WINMM (timers), IMM32, ADVAPI32 (registry), `Mfx.dll` (sound/music/video library of the developer).
- Registry, HKLM `SOFTWARE\Object Software (Beijng) Co., Ltd.\Fate of the Dragon\1.00.000`: `Language`
  (`ENGLISH`, `ITALIAN`, ... → `DATA\<language>.TIB/.TXD/.TXS`), `InstallType` (`Maximum`), `Path`, `Exec`
  (from `SetupReg.exe`); the parent key holds `DA565555`-style values (`ObjectKey`, `BtnNum` in `AUTORUN.INF`).
- Error texts: "To run this game, you need to have DirectX 7.0 or later and your video card must support 16 bits
  color mode!", "Set display mode error.", "Sorry, this version of Fate of the Dragon can not run in Traditional
  Chinese Windows!".
- Folders used: `data\`, `Res\`, `scns\`, `levs\`, `multi\`, `Dialog\`, `save\`/`Save\`; log `SanCon.log`.

## Mfx.dll

163840 bytes, PE time stamp 0x3a905faa (IT) / 0x3a894bab (EN): the two differ only in the time stamps. Exports
`Mfx_*` (WAV, MP3 through MCI, AVI/video through DirectShow `QUARTZ`, CD audio, volumes). Imports DSOUND, WINMM
(mixer, `mciSendStringA`), ole32.

## Languages

Per-language files: `DATA\<LANG>.TIB/.TXD/.TXS`, `DATA\fod.avi` (intro movie), `Dialog\*.mp3` (151 voices),
`Help\MANUAL.HTML`, `readme.txt`. Everything else is shared (`RES\res00..02.dll`, `*.lib`, `LEVS`, `SCNS`, fonts,
`snd.lib`, the other movies) and identical between IT and EN.
- Italian: `I Tre Regni/`.
- English: text and Dialog from the MYTH copy (= NSIS root), `fod.avi` from the NSIS root.
- French, German, Spanish exist in the NSIS release (`Local\<LANG>\`), not used for now.

## What the port does (wrapper/src)

Patches (`game.c`, only for time stamp 0x3a8d5aab at image base 0x400000, original bytes checked first):

| Address | Original → new | Why |
| --- | --- | --- |
| 0x4699b1 | `e8 8afbffff` → nops | FUN_004699a0 probes DirectDraw/DirectInput/DirectMusic by hand (FUN_00469540) and fails on today's Windows: no probing |
| 0x469a0b | `75 10` → nops | then always "DirectX 7 present" |
| 0x488340 | `sub esp,0x214` → `mov eax,1; ret` | FUN_00488340 is the CD locator (every drive: `\readme.txt`, `\autorun.inf` ObjectKey, `BtnNum=11`): "disc found" |
| 0x4fd3c8 | `cmp edx,0x17` → `cmp edx,0x11` | movie subtitles (FUN_004fd2c0): the lines are `SSSDDDtext` (start, duration in s); the timed reader FUN_004fc8e0 drops the code but is used only for languages 1, 4, 5, 0x17 (ENGLISH, CHINESEPRC, CHINESETAIWAN, ENGLISHUK); others get FUN_004fcf10, which shows the raw line. The Italian text has the codes too, so the original Italian game showed "015004In quel periodo...": ENGLISHUK (unused) becomes ITALIAN |
| 0x569076 | `75` → `74` | the title screen: the Italian crack inverted this jump to make up for its failed CD check; with the check passing it must be the original `je`, or it goes to the credits |
| 0x487a15 | `je` → nops | the main loop (0x4879e0) runs the game (FUN_00488d30) only while 0x6ec154 is set, by WM_ACTIVATE/WM_ACTIVATEAPP (FUN_004c8a00); otherwise `WaitMessage`. A window not activated at start stayed black for ever (CPU 0.2 s, log stopped after the registry reads): reproduced with the test window never activated, fixed by this patch. Found first in the Dragon Throne port |

Frame pacing: the game Blts each whole frame to the primary surface with no wait (~13000 frames/s). The main menu
counts idle frames (+0xf95 > 3000) before the attract mode (FUN_004e0c20(2): `fod.avi`, then the credits, screen
0xb): it left the menu within a second. `surface.c` `pace_frames()` waits after each full-screen Blt/Flip to the
primary: `[display] fps`, 60 by default.

Movies: the game calls `Mfx_VIDEO_Play(hwnd, path, IDirectDraw*, primary*, RECT)` (FUN_004e0c20), then polls
`Mfx_VIDEO_IsPlaying` (FUN_00489440 stops a movie with `Mfx_VIDEO_Stop`; Esc too). Mfx builds a DirectShow graph
rendering into the primary surface: it needs the system DirectDraw (qdvd.dll called ours, `DirectDrawCreateEx` was
forwarded) and an Indeo 5 decoder; it returned at once (and once crashed in the NVIDIA driver on a DirectShow thread).
`video.c` replaces the game's imports of `Mfx_VIDEO_*`: Video for Windows (`AVIStreamGetFrame`, Indeo 5 through
`Ir50_32.dll`, ICInstall'ed by `game.c` for the process only), frames converted to RGB565 into the primary surface
at the rect the game gave and presented, PCM sound through waveOut (its position is the clock). The game fills the
rect with a colour key once (FUN_004c9930); `GetColorKey` returns 0. Movies: `GPMEIDOS.avi` 640x480 15 fps,
`GPMOM.avi` 640x360 29.97 fps, `fod.avi` 640x360 15 fps (per language), all IV50 + PCM.

Languages: `[game] language` (or `TRG_LANGUAGE`) → the virtual registry answers `Language` = `ITALIAN`/`ENGLISH`;
the `CreateFileA` hook (read-only opens) and the `Mfx_MP3_Play` / video paths take `lang\<code>\<relative path>`
when it exists. Language table at 0x6468a4 (0 MULTILANGUAGE, 1 ENGLISH, 2 FRENCH, 3 GERMAN, ..., 10 SPANISH,
17 ITALIAN), current index at 0x888ebc.

Focus: on WM_ACTIVATE/WM_ACTIVATEAPP inactive the game (FUN_004c8a00) stops movie and music, switches to "mode 3"
(FUN_00489440(3): releases DirectDraw, FUN_005d1200 clears the primary `DAT_008853dc`, minimizes) and restores the
mode when active again. During a movie the intro loop then drew through FUN_004c9930 → FUN_005d2320 on the null
primary: crash at 0x5d237b. `present.c` no longer passes the inactive notifications to the game (our screen
survives a focus change); it keeps running in the background.

Music: `Dialog\MainMenu.mp3`, `Dialog\BKG.MP3` (missions) and the voices all go through `Mfx_MP3_Play` (DirectShow,
one at a time; a voice stops the music, and in a mission the game plays `BKG.MP3` again some seconds after it). The
files are identical in the Italian, MYTH and Eidos 2005 releases. Mfx.dll's volume: Play sets
`(2*(max-vol)+1)*param*15` hundredths of dB with param -10: music at the option's 15 of 20 (the installed
`SysInfo.cfg`, offset 0x14, 0..20) is -16.5 dB, voices (sound option, 10 of 10) -1.5 dB, so the menu music was
barely heard (measured with `tools/audio_meter.ps1`: peaks ~0.1 against ~0.8 for voices). `tools/build.py` ships
18 of 20 (-7.5 dB) when it writes `SysInfo.cfg`; the in-game option still changes it.
The real silence: Mfx.dll also sets the CD-audio volume with `mixerSetControlDetails` (speakers destination, source
line named "CD", FUN_10003850/FUN_10003720), value 100 of 65535 in the main menu and at a mission start, 58968
elsewhere. On Windows 10/11 the mixer API is the program's session volume: the meter showed the session at 0.00 in
the main menu (music playing underneath) and 0.90 elsewhere, and Windows keeps that per-app volume. `game.c` makes
Mfx.dll's `mixerSetControlDetails` a no-op.

Game state written by the game, all in its folder: `Default.sty` (player profile, campaign progress),
`SysInfo.cfg`; registry writes go to `[registry]` of `TreRegni.ini`.

## Resolution

FUN_00489440(index): 0/5 640x480, 1/6 800x600, 2/7 1024x768 (8/16 bit), 4 320x240x16, 3 windowed. Menus use 6,
battles 7. The back buffer size comes from `GetSystemMetrics` (answered with the virtual size). The interface is
laid out by hand for 800 and 1024 only: about 15 places compare the screen width (`DAT_008579a5`, the width field
of the screen's bitmap header) with 800 and 1024 (FUN_00566xxx, FUN_0056a5xx, FUN_0057acb0, FUN_0057ddf0, ...) and
skip the layout otherwise; FUN_00488d30 also checks for 1024x768 exactly. A larger internal resolution would mean
new layouts for every panel: not done. The picture is scaled to the monitor instead.

## Testing

`tools/run_test.ps1` with `TRG_TEST_INPUT=1`: the game reads the mouse with `GetCursorPos`/`GetAsyncKeyState`, so
posted clicks alone did nothing; in test mode both follow the posted mouse messages. Menu path to the first
mission (800x600 coordinates): Esc ×3 (movies), `click 397,360` (Giocatore singolo), `click 397,360` (Nuova
campagna), `click 397,360` (Facile), `click 740,576` (Inizia, Liu Bei), `click 730,574` (Inizia, briefing) → the
training mission at 1024x768 with the voice `xunlianguan01.mp3`.
