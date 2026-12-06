#pragma once
#include <string>
namespace woh_ios {
inline std::string wikImageName(int ordinal,bool mono){
    if(ordinal<0||ordinal>=14)return {};
    return std::string("wik_sel")+(ordinal<10?"0":"")+std::to_string(ordinal)+(mono?"_mono.mzp":".mzp");
}
inline bool validWikImageName(const std::string& name){
    for(int i=0;i<14;++i)if(name==wikImageName(i,false)||name==wikImageName(i,true))return true;
    return false;
}
inline int wikColumns(bool tablet){return tablet?7:4;}
inline int wikPadding(int count,int columns){return count>0&&columns>0?(columns-count%columns)%columns:0;}
}
