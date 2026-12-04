r"""Builds the playable game folder from the original material: no installer, nothing written outside the folder.

    python tools/build.py [--out game]

Sources (see NOTES.md):
  I Tre Regni/                        the Italian game, installed: exe, shared data, Italian text and voices
  I Tre Regni/FOR U 1.rar             the English game, installed (MYTH): English text and voices
  I Tre Regni/File for U 2.zip        the 5-language Eidos release (NSIS): the English intro movie (fod.avi)
The two archives are unpacked with 7-Zip into extracted/en and extracted/nsis the first time.

Layout: the shared files in the folder; what changes with the language in lang\<code>\ (same relative paths), which
our ddraw.dll reads instead of the shared ones: lang\it, lang\en. Files already in the folder that are not ours
(settings, saves, logs) are kept; files are rewritten only when their size or date differs.
"""
import argparse
import filecmp
import os
import shutil
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
IT = os.path.join(ROOT, 'I Tre Regni')
EN = os.path.join(ROOT, 'extracted', 'en')
NSIS = os.path.join(ROOT, 'extracted', 'nsis')
SEVENZIP = r'C:\Program Files\7-Zip\7z.exe'

# Italian folder entries that are not the game (archives of the other releases, the crack's archive)
SKIP_IT = {'file for u 2.zip', 'for u 1.rar', 'sanguo.rar'}
# files the game rewrites (player profile and campaign progress, settings): copied only when missing
GAME_STATE = {'default.sty', 'sysinfo.cfg'}

OURS = [
    (os.path.join(ROOT, 'wrapper', 'build', 'ddraw', 'Release', 'ddraw.dll'), 'ddraw.dll'),
    (os.path.join(ROOT, 'wrapper', 'build', 'launcher', 'Release', 'TreRegni.exe'), 'TreRegni.exe'),
    (os.path.join(ROOT, 'docs', 'README-Revived.txt'), 'README-Revived.txt'),
    (os.path.join(ROOT, 'wrapper', 'TreRegni.ini'), 'TreRegni.ini'),  # only when missing
    (os.path.join(ROOT, 'deps', 'Ir50_32.dll'), 'Ir50_32.dll'),
]


def lang_specific(rel):
    """True for the files that differ between the languages (relative path, any case)."""
    r = rel.lower().replace('/', '\\')
    return (r.startswith('dialog\\') or r == 'data\\fod.avi' or r == 'help\\manual.html' or r == 'readme.txt'
            or r.startswith('data\\italian.') or r.startswith('data\\english.'))


def music_default(path):
    """SysInfo.cfg (the game's options) as installed has the music at 15 of 20, which Mfx.dll plays 16.5 dB down
    (the voices: 1.5 dB): hardly heard. 18 of 20 is 7.5 dB down, still under the voices. Offset 0x14: the music
    volume, 0..20 (FUN_004bf940)."""
    data = bytearray(open(path, 'rb').read())
    if data[:4] == b'4pe\0' and len(data) >= 0x18 and data[0x14] == 15:
        data[0x14] = 18
        open(path, 'wb').write(data)


def unpack():
    if not os.path.isdir(EN):
        tmp = EN + '_tmp'
        subprocess.run([SEVENZIP, 'x', '-y', '-o' + tmp, os.path.join(IT, 'FOR U 1.rar')], check=True,
                       stdout=subprocess.DEVNULL)
        os.rename(os.path.join(tmp, 'Fate of the Dragon'), EN)
        os.rmdir(tmp)
    if not os.path.isdir(NSIS):
        tmp = NSIS + '_zip'
        subprocess.run([SEVENZIP, 'x', '-y', '-o' + tmp, os.path.join(IT, 'File for U 2.zip')], check=True,
                       stdout=subprocess.DEVNULL)
        setup = os.path.join(tmp, 'File for U 2', 'FateoftheDragonSetup_2.exe')
        subprocess.run([SEVENZIP, 'x', '-y', '-o' + NSIS, setup], check=True, stdout=subprocess.DEVNULL)
        shutil.rmtree(tmp)


def files(top):
    for dp, dn, fn in os.walk(top):
        for f in fn:
            p = os.path.join(dp, f)
            yield os.path.relpath(p, top), p


def find(top, rel):
    """rel inside top, matching each part in any case (the releases spell the names differently)."""
    cur = top
    for part in rel.replace('/', '\\').split('\\'):
        if not os.path.isdir(cur):
            return None
        hit = [e for e in os.listdir(cur) if e.lower() == part.lower()]
        if not hit:
            return None
        cur = os.path.join(cur, hit[0])
    return cur if os.path.isfile(cur) else None


def copy(src, dst, stats):
    if os.path.isfile(dst) and os.path.getsize(dst) == os.path.getsize(src) and \
            int(os.path.getmtime(dst)) == int(os.path.getmtime(src)):
        stats['same'] += 1
        return
    os.makedirs(os.path.dirname(dst), exist_ok=True)
    shutil.copy2(src, dst)
    stats['copied'] += 1


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--out', default=os.path.join(ROOT, 'game'))
    args = ap.parse_args()
    if not os.path.isfile(os.path.join(IT, 'sanguo.exe')):
        sys.exit(f'missing {IT}\\sanguo.exe')
    unpack()
    out = args.out
    stats = {'copied': 0, 'same': 0}

    # shared files and the Italian ones (the Italian installation is complete)
    for rel, src in files(IT):
        if rel.split(os.sep)[0].lower() in SKIP_IT:
            continue
        dst = os.path.join(out, 'lang', 'it', rel) if lang_specific(rel) else os.path.join(out, rel)
        if rel.lower() in GAME_STATE and os.path.isfile(dst):
            continue
        copy(src, dst, stats)
        if rel.lower() == 'sysinfo.cfg':
            music_default(dst)

    # English: text, voices, manual and readme from the MYTH copy; the intro movie from the NSIS release
    en = [(rel, src) for rel, src in files(EN) if lang_specific(rel)]
    en.append(('DATA\\fod.avi', os.path.join(NSIS, 'DATA', 'fod.avi')))
    for rel, src in en:
        copy(src, os.path.join(out, 'lang', 'en', rel), stats)

    # every voice the Italian game has must exist in English too
    missing = [rel for rel, _ in files(os.path.join(out, 'lang', 'it'))
               if not find(os.path.join(out, 'lang', 'en'), rel) and not rel.lower().startswith('data\\italian.')]
    if missing:
        print('English files missing:', ', '.join(missing))

    # the folder must play on its own: every file of ours, the Indeo 5 codec included, or no build
    missing = [src for src, _ in OURS if not os.path.isfile(src)]
    if missing:
        sys.exit('missing, the folder would not be complete: ' + ', '.join(missing))
    for src, name in OURS:
        dst = os.path.join(out, name)
        if name.endswith('.ini'):
            if not os.path.isfile(dst):
                shutil.copy2(src, dst)
        else:
            shutil.copy2(src, dst)
    print(f'{out}: {stats["copied"]} files copied, {stats["same"]} unchanged')


if __name__ == '__main__':
    main()
