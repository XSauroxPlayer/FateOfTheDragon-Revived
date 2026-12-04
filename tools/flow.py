"""Disassembles a range of decomp/sanguo.exe showing only calls, jumps out and pushes of strings/imports.

Usage: python tools/flow.py <start hex> <end hex>"""
import re
import struct
import sys
from pathlib import Path

import capstone
import pefile

pe = pefile.PE(str(Path(__file__).resolve().parent.parent / 'decomp' / 'sanguo.exe'))
img = pe.get_memory_mapped_image()
B = pe.OPTIONAL_HEADER.ImageBase
iat = {i.address: i.name.decode() for e in pe.DIRECTORY_ENTRY_IMPORT for i in e.imports if i.name}


def string_at(va):
    if not (B <= va < B + len(img)):
        return None
    s = img[va - B: va - B + 80].split(b'\0')[0]
    if len(s) >= 3 and all(32 <= c < 127 for c in s):
        return s.decode()
    return None


lo, hi = int(sys.argv[1], 16), int(sys.argv[2], 16)
md = capstone.Cs(capstone.CS_ARCH_X86, capstone.CS_MODE_32)
for ins in md.disasm(img[lo - B: hi - B], lo):
    note = []
    for m in re.findall(r'0x[0-9a-f]{6,8}', ins.op_str):
        v = int(m, 16)
        if v in iat:
            note.append(iat[v])
        elif (s := string_at(v)):
            note.append(repr(s))
    if ins.mnemonic == 'call' or note or (ins.mnemonic.startswith('j') and ins.op_str.startswith('0x')
                                         and not lo <= int(ins.op_str, 16) < hi):
        print(f'{ins.address:08x}  {ins.mnemonic} {ins.op_str}  {" ".join(note)}')
