# Fate of the Dragon Revived (I Tre Regni)

*[Leggi in italiano](README.it.md)*

[![Support me on Ko-fi](https://ko-fi.com/img/githubbutton_sm.svg)](https://ko-fi.com/xsauroxplayer)

![The first mission](docs/screenshot.png)

**Fate of the Dragon** (*I Tre Regni* in Italy; Object Software, published by Eidos in 2001), a real-time strategy
game set in China's Three Kingdoms, running on Windows 10 and 11 in Italian or English. On today's Windows the game
stops at its DirectX and CD checks, its DirectDraw 640x480 to 1024x768 16-bit screens are no longer offered, its
Indeo 5 movies have no codec, and it races at thousands of frames a second, so the menu drops into the credits
after a moment. This project gives it its own `ddraw.dll`, which fixes all of this without installing anything.

The game's files are unchanged. The fix is a DLL next to them, a small launcher and a settings file.

## Play

1. Download `FateOfTheDragon-Revived.zip` from the [Releases](../../releases) page and unzip it.
2. Run `I Tre Regni\TreRegni.exe` and choose **Italiano** or **English**.

You don't need to install anything, mount an image or have the CD. Text, voices, intro movie and manual follow the
language you choose. Tick "Don't ask again" to skip the choice; `TreRegni.exe --ask` brings it back.

The game runs in a borderless full-screen window. Its picture (800x600 in the menus, 1024x768 in battle, the
largest the game has) is scaled to your monitor with the original 4:3 shape and sharp pixels. Alt+Enter switches
to a window and back. Keep the folder somewhere you can write to (not Program Files): settings, campaign progress
(`Default.sty`) and what the game kept in the registry stay in the folder.

## What it fixes

- **The screen.** The new `ddraw.dll` implements the DirectDraw the game uses (IDirectDraw 1, 2 and 4, 16-bit
  surfaces) in software. It draws the picture with Direct3D 11 (GDI as a fallback), scaled with a sharp-bilinear
  filter, and maps the mouse back to the game's screen.
- **Speed.** The game draws as fast as it can, and its menus count frames: the main menu went to the attract mode
  and the credits after about a second. Frames are now limited to 60 a second (`fps` in the settings).
- **DirectX and CD checks.** The DirectX probing failed on today's Windows and the CD check looked for the disc in
  every drive. Both are skipped in memory, for the known build of `sanguo.exe` only, after checking the original
  bytes.
- **The movies.** They are Indeo 5 AVIs, played by the game through DirectShow into its DirectDraw screen. Neither
  works today. The DLL plays them itself (Video for Windows with the Indeo 5 codec `Ir50_32.dll`, registered for the
  game alone), with sound, and Esc skips them as before.
- **Switching to other windows.** On losing the focus the game released its DirectDraw screen and minimized
  itself, and doing so during a movie crashed it. The emulated screen needs none of that: the game is no longer
  told and keeps running behind the other windows (Space pauses a battle).
- **A black window at start.** The game only ran while its window was the active one: started behind another
  window (a click elsewhere while it loads), it waited for ever. It now always runs.
- **Italian subtitles.** The Italian movie subtitles carry their timing codes like the English ones
  (`015004In quel periodo...`), but the game only reads those codes in English and Chinese, so the Italian
  release showed them on screen. The Italian text now goes through the same timed subtitles.
- **Silent menus.** The game's audio library sets the CD-audio volume through the old Windows mixer, down to
  nothing in the main menu and at the start of a mission. On Windows 98 that was the CD line alone; on Windows
  10/11 it is the volume of the whole game in the volume mixer, so the menu had no music and no sound. Those
  mixer calls are now ignored. The music option also came installed at 15 of 20, 15 dB under the voices: the
  folder starts at 18 of 20 (the music slider in Options still sets it).
- **Registry.** The game read its install path and language from `HKLM` and kept settings there. The DLL answers
  those reads itself, and what the game writes goes to `[registry]` in `TreRegni.ini`. Nothing is written to the
  Windows registry.
- **Languages.** The Italian and English releases differ only in their text tables, voices, intro movie and
  manual. Those live in `lang\it\` and `lang\en\`, and the DLL opens the files of the chosen language.

## Settings

`TreRegni.ini`, next to the game:

| Section | Key | Values (default first) | Effect |
| --- | --- | --- | --- |
| `[game]` | `language` | `it`, `en` | the language (the launcher writes it) |
| `[launcher]` | `ask` | `1`, `0` | the launcher asks the language at every start |
| `[display]` | `mode` | `fullscreen`, `window` | fullscreen is a borderless window covering the monitor |
| `[display]` | `filter` | `sharp`, `smooth`, `nearest` | scaling: crisp even pixels, bilinear, or plain pixel repetition |
| `[display]` | `integer_scale` | `0`, `1` | scale by whole numbers only (black borders) |
| `[display]` | `renderer` | `gpu`, `gdi` | Direct3D 11, or GDI if the graphics card gives trouble |
| `[display]` | `fps` | `60`, any number, `0` | frames a second at most (0: no limit; the menus then jump to the credits) |
| `[mouse]` | `capture` | `1`, `0` | in full screen, keep the cursor inside the picture while the game is in front |
| `[debug]` | `log` | `1`, `0`, `2`, `3` | `ddraw_log.txt`: 0 none, 1 setup and problems, 2 everything, 3 also files opened |

## Building

Needs Python 3, 7-Zip and Visual Studio 2022 with C++. The game is not in this repository:

- `I Tre Regni\`: the Italian game as installed (`sanguo.exe`, `Mfx.dll`, `DATA`, `RES`, `LEVS`, `SCNS`, `Dialog`,
  `Help`), holding also `FOR U 1.rar` (the English game as installed) and `File for U 2.zip` (the Eidos
  five-language setup, for the English intro movie). See `NOTES.md` for the exact files.
- `deps\Ir50_32.dll`: the Indeo 5.04 video codec, which many games of the time carried on their discs. The release
  zip includes it, so the game plays with nothing else installed; the build stops if it is missing.

```
powershell -ExecutionPolicy Bypass -File tools/make_dist.ps1
```

It runs `build.bat` (the DLL and the launcher), then `tools\build.py` (the game folder: the shared files, plus
`lang\it` and `lang\en`; the archives are unpacked with 7-Zip into `extracted\`), and writes `dist\I Tre Regni\`
and `dist\FateOfTheDragon-Revived.zip`. `python tools/build.py` alone makes the test folder `game\`. Settings,
progress and logs already there are kept.

| Path | Contents |
| --- | --- |
| `wrapper\src\` | the `ddraw.dll` sources (C): `ddraw.c` DirectDraw; `surface.c` surfaces and frame pacing; `present.c` the window, Direct3D 11 / GDI presentation, mouse; `game.c` patches, registry, languages, Indeo 5; `video.c` the movie player |
| `launcher\` | `TreRegni.exe`, the language choice |
| `wrapper\TreRegni.ini` | the default settings |
| `tools\` | `build.py`, `make_dist.ps1`, `run_test.ps1` (automated test runs), `audio_meter.ps1` (how loud the game plays), `fn.py`, `flow.py`, `calls.py`, `disasm.py`, `xref.py` (reading the decompiled code), `ghidra\` export script |
| `NOTES.md` | how the game and the port work, and the findings behind each fix |

## Testing

`tools\run_test.ps1` starts the game in a window, presses keys and clicks at given seconds (clicks in the game's
coordinates; `-Mode` gives its screen size), saves screenshots, closes it, checks that nothing was written to the
registry or outside the folder, and prints the log:

```
pwsh -File tools/run_test.ps1 -Seconds 60 -Shots 5 -Language en -Events "1.5:Escape;3:Escape;4.5:Escape;8:click 397,360"
```

It refuses to start while `sanguo.exe` is running. Posted clicks drive the game's cursor and buttons
(`TRG_TEST_INPUT=1`), so the real mouse and keyboard are never touched, and the test window never takes the
focus. Environment variables read by `ddraw.dll`:

| Variable | Effect |
| --- | --- |
| `TRG_LANGUAGE=it\|en` | language, overrides `[game] language` |
| `TRG_MODE=window\|fullscreen` | overrides `[display] mode` |
| `TRG_CAPTURE=0\|1` | overrides `[mouse] capture` |
| `TRG_LOG_LEVEL=n` | log level, overrides `[debug] log`; 2 adds screen update statistics every 2 s |
| `TRG_LOG=path` | log file instead of `ddraw_log.txt` |
| `TRG_SHOTS=n` | save the shown frame every n seconds in `shots\` (32-bit BMP) |
| `TRG_TEST_INPUT=1` | the game's mouse follows posted messages only, and its window is never activated (test runs) |

## License

The code in this repository is under the [MIT License](LICENSE). Fate of the Dragon and its data belong to their
rights holders.

## Support

This project is free. If it is useful to you, you can [buy me a coffee on Ko-fi](https://ko-fi.com/xsauroxplayer).
