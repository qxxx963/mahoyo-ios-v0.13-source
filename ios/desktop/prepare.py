#!/usr/bin/env python3
"""Prepare local Steam 1.1 assets for iOS, without signing in or downloading games."""
import argparse, base64, csv, hashlib, io, json, os, shutil, struct, subprocess, sys, tempfile
from pathlib import Path
ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/'tools'))
from prepare_assets import build_index, _convert
from asset_codecs import decode_lenzu
from media import prepare_media

def sha(p):
    with p.open('rb') as f: return hashlib.file_digest(f,'sha256').hexdigest()
def read(member, cap=64*1024*1024):
    if member.entry.size>cap: raise ValueError('HFA member too large')
    with member.archive.open('rb') as f:
        f.seek(member.entry.offset); data=f.read(member.entry.size)
    if len(data)!=member.entry.size: raise ValueError('Truncated HFA')
    return data

def prefix(member, n, off=0):
    if off<0 or off+n>member.entry.size: raise ValueError('Bad HFA descriptor')
    with member.archive.open('rb') as f:
        f.seek(member.entry.offset+off); b=f.read(n)
    if len(b)!=n: raise ValueError('Truncated HFA')
    return b

def dimensions(m):
    h=prefix(m,16)
    if h.startswith(b'CompressedBG_MT'):
        w,h,stripe,depth=struct.unpack_from('<4I',prefix(m,32),16)
        if not stripe or depth not in (8,24,32): raise ValueError('Invalid CBG')
    elif h.startswith(b'mrgd00'):
        count,sector,offset=struct.unpack_from('<3H',h,6)
        if not count or offset>=2048: raise ValueError('Invalid MZP index')
        p=prefix(m,16,8+count*8+sector*2048+offset);w,h,tw,th,nx,ny=struct.unpack_from('<6H',p);border=p[15]
        if not nx or not ny or not tw or not th or border*2>=min(tw,th) or 1+nx*ny!=count: raise ValueError('Invalid MZP')
        w-=2*border*(nx-1);h-=2*border*(ny-1)
    else: raise ValueError('Unknown image descriptor')
    if not 0<w<=65535 or not 0<h<=65535 or w*h>64*1024*1024: raise ValueError('Image budget')
    return w,h

def copy_archives(source, game, names, *, metadata_only=False):
    if metadata_only:
        return
    (game/'archives').mkdir()
    for name in names:
        print('Copying',name,flush=True)
        shutil.copyfile(source/name,game/'archives'/name)

def prepare(source,output,jar,*,metadata_only=False):
    source,output,jar=source.resolve(),output.resolve(),jar.resolve()
    if output.exists() or output.is_relative_to(source) or source.is_relative_to(output): raise ValueError('Choose a new output folder outside source')
    profile=json.loads((ROOT/'data/steam11-source-profile.json').read_text())
    expected={r['name']:r for r in profile['archives']};actual={p.name for p in source.iterdir() if p.is_file() and p.suffix.lower()=='.hfa'}
    if actual!=set(expected): raise ValueError('Missing or unsupported HFA files; expected Steam 1.1. Missing: '+', '.join(sorted(set(expected)-actual))+'; extra: '+', '.join(sorted(actual-set(expected))))
    exe=source/'WoH.exe'
    if sha(exe)!='7a718cfca3fccafd9d7984e41206473a6152098d6e0f7374c52abf1581b6ad9a': raise ValueError('Unsupported executable')
    for name,r in expected.items():
        print('Verifying',name,flush=True);p=source/name
        if p.stat().st_size!=r['bytes'] or sha(p)!=r['sha256']: raise ValueError('Unsupported or corrupt '+name)
    index,_=build_index(source);output.parent.mkdir(parents=True,exist_ok=True)
    with tempfile.TemporaryDirectory(prefix='mahoyo-ios-',dir=output.parent) as temp:
        tmp=Path(temp);game=tmp/'game';game.mkdir();meta=game/'meta';meta.mkdir(); classes=tmp/'classes';classes.mkdir()
        src=ROOT/'android/app/src/main/java/org/mahoyo/port'
        subprocess.run(['javac','-encoding','UTF-8','-cp',str(jar),'-d',str(classes),*[str(src/f'{x}.java') for x in ('SteamPe','SteamAccessors','SteamMetadata')],str(Path(__file__).with_name('MetadataTool.java'))],check=True)
        cmd=['java','-cp',os.pathsep.join([str(classes),str(jar)]),'org.mahoyo.port.MetadataTool']
        subprocess.run(cmd+['resource',str(exe),str(tmp/'messages.raw')],check=True)
        rows=list(csv.reader(io.StringIO(decode_lenzu((tmp/'messages.raw').read_bytes()).decode('utf-8-sig'))));rows=[r for r in rows if r]
        (tmp/'messages.tsv').write_text('\n'.join('\t'.join(base64.b64encode(f.encode()).decode() for f in row) for row in rows)+'\n',encoding='utf-8')
        for name,m in index.items():
            if Path(name).suffix in ('.chs','.ctd','.ccit'):
                # Only runtime metadata is decoded; original media remain packed.
                _convert(read(m),name,game)
        subprocess.run(cmd+['tables',str(exe),str(game/'scripts/archive.chs'),str(tmp/'messages.tsv'),str(meta)],check=True)
        sizes={name:dimensions(m) for name,m in index.items() if name.endswith(('.mzp','.cbg'))}
        geometry=[]
        for row in json.loads((meta/'bitmap-recipes.json').read_text())['records']:
            name,primary,alias=row['key'],row['primary'],row['alias']
            if name not in sizes or primary not in sizes: continue
            target=dimensions(index[primary]);old=sizes[name]
            if alias is not None: geometry.append(f'"{name}" {old[0]} {old[1]} {target[0]} {target[1]}\n')
            sizes[name]=target
        (meta/'native-composite-geometry.tsv').write_text('WOHCOMPOSITEGEOMETRY1 1a9bdcf53a9e6ff181c9312d1c9186cf97bee2db873e39f29ad6b81c1b8b540b abef1143c161fc1573f7c6478b9f0024cb32a766e72a5da087b54a3a8b9e0f2f '+str(len(geometry))+'\n'+''.join(geometry),encoding='utf-8')
        (meta/'image-dimensions.tsv').write_text('WOH_IMAGE_DIMENSIONS1\n'+''.join(f'{k}\t{w}\t{h}\n' for k,(w,h) in sorted(sizes.items())),encoding='utf-8')
        loops=[]
        for name,m in sorted(index.items()):
            if name.endswith('.hw'):
                h=prefix(m,64);size,=struct.unpack_from('<I',h,8)
                if struct.unpack_from('<I',h)[0]!=64 or size!=m.entry.size-64: raise ValueError('Invalid HW header')
                loops.append(name+'\t'+'\t'.join(map(str,struct.unpack_from('<6I',h,12)))+'\n')
        (meta/'audio-loop-map.tsv').write_text(''.join(loops),encoding='utf-8')
        (meta/'game-edition.txt').write_text('WOHEDITION1\nvanilla\n',encoding='utf-8')
        for side in (20,64,80,128,256,512):
            for kind in ('normal','inv'):
                name=f'alphagradation{"_inv" if kind=="inv" else ""}{side:03}.cbg';r=_convert(read(index[name]),name,game);(game/r['path']).replace(meta/f'window-atlas-{kind}-{side:03}.png')
        (game/'images').mkdir(exist_ok=True)
        copy_archives(source,game,expected,metadata_only=metadata_only)
        media=prepare_media(index,game,copy_video=not metadata_only)
        (meta/'ios-media.json').write_text(json.dumps(media,ensure_ascii=False),encoding="utf-8")
        (game/'ios-prepared.json').write_text(json.dumps({'schema':3,'buildId':profile['steam']['buildId'],'archives':list(expected),'metadataOnly':metadata_only},indent=2))
        game.rename(output)
    print('Prepared:',output)

if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('source',type=Path);p.add_argument('output',type=Path);p.add_argument('--iced-jar',type=Path,required=True);p.add_argument('--metadata-only',action='store_true',help='Generate a MahoyoMetadata sidecar for v0.14+ without copying HFA or MP4');a=p.parse_args();prepare(a.source,a.output,a.iced_jar,metadata_only=a.metadata_only)
