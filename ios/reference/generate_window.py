"""Execute upstream WindowMask geometry and NoiseSpecial CPU reference without Android SDK."""
from pathlib import Path
from tempfile import TemporaryDirectory
import subprocess
import shutil
root=Path(__file__).resolve().parents[2]
up=root/'android/app/src/main/java/org/mahoyo/port'
with TemporaryDirectory() as tmp:
    d=Path(tmp); p=d/'org/mahoyo/port'; j=d/'org/json'; p.mkdir(parents=True); j.mkdir(parents=True)
    original=(up/'WindowMask.java').read_text()
    # The geometry classes and scalar opacity function are copied verbatim; no GL code is executed.
    geometry=original[original.index('    static final int WIDTH='):original.index('    static List<JSONObject> children(')]
    opacity=original[original.index('    static float childOpacity(double alpha)'):original.index('    static float childOpacity(JSONObject child)')]
    (p/'WindowMask.java').write_text('package org.mahoyo.port;\nimport java.util.*;\nimport org.json.JSONObject;\nfinal class WindowMask {\n'+geometry+opacity+'}\n')
    (j/'JSONObject.java').write_text('package org.json; public class JSONObject { public int optInt(String k,int d){return d;} }\n')
    shutil.copy(up/'NoiseSpecial.java',p/'NoiseSpecial.java')
    shutil.copy(Path(__file__).with_name('WindowReference.java'),p/'WindowReference.java')
    subprocess.run(['javac','-d',str(d/'classes'),*map(str,d.rglob('*.java'))],check=True)
    with (root/'ios/WindowReference.csv').open('wb') as out:
        subprocess.run(['java','-cp',str(d/'classes'),'org.mahoyo.port.WindowReference'],stdout=out,check=True)
