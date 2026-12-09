#pragma once
#include <cstddef>
#include <string>
#include <cstdio>
#include <vector>
namespace woh_ios {
inline constexpr size_t warmMaxImages=16;
inline constexpr size_t warmCacheBudgetBytes=64u*1024u*1024u;
inline constexpr size_t warmMaxImageBytes=48u*1024u*1024u;
inline bool validWarmName(const std::string&s){return !s.empty()&&s.size()<=4096&&s!="."&&s!=".."&&s.find_first_of("/\\:")==std::string::npos&&s.find('\0')==std::string::npos;}
// Native image-hint naming follows Android PreparedImages.variant. Range hints are
// only expanded for very small bounded ranges: a single native range can contain thousands of images.
inline std::string warmVariant(const std::string&base,int x,int y){if(!validWarmName(base)||x<0||y<0||x>9999||y>9999)return {};if(x==0&&y==0)return base;auto dot=base.rfind('.');if(dot==std::string::npos)dot=base.size();char buf[32];std::snprintf(buf,sizeof(buf),"_%02d_%02d",x,y);return base.substr(0,dot)+buf+base.substr(dot);}
inline std::vector<std::string> warmSmallRange(const std::string&base,int xmin,int ymin,int xmax,int ymax){
 if(!validWarmName(base)||xmin<0||ymin<0||xmax>9999||ymax>9999||xmin>xmax||ymin>ymax||(xmax-xmin+1)*(ymax-ymin+1)>int(warmMaxImages))return {};
 std::vector<std::string> names;for(int x=xmin;x<=xmax;++x)for(int y=ymin;y<=ymax;++y)names.push_back(warmVariant(base,x,y));return names;
}
}
