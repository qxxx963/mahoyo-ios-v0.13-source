"""Regenerate local-effect fixtures from the bundled original Android Java math."""
from pathlib import Path
from tempfile import TemporaryDirectory
import subprocess
import shutil

root = Path(__file__).resolve().parents[2]
with TemporaryDirectory() as tmp:
    work = Path(tmp)
    src = work / 'src'
    port = src / 'org/mahoyo/port'
    json = src / 'org/json'
    port.mkdir(parents=True)
    json.mkdir(parents=True)
    for name in ('WaveMesh.java', 'NoiseClock.java'):
        shutil.copy(root / 'android/app/src/main/java/org/mahoyo/port' / name, port / name)
    shutil.copy(Path(__file__).with_name('Reference.java'), port / 'Reference.java')
    # Only the unused JSONObject parsing method needs this stub; tests call constructors directly.
    (json / 'JSONObject.java').write_text('package org.json; public class JSONObject { public double optDouble(String k,double d){return d;} public int optInt(String k,int d){return d;} }\n')
    subprocess.run(['javac', '-d', str(work / 'classes'), *map(str, src.rglob('*.java'))], check=True)
    with (root / 'ios/LocalEffectReference.csv').open('wb') as out:
        subprocess.run(['java', '-cp', str(work / 'classes'), 'org.mahoyo.port.Reference'], stdout=out, check=True)
