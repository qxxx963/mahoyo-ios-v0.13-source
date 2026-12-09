#!/usr/bin/env python3
"""Run Build 381 host tests on user-provided HFA archives without retaining assets."""
import argparse
from pathlib import Path
import re
import subprocess
import tempfile
from hfa import read_index, read_at

def extract(source, target, pattern):
    target.mkdir()
    size = source.stat().st_size
    with source.open('rb') as src:
        entries, meta = read_index(src, size)
        if meta['duplicate_names']:
            raise ValueError('duplicate HFA names')
        for entry in entries:
            if pattern.fullmatch(entry.name):
                (target / entry.name).write_bytes(read_at(src, entry.offset, entry.size, size))

def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('resources', type=Path)
    p.add_argument('build', type=Path)
    a = p.parse_args()
    with tempfile.TemporaryDirectory(prefix='woh-font-rule-') as td:
        root = Path(td)
        extract(a.resources / 'data00100.hfa', root / 'font', re.compile(r'Font0[0-3]000[01]\.ccit|Font0[0-3]0100\.ccit|FONT_(?:ja|en|zc|zt)_(?:[0-9]{3}|H[0-9]{2}|italic_[0-9]{2})\.mzp'))
        extract(a.resources / 'data00010.hfa', root / 'rule', re.compile(r'rule_(?:0[1-9]|1[0-4])\.cbg'))
        for target, name in [('mahoyo_ios_bitmap_font_tests','font'), ('mahoyo_ios_rule_asset_tests','rule')]:
            subprocess.run([str((a.build / target).resolve()),str(root / name)], check=True)

if __name__ == '__main__':
    main()
