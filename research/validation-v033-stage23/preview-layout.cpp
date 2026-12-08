#include "NativeText.h"
#include <iostream>
#include <codecvt>
#include <locale>
using namespace woh_ios::text;
int main(){std::wstring_convert<std::codecvt_utf8_utf16<char16_t>,char16_t> u;int i=0;for(auto s:{u"甲乙丙丁，戊己",u"甲乙丙「丁戊」",u"<星|星星星星星星星星星星星星>光"}){auto p=layout(parse(s),208,52,42,20,[](View s,float f,bool){return count(s)*f;});std::cout<<"S\t"<<i++<<"\t"<<p.rightEdge<<"\n";for(auto&g:p.glyphs)std::cout<<"G\t"<<u.to_bytes(g.token.base)<<"\t"<<g.x<<"\t"<<g.baseline<<"\t"<<u.to_bytes(g.token.reading.value)<<"\t"<<g.rubyX<<"\t"<<g.rubyY<<"\n";}}
