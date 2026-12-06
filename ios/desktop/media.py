"""Offline iOS media indexing from verified, locally owned HFA members."""
import re, struct
from pathlib import Path

SAFE_NAME = re.compile(r'[a-z0-9_ .-]+\.(?:hw|mp4)\Z')

def copy_range(member, target, skip=0):
    length = member.entry.size
    if not 0 <= skip <= length or member.entry.offset < 0:
        raise ValueError('Invalid media range')
    with member.archive.open('rb') as src, target.open('wb') as dst:
        src.seek(member.entry.offset + skip)
        remaining = length - skip
        while remaining:
            chunk = src.read(min(1024 * 1024, remaining))
            if not chunk: raise ValueError('Truncated media member')
            dst.write(chunk)
            remaining -= len(chunk)

def index_member(name, member, output, *, copy_video=True):
    if not SAFE_NAME.fullmatch(name) or name.startswith('.'):
        raise ValueError('Unsafe media name: '+name)
    if name.endswith('.mp4'):
        if copy_video:
            target = output / 'video' / name
            target.parent.mkdir(parents=True, exist_ok=True)
            copy_range(member, target)
        return 'video/'+name
    with member.archive.open('rb') as src:
        src.seek(member.entry.offset); h = src.read(68)
    if (len(h) != 68 or struct.unpack_from('<I', h)[0] != 64 or
        h[4:6] != b'hw' or h[64:68] != b'OggS' or
        struct.unpack_from('<I',h,8)[0] != member.entry.size-64):
        raise ValueError('Invalid HW wrapper: '+name)
    # Preserve the compressed Ogg payload inside the original HFA archive.
    return 'hfa/'+name

def prepare_media(index, output, *, copy_video=True):
    entries = [(name,m) for name,m in sorted(index.items()) if name.endswith(('.hw','.mp4'))]
    files = {}
    for i,(name,m) in enumerate(entries):
        if i%100==0: print(f'Preparing local media {i}/{len(entries)}',flush=True)
        files[name] = index_member(name,m,output,copy_video=copy_video)
    return files
