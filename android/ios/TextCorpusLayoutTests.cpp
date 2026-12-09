#include "NativeText.h"
#include "../runtime/text.h"
#include <fstream>
#include <iostream>
#include <codecvt>
#include <locale>
#include <stdexcept>
using namespace woh_ios::text;
static void check(bool condition,const char* msg){if(!condition)throw std::runtime_error(msg);}
int main(int argc,char**argv){
 auto measure=[](View s,float f,bool){return count(s)*f;};
 for(int a=1;a<argc;++a){std::ifstream in(argv[a]);check(bool(in),"missing corpus");std::string row;size_t rows=0,glyphs=0,rubies=0,reveal=0,overhang=0,fade=0;std::wstring_convert<std::codecvt_utf8_utf16<char16_t>,char16_t> utf;
 while(std::getline(in,row)){++rows;if(!row.empty()&&row.back()=='\r')row.pop_back();auto normalized=mahoyo::text::compactDialogueSpacing(mahoyo::text::stripDisplayControls(mahoyo::text::normalizeCtdLine(row)));auto p=layout(parse(utf.from_bytes(normalized)),1320,52,42,20,measure);check(size_t(p.characters)==mahoyo::text::visibleLength(normalized),"runtime/renderer reveal count differs");auto bounds=clipBounds(p,300,120,52,true);check(std::isfinite(bounds.left)&&std::isfinite(bounds.top)&&std::isfinite(bounds.right)&&bounds.left>=-300&&bounds.right<=1620&&bounds.top>=-120,"invalid clip bounds");if(p.leftEdge<0||p.rightEdge>1320)++overhang;int last=0;for(auto& g:p.glyphs){check(g.start>=last&&g.characters>0&&g.start+g.characters<=p.characters,"invalid glyph reveal interval");last=g.start+g.characters;++glyphs;int nr=count(g.token.reading.value);for(int n=0;n<g.characters;++n){auto v=revealSlice(g.start+n,g.start,g.characters,nr,127);check(v.solid==n&&v.partial==1&&count(scalarSlice(g.token.base,n,1))==1,"fractional base scalar");check(v.rubySolid+v.rubyPartial==rubyVisible(n+1,g.characters,nr)&&count(scalarSlice(g.token.reading.value,v.rubySolid,v.rubyPartial))==v.rubyPartial,"fractional ruby scalar prefix");++fade;}if(nr){++rubies;int prev=0;for(int n=0;n<=g.characters;++n){int v=rubyVisible(n,g.characters,nr);check(v>=prev&&v<=nr,"ruby reveal monotonicity");check(count(prefix(g.token.reading.value,v))==v,"ruby scalar prefix");prev=v;++reveal;}check(prev==nr,"ruby incomplete");}}
 }
 check(rows==24134,"expected reference row count");std::cout<<"corpus "<<a<<": "<<rows<<" rows, "<<glyphs<<" drawable tokens, "<<rubies<<" ruby tokens, "<<reveal<<" ruby reveal states, "<<overhang<<" rows with expanded horizontal bounds, "<<fade<<" fractional glyph states; PASS\n";
 }
}
