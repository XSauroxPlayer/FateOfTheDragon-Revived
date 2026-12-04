# Prints the decompiled function(s) at the given addresses from decomp/sanguo/all.c
import sys, re
import os
src = open(os.environ.get("FN_SRC", "decomp/sanguo/all.c"), encoding="utf-8").read()
parts = re.split(r'\n// ===== ', src)
for a in sys.argv[1:]:
    a = a.lower().replace('0x', '').zfill(8)
    for p in parts:
        if p.split('\n', 1)[0].endswith('@ ' + a + ' ====='):
            print('// ===== ' + p)
