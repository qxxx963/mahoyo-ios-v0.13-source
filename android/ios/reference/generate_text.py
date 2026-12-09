"""Execute unmodified Android text parser/reading functions as a pure Java fixture."""
from pathlib import Path
from tempfile import TemporaryDirectory
import subprocess
root=Path(__file__).resolve().parents[2]
java=(root/'android/app/src/main/java/org/mahoyo/port/TextOverlay.java').read_text()
classes=java[java.index('    static final class RubyReading {'):java.index('    private static final class Glyph {')]
reveal=java[java.index('    static String visiblePrefix('):java.index('\n',java.index('    static int rubyVisibleCharacters('))+1]
harness=r'''
static String hex(String s){StringBuilder b=new StringBuilder();for(int i=0;i<s.length();i++)b.append(String.format(Locale.ROOT,"%04x",(int)s.charAt(i)));return b.toString();}
public static void main(String[] args){
 String[] samples={"", "日中文 English 😀e\u0301", "@i<漢字|かんじ>@c1赤@c5影@r@o白\n@z@a1<i>斜</i><fr>正", "<本|@p -１２,+３/ほん><字|@_じ><@o複合|@iよみ>", "甲乙。　\n終！  ", "@c0白@c2灰@c3灰@c4灰@c6縁@c9黒@a2@r終", "<i STYLE>test</I><FR>reset", "<literal> @unknown", "<A|@p99999999999,-99999999999/B>", "<空|>\n@o<AB|x>", "\u00a0\u0085\u2007\u202f\u3000", "<A😀|あいうえお>"};
 for(String s:samples){List<NativeTextToken> ts=NativeTextToken.parse(s);System.out.println("S\t"+hex(s));for(int i=0;i<ts.size();i++){NativeTextToken t=ts.get(i);System.out.printf(Locale.ROOT,"T\t%s\t%s\t%d\t%d\t%d\t%d\t%d\t%d\t%s\t%08x\t%d\t%d\t%d%n",hex(t.base),hex(t.ruby.text),t.ruby.x,t.ruby.y,t.ruby.fixedLeft?1:0,t.newline?1:0,t.noWrap?1:0,t.italic?1:0,t.color==null?"-":String.format(Locale.ROOT,"%08x",t.color),t.shadow,NativeTextToken.spacing(t)?1:0,NativeTextToken.lineEndAfter(ts,i)?1:0,NativeTextToken.hangingAt(ts,i)?1:0);}}
 for(int b=0;b<=8;b++)for(int r=0;r<=9;r++)for(int v=0;v<=b+1;v++)System.out.printf(Locale.ROOT,"R\t%d\t%d\t%d\t%d%n",v,b,r,rubyVisibleCharacters(v,b,r));
}
'''
with TemporaryDirectory() as tmp:
 p=Path(tmp)/'TextReference.java';p.write_text('import java.util.*; public class TextReference {\n'+classes+reveal+harness+'}\n')
 subprocess.run(['javac','-encoding','UTF-8',str(p)],check=True)
 with (root/'ios/TextReference.tsv').open('wb') as f:subprocess.run(['java','-cp',tmp,'TextReference'],stdout=f,check=True)
