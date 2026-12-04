"""Lists direct calls/jumps (E8/E9 rel32) to an address in decomp/sanguo.exe (or --file NAME).

Usage: python tools/calls.py [--file NAME] <hex address> [...]"""
import struct
import sys
from pathlib import Path

import pefile

name = 'sanguo.exe'
if sys.argv[1] == '--file':
    name = sys.argv[2]
    del sys.argv[1:3]
pe = pefile.PE(str(Path(__file__).resolve().parent.parent / 'decomp' / name))
img = pe.get_memory_mapped_image()
base = pe.OPTIONAL_HEADER.ImageBase
text = next(s for s in pe.sections if s.Name.startswith(b'.text'))
lo, hi = text.VirtualAddress, text.VirtualAddress + text.Misc_VirtualSize
for a in sys.argv[1:]:
    target = int(a, 16)
    hits = []
    for i in range(lo, hi - 5):
        if img[i] in (0xE8, 0xE9) and base + i + 5 + struct.unpack_from('<i', img, i + 1)[0] == target:
            hits.append(f'{base + i:#x}{"" if img[i] == 0xE8 else " (jmp)"}')
    print(f'{target:#x}:', ' '.join(hits) or 'none')
