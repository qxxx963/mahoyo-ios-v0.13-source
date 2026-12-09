#!/usr/bin/env python3
"""Compare native corpus probe opcode counts with current explicit dispatch cases.
This is syntactic coverage, not a proof of semantic support or branch reachability.
"""
import argparse, pathlib, re
p=argparse.ArgumentParser();p.add_argument('corpus',type=pathlib.Path);a=p.parse_args()
root=pathlib.Path(__file__).resolve().parent.parent
vm=(root/'runtime/vm/machine.cpp').read_text();vm=vm[vm.index('Flow Machine::execute('):vm.index('Flow Machine::run(')]
host=(root/'runtime/runtime_api.cpp').read_text();host=host[host.index('Flow invoke('):host.index('void applyPendingLanguageUnchecked')]
def cases(s):return {int(x,0) for x in re.findall(r'case\s+(0x[0-9a-fA-F]+|\d+)\s*:',s)}
# Range-dispatched arithmetic and unary logical not are not explicit case labels.
v=cases(vm)|set(range(0x20,0x2c))|{0x3a};h=cases(host)
ops={int(k,16):int(n) for k,n in re.findall(r'^OP ([0-9a-f]+) (\d+)$',a.corpus.read_text(),re.M)}
if not ops:raise SystemExit('No corpus opcode counts')
missing=set(ops)-v-h
print(f'{len(ops)} unique opcodes; {len(set(ops)&v)} VM, {len(set(ops)-v&h)} Host; {sum(ops.values())} instructions')
for k,n in sorted(ops.items()):print(f'{k:04x}\t{n}\t'+('VM' if k in v else 'Host' if k in h else 'MISSING'))
print(f'Unmatched: {len(missing)}. Static dispatch presence only; runtime argument variants may be rejected.')
raise SystemExit(bool(missing))
