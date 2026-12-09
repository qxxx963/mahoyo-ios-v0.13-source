#pragma once
// Port of Android TextOverlay.NativeTextToken, RubyReading and Paragraph.
// UTF-16 input matches Java String; reveal indices count Unicode code points.
#include <algorithm>
#include <cstdint>
#include <limits>
#include <string>
#include <string_view>
#include <vector>
#include <utility>
#include <stdexcept>
#include <cmath>
namespace woh_ios::text {
using String=std::u16string; using View=std::u16string_view;
inline size_t next(View s,size_t i){return i+((s[i]>=0xd800&&s[i]<=0xdbff&&i+1<s.size()&&s[i+1]>=0xdc00&&s[i+1]<=0xdfff)?2:1);}
inline int count(View s){int n=0;for(size_t i=0;i<s.size();i=next(s,i))++n;return n;}
inline View prefix(View s,int n){size_t i=0;for(;i<s.size()&&n>0;--n)i=next(s,i);return s.substr(0,i);}
inline int rubyVisible(int visible,int base,int reading){if(visible<=0||base<=0||reading<=0)return 0;if(visible>=base)return reading;return int((int64_t(visible)*reading+base-1)/base);}
// A completed prefix is opaque; at most one following Unicode scalar fades.
// Ruby retains the existing proportional count rule, including when a base fades.
struct RevealSlice{int solid=0,partial=0,rubySolid=0,rubyPartial=0;float partialAlpha=0;};
inline RevealSlice revealSlice(int visible,int start,int base,int reading,int alpha8){
 RevealSlice s;if(base<=0||start<0)return s;
 const int64_t delta=int64_t(visible)-start;
 s.solid=int(std::clamp<int64_t>(delta,0,base));
 s.partial=(delta>=0&&delta<base&&alpha8>0)?1:0;
 s.partialAlpha=s.partial?std::clamp(alpha8,0,255)/255.f:0;
 s.rubySolid=rubyVisible(s.solid,base,reading);
 s.rubyPartial=rubyVisible(s.solid+s.partial,base,reading)-s.rubySolid;
 return s;
}
inline View scalarSlice(View s,int from,int n){auto begin=prefix(s,from).size();return prefix(s.substr(begin),n);}
inline bool starts(View s,size_t i,View q){return i<=s.size()&&s.substr(i,q.size())==q;}
inline int nativeLong(View s,size_t i){while(i<s.size()&&View(u" \t\n\r\f\v").find(s[i])!=View::npos)++i;bool neg=i<s.size()&&s[i]==u'-';if(i<s.size()&&(neg||s[i]==u'+'))++i;int64_t value=0,limit=neg?2147483648LL:2147483647LL;for(;i<s.size();++i){char16_t c=s[i];int d=c>=u'0'&&c<=u'9'?c-u'0':c>=u'０'&&c<=u'９'?c-u'０':-1;if(d<0)break;if(value>(limit-d)/10)return neg?INT32_MIN:INT32_MAX;value=value*10+d;}return int(neg?-value:value);}
struct Ruby{String value;int x=0,y=0;bool fixed=false;float left(float bx,float bw,float rw,float scale=1)const{return fixed?73*scale:bx+(bw-rw)/2+x*scale;}};
inline Ruby ruby(View s){if(starts(s,0,u"@_"))return {String(s.substr(2)),0,0,true};if(!starts(s,0,u"@p"))return {String(s)};auto slash=s.find(u'/'),comma=s.find(u',');if(slash==View::npos)throw std::runtime_error("Native ruby @p requires '/'");return {String(s.substr(slash+1)),nativeLong(s,2),comma==View::npos?0:nativeLong(s,comma+1),false};}
struct Token{String base;Ruby reading;bool newline=false,noWrap=false,italic=false;int64_t color=-1;uint32_t shadow=0xff000000;};
inline std::vector<Token> parse(View s,bool initialItalic=false){std::vector<Token> out;bool nowrap=false,italic=initialItalic;int64_t color=-1;uint32_t shadow=0xff000000;
 for(size_t i=0;i<s.size();){char16_t c=s[i];if(c==u'\n'){out.push_back({{}, {},true,false,italic,color,shadow});nowrap=false;++i;continue;}
  if(starts(s,i,u"@o")){nowrap=true;i+=2;continue;}if(starts(s,i,u"@i")){italic=true;i+=2;continue;}if(starts(s,i,u"@r")){italic=false;color=-1;shadow=0xff000000;i+=2;continue;}if(starts(s,i,u"@z")){i+=2;continue;}
  if(i+2<s.size()&&starts(s,i,u"@a")&&(s[i+2]==u'1'||s[i+2]==u'2')){i+=3;continue;}
  if(i+2<s.size()&&starts(s,i,u"@c")&&s[i+2]>=u'0'&&s[i+2]<=u'9'){int v=s[i+2]-u'0';if(v<=4)color=v==0?0xffffffff:v==1?0xffff0000:0xff646464;if(v==0||v>=5)shadow=v==5?0xff002142:v==6?0xffff0000:0xff000000;i+=3;continue;}
  size_t close=c==u'<'?s.find(u'>',i):View::npos,split=close!=View::npos?s.find(u'|',i):View::npos;String base;Ruby r;
  if(split!=View::npos&&split<close){base=String(s.substr(i+1,split-i-1));r=ruby(s.substr(split+1,close-split-1));i=close+1;if(base.find(u'\n')!=String::npos)throw std::runtime_error("Unsupported native ruby base newline");for(size_t p=base.find(u"@o");p!=String::npos;p=base.find(u"@o",p)){base.erase(p,2);nowrap=true;}}
  else{if(close!=View::npos){String tag(s.substr(i+1,close-i-1));for(auto& t:tag)if(t>=u'A'&&t<=u'Z')t+=32;if(starts(tag,0,u"/i")){italic=false;i=close+1;continue;}if(starts(tag,0,u"i")){italic=true;i=close+1;continue;}if(starts(tag,0,u"fr")){italic=false;color=-1;shadow=0xff000000;i=close+1;continue;}}size_t end=next(s,i);base=String(s.substr(i,end-i));i=end;}
  out.push_back({std::move(base),std::move(r),false,nowrap,italic,color,shadow});
 }return out;}
inline bool spacing(const Token&t){if(t.base.empty()||!t.reading.value.empty())return false;for(char16_t c:t.base){if(!(c>=9&&c<=13)&&!(c>=0x1c&&c<=0x20)&&c!=0xa0&&c!=0x1680&&!(c>=0x2000&&c<=0x200a)&&c!=0x2028&&c!=0x2029&&c!=0x202f&&c!=0x205f&&c!=0x3000)return false;}return true;}
inline bool lineEndAfter(const std::vector<Token>&t,size_t i){size_t j=i+1;while(j<t.size()&&!t[j].newline&&(t[j].base.empty()||spacing(t[j])))++j;return j==t.size()||t[j].newline;}
inline bool hanging(const std::vector<Token>&t,size_t i){const auto& a=t[i];return a.reading.value.empty()&&count(a.base)==1&&View(u".,。、，．!?！？:;：；」』\"'”’)]}）］｝〉》】〕〗〙〛…‥").find(a.base)!=View::npos&&lineEndAfter(t,i);}
struct Glyph{Token token;int start=0,characters=0;float x=0,baseline=0,width=0,rubyX=0,rubyY=0;};
struct Layout{std::vector<Glyph> glyphs;int characters=0;float rightEdge=0,rubyTop=0,leftEdge=0;};
// Switch Witch kinsoku lists: conservative one-cell overhang, not a full PC line-break implementation.
inline bool noLineStart(const Token&t){return t.reading.value.empty()&&count(t.base)==1&&View(u".,-!?:;！？．，。、：；」』）】》”’ー～ぁぃぅぇぉっゃゅょゎァィゥェォッャュョヮヵヶ々").find(t.base)!=View::npos;}
inline bool noLineEnd(const Token&t){return t.reading.value.empty()&&count(t.base)==1&&View(u"・「『（【“‘").find(t.base)!=View::npos;}
// Measure must return the width of the complete token with the requested face and size.
// All glyph positions are derived from the complete text, never the visible prefix.
template<class Measure> Layout layout(std::vector<Token> tokens,float width,float font,float ascent,float rubyAscent,Measure measure){Layout p;p.rightEdge=width;p.rubyTop=0;float x=0,y=ascent+font*.65f;
 const float pad=std::max(1.f,font*.065f)/2+1;
 for(size_t i=0;i<tokens.size();++i){auto&t=tokens[i];if(t.newline){x=0;y+=font*1.65f;continue;}int n=count(t.base);if(!n)continue; // zero-width ruby bases cannot stop a later reveal
  if(spacing(t)&&lineEndAfter(tokens,i)){p.characters+=n;continue;}
  float w=measure(t.base,font,t.italic),rw=measure(t.reading.value,font*.45f,t.italic);
  bool hang=x>0&&x<=width+.01f&&(hanging(tokens,i)||noLineStart(t));
  // Keep an opening mark with the next glyph if both fit on a fresh line. Explicit @o wins.
  bool openWrap=false;if(!t.noWrap&&noLineEnd(t)&&i+1<tokens.size()&&!tokens[i+1].newline&&!tokens[i+1].noWrap){const auto& next=tokens[i+1];float pair=w+measure(next.base,font,next.italic);openWrap=pair<=width+.01f&&x+pair>width+.01f;}
  if(!t.noWrap&&x>0&&((x+w>width&&!hang)||openWrap)){x=0;y+=font*1.65f;}
  float rx=t.reading.left(x,w,rw),ry=y-font*1.05f+t.reading.y;
  if(!t.reading.value.empty()){
   p.rubyTop=std::min(p.rubyTop,ry-rubyAscent-std::max(1.f,font*.45f*.065f)/2-1);
   p.leftEdge=std::min(p.leftEdge,rx-pad);p.rightEdge=std::max(p.rightEdge,rx+rw+pad);
  }
  if(x+w>width)p.rightEdge=std::max(p.rightEdge,x+w+pad);
  p.glyphs.push_back({std::move(t),p.characters,n,x,y,w,rx,ry});p.characters+=n;x+=w;
 }return p;}
// Clip overhang to the logical screen, not the nominal text column. Bad offsets cannot expand the viewport.
struct ClipBounds{float left,right,top;};
inline ClipBounds clipBounds(const Layout&p,float x,float y,float font,bool cursor,bool pageCursor=false){return {std::max(-x,p.leftEdge),std::min(1920.f-x,p.rightEdge+(cursor?font*.70f*(pageCursor?60.f/45.f:1.f):0)),std::max(-y,std::min(0.f,p.rubyTop-font*.2f))};}
inline float scroll(const Layout&p,int visible,float font,float height){float tail=0;for(const auto&g:p.glyphs)if(visible>g.start)tail=g.baseline-font*.2f+font*.25f;return std::max(0.f,tail-height);}
}
