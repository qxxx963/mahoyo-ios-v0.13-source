#pragma once
#include <cstdint>
#include <string>
#include <string_view>
#include <stdexcept>
#include "NativeText.h"
namespace woh_ios::chengkong {
inline constexpr size_t maxBytes=16u*1024u*1024u;
inline constexpr size_t steamRows=24134;
// A decoded CTD is indexed by physical LF-delimited records. Do not trim
// blank rows, caret controls, ruby markup or spaces, nor remap characters.
inline size_t validate(std::string_view s){
 if(s.empty()||s.size()>maxBytes)throw std::runtime_error("Invalid text size");
 if(s.substr(0,3)=="\xef\xbb\xbf")throw std::runtime_error("UTF-8 BOM is not supported");
 size_t rows=0,rowBytes=0;
 for(size_t i=0;i<s.size();){auto b=static_cast<unsigned char>(s[i]);
  if(b=='\r'){if(i+1>=s.size()||s[i+1]!='\n')throw std::runtime_error("Bare CR in text");++i;continue;}
  if(b=='\n'){++rows;rowBytes=0;++i;continue;}
  unsigned n=1;uint32_t cp=b,min=0;
  if(b>=0x80){if(b>=0xc2&&b<=0xdf){n=2;cp=b&31;min=0x80;}else if(b>=0xe0&&b<=0xef){n=3;cp=b&15;min=0x800;}else if(b>=0xf0&&b<=0xf4){n=4;cp=b&7;min=0x10000;}else throw std::runtime_error("Invalid UTF-8 lead");
   if(n>s.size()-i)throw std::runtime_error("Truncated UTF-8");for(unsigned j=1;j<n;++j){auto c=static_cast<unsigned char>(s[i+j]);if((c&0xc0)!=0x80)throw std::runtime_error("Invalid UTF-8 continuation");cp=(cp<<6)|(c&63);}if(cp<min||cp>0x10ffff||(cp>=0xd800&&cp<=0xdfff))throw std::runtime_error("Invalid UTF-8 scalar");}
  if(cp<32&&cp!='\t')throw std::runtime_error("Invalid text control byte");
  if((rowBytes+=n)>64*1024)throw std::runtime_error("Text row too large");i+=n;
 }
 if(s.back()!='\n')++rows;
 return rows;
}
// Runtime strips CR and normalizes caret to newline when it loads the bank.
// Validate the same token grammar before replacing the bank, without modifying
// any UTF-8 bytes on disk. UTF-8 was checked by validate() before this pass.
inline void verifyDisplayRows(std::string_view text){
 validate(text);woh_ios::text::String row;size_t line=1;
 auto check=[&](){try{(void)woh_ios::text::parse(row);}catch(const std::exception& e){throw std::runtime_error("CTD row "+std::to_string(line)+": "+e.what());}row.clear();++line;};
 for(size_t i=0;i<text.size();){uint8_t b=uint8_t(text[i++]);if(b=='\r')continue;if(b=='\n'){check();continue;}uint32_t cp=b;
  if(b>=0x80){int n=b<0xe0?1:b<0xf0?2:3;cp=b&(n==1?31:n==2?15:7);while(n--)cp=(cp<<6)|(uint8_t(text[i++])&63);}
  if(cp=='^')cp='\n';if(cp<=0xffff)row.push_back(char16_t(cp));else{cp-=0x10000;row.push_back(char16_t(0xd800+(cp>>10)));row.push_back(char16_t(0xdc00+(cp&1023)));}
 }
 if(text.back()!='\n')check();
}
inline void verify(std::string_view official,std::string_view translated){
 if(validate(official)!=steamRows||validate(translated)!=steamRows)throw std::runtime_error("Steam 1.1 CTD row count mismatch (expected 24134)");
 verifyDisplayRows(translated);
}
}
