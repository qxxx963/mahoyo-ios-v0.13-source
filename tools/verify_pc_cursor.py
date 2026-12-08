#!/usr/bin/env python3
"""Read-only check of the supplied unpacked PC PE and the UI HFA directory.
Requires GNU objdump; does not extract or distribute game art.
"""
import hashlib
import re
import subprocess
import sys
from pathlib import Path
from hfa import read_index

def main():
    if len(sys.argv) != 3:
        raise SystemExit('usage: verify_pc_cursor.py WoH.exe.unpacked.exe data00000.hfa')
    exe, archive = map(Path, sys.argv[1:])
    digest = hashlib.sha256(exe.read_bytes()).hexdigest()
    imports = subprocess.check_output(['objdump', '-p', str(exe)], text=True)
    assert re.search(r'001f4710\s+.*\bLoadCursorW\b', imports), 'unexpected IAT'
    text = subprocess.check_output(['objdump', '-d', '-M', 'intel', '--start-address=0x1401211ac', '--stop-address=0x1401211c1', str(exe)], text=True)
    for addr, pattern in [('1401211ac',r'ba 00 7f 00 00\s+mov\s+edx,0x7f00'),('1401211b5',r'33 c9\s+xor\s+ecx,ecx'),('1401211bb',r'ff 15 4f 35 0d 00\s+call\s+.*0x1401f4710')]:
        assert re.search(addr+r':\s+'+pattern, text), 'unexpected instruction '+addr
    print('PE SHA256:',digest)
    print('PASS: LoadCursorW IAT, resource ID 0x7f00, null module, direct call; standard IDC_ARROW at initialization')
    print('Note: not proof of all in-game cursor states or exact Windows bitmap pixels.')
    with archive.open('rb') as f:
        entries, _ = read_index(f, archive.stat().st_size)
    names = [e.name for e in entries if any(x in e.name.lower() for x in ('cursor','cursol','mouse','pointer','.cur','.ani'))]
    print('UI archive entries:',len(entries))
    print('Name matches:', ', '.join(names))
    print('Names alone do not establish system cursor use.')
if __name__ == '__main__':
    main()
