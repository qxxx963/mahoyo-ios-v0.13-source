#include "NativeText.h"
#include "WarmImages.h"
#include <iostream>
#include <cstdlib>
#include <fstream>
#include <sstream>
#include <iomanip>
using namespace woh_ios::text;
static void check(bool yes,const char*m){if(!yes){std::cerr<<m<<'\n';std::exit(1);}}
static bool near(float a,float b){return std::abs(a-b)<.001f;}
static String unhex(const std::string&s){String v;for(size_t i=0;i<s.size();i+=4)v.push_back(char16_t(std::stoul(s.substr(i,4),nullptr,16)));return v;}
static std::vector<std::string> split(const std::string&s){std::vector<std::string> v;size_t p=0;for(;;){auto n=s.find('\t',p);v.push_back(s.substr(p,n==std::string::npos?n:n-p));if(n==std::string::npos)break;p=n+1;}return v;}
static void reference(const char*path){std::ifstream f(path);check(bool(f),"open reference fixture");std::string line;std::vector<Token> ts;size_t i=0,nt=0,nr=0,ns=0;while(std::getline(f,line)){auto v=split(line);if(v[0]=="S"){check(i==ts.size(),"reference token count");ts=parse(unhex(v.at(1)));i=0;++ns;}else if(v[0]=="T"){check(v.size()==14&&i<ts.size(),"reference row shape");auto&t=ts[i];check(t.base==unhex(v[1])&&t.reading.value==unhex(v[2]),"reference base/reading");check(t.reading.x==std::stoi(v[3])&&t.reading.y==std::stoi(v[4])&&t.reading.fixed==bool(std::stoi(v[5])),"reference ruby offsets");check(t.newline==bool(std::stoi(v[6]))&&t.noWrap==bool(std::stoi(v[7]))&&t.italic==bool(std::stoi(v[8])),"reference styles");check(t.color==(v[9]=="-"?-1:int64_t(std::stoul(v[9],nullptr,16)))&&t.shadow==std::stoul(v[10],nullptr,16),"reference color/shadow");check(spacing(t)==bool(std::stoi(v[11]))&&lineEndAfter(ts,i)==bool(std::stoi(v[12]))&&hanging(ts,i)==bool(std::stoi(v[13])),"reference whitespace/hanging");++i;++nt;}else if(v[0]=="R"){check(rubyVisible(std::stoi(v.at(1)),std::stoi(v.at(2)),std::stoi(v.at(3)))==std::stoi(v.at(4)),"reference ruby reveal");++nr;}else check(false,"unknown reference record");}check(i==ts.size()&&ns==12&&nt==78&&nr==540,"reference sample coverage");std::cout<<ns<<" Java parser cases, "<<nt<<" tokens, "<<nr<<" ruby reveal samples matched\n";}
int main(int argc,char**argv){
 auto t=parse(u"@i<c|注音>@c1赤@c5影@r@o白\n@z@a1<i>斜</i><fr>正😀");
 check(t.size()==8,"token count");check(t[0].base==u"c"&&t[0].reading.value==u"注音"&&t[0].italic,"ruby+italic");check(t[1].color==0xffff0000&&t[2].shadow==0xff002142,"colors");check(t[3].noWrap&&!t[3].italic&&t[3].color==-1&&t[4].newline&&!t[5].noWrap,"style reset/line break");check(t[5].italic&&!t[6].italic,"tags");
 check(count(u"A😀e\u0301")==4&&prefix(u"A😀Z",2)==u"A😀","code point semantics");
 auto r=ruby(u"@p -１２,+３/よみ");check(r.x==-12&&r.y==3&&r.value==u"よみ"&&near(r.left(20,40,10),23),"ruby native signed offsets");check(near(ruby(u"@_あ").left(500,10,100,2),146),"fixed anchor");check(nativeLong(u"-999999999999",0)==INT32_MIN&&nativeLong(u"999999999999",0)==INT32_MAX,"native saturation");
 check(rubyVisible(1,3,7)==3&&rubyVisible(2,3,7)==5&&rubyVisible(3,3,7)==7&&rubyVisible(0,3,7)==0,"proportional reveal");
 auto measure=[](View s,float f,bool){return count(s)*f;};
 auto p=layout(parse(u"甲乙。　\n<丙丁|へいちょう>@o戊己"),20,10,8,3,measure);
 check(p.characters==8&&p.glyphs.size()==6,"trailing spaces count but not drawn");check(near(p.glyphs[2].x,20)&&near(p.glyphs[2].baseline,14.5)&&p.rightEdge>30,"hanging punctuation");check(near(p.glyphs[3].baseline,31)&&near(p.glyphs[4].x,20)&&near(p.glyphs[5].x,30),"no wrap");check(near(p.glyphs[3].rubyY,20.5)&&near(p.glyphs[3].rubyX,-1.25),"ruby layout");check(near(scroll(p,3,10,15),0)&&scroll(p,8,10,15)>0,"scroll follows visible tail");
 auto q=layout(parse(u"甲乙丙"),20,10,8,3,measure);check(near(q.glyphs[2].x,0)&&near(q.glyphs[2].baseline,31),"normal wrap");
 bool bad=false;try{parse(u"<A|@p12>");}catch(const std::runtime_error&){bad=true;}check(bad,"reject malformed ruby");
 check(woh_ios::warmVariant("img.mzp",0,0)=="img.mzp"&&woh_ios::warmVariant("img.mzp",1,12)=="img_01_12.mzp"&&woh_ios::warmVariant("img.mzp",100,0)=="img_100_00.mzp"&&woh_ios::warmVariant("../bad",1,1).empty()&&woh_ios::warmVariant("img.mzp",-1,1).empty(),"native image prefetch names");
 if(argc>1)reference(argv[1]);
 std::cout<<"Native text parser, UTF-16 reveal, Ruby placement, wrap and scroll checks passed\n";
}
