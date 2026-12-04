"""Lists code addresses that reference an import (call/jmp through the IAT) of decomp/sanguo.exe.

Usage: python tools/xref.py <ImportName> [...]"""
import struct
import sys
from pathlib import Path

import pefile

pe = pefile.PE(str(Path(__file__).resolve().parent.parent / 'decomp' / 'sanguo.exe'))
img = pe.get_memory_mapped_image()
base = pe.OPTIONAL_HEADER.ImageBase
text = next(s for s in pe.sections if s.Name.startswith(b'.text'))
lo, hi = text.VirtualAddress, text.VirtualAddress + text.Misc_VirtualSize
for e in pe.DIRECTORY_ENTRY_IMPORT:
    for i in e.imports:
        name = i.name.decode() if i.name else f'#{i.ordinal}'
        if name not in sys.argv[1:]:
            continue
        pat = struct.pack('<I', i.address)
        refs, at = [], img.find(pat, lo)
        while 0 <= at < hi:
            refs.append(f'{base + at - 2:#x}')
            at = img.find(pat, at + 1)
        print(e.dll.decode(), name, ' '.join(refs))
