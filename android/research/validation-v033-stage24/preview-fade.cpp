#include "../../ios/NativeText.h"
#include "../../runtime/text.h"
#include <codecvt>
#include <locale>
#include <iostream>
// Synthetic text, never game script excerpts. Uniform advances for diagram.
int main(){using namespace woh_ios::text;std::wstring_convert<std::codecvt_utf8_utf16<char16_t>,char16_t> cv;const String s=u"夜色<渐深|jiàn shēn>。";auto p=layout(parse(s),500,52,42,20,[](View v,float f,bool){return count(v)*f;});mahoyo::text::Reveal r;r.speed(10,0);r.reset(cv.to_bytes(s),0);for(auto ms:{225,250,275,300}){r.tick(ms);for(int modern:{0,1}){std::cout<<"F\t"<<ms<<'\t'<<modern<<'\t'<<r.visible()<<'\t'<<(modern?r.nextAlpha8():0)<<'\n';for(auto&g:p.glyphs){auto v=revealSlice(int(r.visible()),g.start,g.characters,count(g.token.reading.value),modern?r.nextAlpha8():0);auto emit=[&](View t,float x,float y,int a,bool ruby){if(!t.empty())std::cout<<"G\t"<<cv.to_bytes(t.data(),t.data()+t.size())<<'\t'<<x<<'\t'<<y<<'\t'<<a<<'\t'<<ruby<<'\n';};emit(prefix(g.token.base,v.solid),g.x,g.baseline,255,false);emit(scalarSlice(g.token.base,v.solid,v.partial),g.x+52*v.solid,g.baseline,modern?r.nextAlpha8():0,false);emit(prefix(g.token.reading.value,v.rubySolid),g.rubyX,g.rubyY,255,true);emit(scalarSlice(g.token.reading.value,v.rubySolid,v.rubyPartial),g.rubyX+52*.45*v.rubySolid,g.rubyY,modern?r.nextAlpha8():0,true);}}}}
