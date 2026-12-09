#include "SteamPe.h"
#include "RawAssets.h"
#include "SteamMetadata.h"
#include <iostream>
using namespace woh_ios::steam;
int main(int argc,char**argv){try{Pe p{std::filesystem::path(argv[1])};auto m=parseMessages(unpack(p.resource("TEXT",5)));for(auto& [k,v]:m){{for(auto& x:v)std::cout<<x<<" | ";std::cout<<'\n';}}}catch(const std::exception&e){std::cerr<<e.what()<<'\n';return 1;}}
