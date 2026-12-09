#pragma once
#include <string>
#include <cstdint>
namespace woh_ios {
inline bool extraResource(const std::string& s){if(s.empty()||s.size()>=128||s=="."||s=="..")return false;for(char c:s)if(!((c>='a'&&c<='z')||(c>='0'&&c<='9')||c=='_'||c=='.'||c=='-'))return false;return true;}
inline bool musicCrop(int x,int y,int w,int h){return (x==0||x==528)&&y>=0&&y<=936&&y%72==0&&w==528&&h==72;}
inline bool cropWithin(int x,int y,int w,int h,uint32_t width,uint32_t height){return x>=0&&y>=0&&w>0&&h>0&&uint64_t(x)+w<=width&&uint64_t(y)+h<=height;}
inline std::string extraPayload(uint64_t id,const std::string& action,int group=-1,int variant=-1){if(!id)return {};auto p=std::to_string(id)+" "+action;if(action=="back"||action=="stop"||action=="repeat")return p;if(action=="play")return group>=0&&group<56?p+" "+std::to_string(group):std::string();if(action=="focus"||action=="select"||action=="next"||action=="previous"||action=="variant"){if(group<0||group>=401)return {};p+=" "+std::to_string(group);if(action=="variant"){if(variant<0||variant>=37)return {};p+=" "+std::to_string(variant);}return p;}return {};}
}
