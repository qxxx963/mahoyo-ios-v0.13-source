#include "SteamMetadata.h"
namespace woh_ios::steam {
static void check(bool x){if(!x)throw std::runtime_error("Invalid original Steam menu CSV");}
Messages parseMessages(const Bytes& csv){size_t at=0;if(csv.size()>=3&&csv[0]==0xef&&csv[1]==0xbb&&csv[2]==0xbf)at=3;Messages result;std::vector<std::string> fields;std::string field;bool in=false,after=false;
 auto push=[&]{fields.push_back(field);field.clear();after=false;};auto record=[&]{push();if(fields.size()==1&&fields[0].empty()){fields.clear();return;}check(fields.size()==5&&fields[0].rfind("SYSMES_",0)==0);auto key=fields[0];check(result.emplace(key,std::move(fields)).second);fields.clear();};
 for(;at<csv.size();++at){char c=char(csv[at]);if(in){if(c=='\"'){if(at+1<csv.size()&&csv[at+1]=='\"'){field+='\"';++at;}else{in=false;after=true;}}else field+=c;check(field.size()<=16384);continue;}if(c==','){push();continue;}if(c=='\r'||c=='\n'){if(c=='\r'&&at+1<csv.size()&&csv[at+1]=='\n')++at;record();continue;}check(!after);if(c=='\"'){check(field.empty());in=true;}else field+=c;check(field.size()<=16384);}check(!in);if(!field.empty()||!fields.empty()||after)record();check(result.size()==375);return result;}
}
