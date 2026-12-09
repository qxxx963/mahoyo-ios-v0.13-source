#include "ChengkongText.h"
#include <cassert>
#include <fstream>
#include <iostream>
#include <iterator>
#include <initializer_list>
#include <codecvt>
#include <locale>
#include <sstream>
#include <algorithm>
#include "NativeText.h"
#include "NativeFontIndex.h"
using namespace woh_ios::chengkong;
static std::string read(const char*p){std::ifstream f(p,std::ios::binary);if(!f)throw std::runtime_error("Missing test text");return {std::istreambuf_iterator<char>(f),{}};}
template<class F>void reject(F f){try{f();}catch(const std::runtime_error&){return;}throw std::runtime_error("Invalid input accepted");}
int main(int argc,char**argv){assert(validate("甲\r\n\r\n乙^丙\n")==3);assert(validate("甲\n乙")==2);assert(validate("\n")==1);assert(validate("<字|音> @i @r　\n")==1);for(std::string bad:std::initializer_list<std::string>{"", "\xef\xbb\xbf" "a", "a\r", "\xc0\xaf", "\xed\xa0\x80", "\xf4\x90\x80\x80", "\xe4\xb8",std::string("a\0b",3),std::string(65537,'x')})reject([&]{validate(bad);});
 verifyDisplayRows("魔法使之夜\n<字|音> @i @r\r\n\xf0\x9f\x98\x80^下一行");reject([]{verifyDisplayRows("正常\n<字|@p2,3>\n");});reject([]{verifyDisplayRows("<字^字|音>\n");});
 std::string base,patch;for(size_t i=0;i<steamRows;++i){base+="原文\r\n";patch+="译文\n";}verify(base,patch);reject([&]{verify(base,patch+"extra\n");});reject([&]{verify(base,"少行\n");});std::cout<<"synthetic UTF-8, controls, row index, row count checks passed\n";
 if(argc>=3){auto a=read(argv[1]),b=read(argv[2]);verify(a,b);std::cout<<"reference official and unremapped translation: "<<validate(a)<<" / "<<validate(b)<<" rows; "<<a.size()<<" / "<<b.size()<<" bytes\n";
 std::istringstream stream(b);std::string row;size_t parsed=0,errors=0;std::wstring_convert<std::codecvt_utf8_utf16<char16_t>,char16_t> utf;
 while(std::getline(stream,row)){if(!row.empty()&&row.back()=='\r')row.pop_back();std::replace(row.begin(),row.end(),'^','\n');try{auto tokens=woh_ios::text::parse(utf.from_bytes(row));(void)tokens;++parsed;}catch(const std::exception&){++errors;}}
 std::cout<<"translation row parser: "<<parsed<<" succeeded, "<<errors<<" exceptions (not a semantic/full game test)\n";
 if(argc==4){auto raw=read(argv[3]);auto idx=woh_ios::font_index::parse({raw.begin(),raw.end()});auto coverage=[&](const std::string& text){std::map<uint32_t,size_t> han;for(auto c:utf.from_bytes(text))if(c>=0x4e00&&c<=0x9fff)++han[c];size_t missing=0,occurrences=0;for(auto [cp,n]:han)if(!idx.glyphs.count(cp)){++missing;occurrences+=n;}std::cout<<"BMP Han unique="<<han.size()<<" absent from normal CCIT="<<missing<<" missing occurrences="<<occurrences<<"\n";};std::cout<<"official: ";coverage(a);std::cout<<"translation: ";coverage(b);}
 }}
