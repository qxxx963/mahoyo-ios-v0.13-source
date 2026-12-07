#pragma once
#include "SteamPe.h"
#include <map>
namespace woh_ios::steam {
using Messages=std::map<std::string,std::vector<std::string>>;
using Tables=std::map<std::string,Bytes>;
Messages parseMessages(const Bytes& csv);
Tables generateTables(Pe&,const Bytes& archive,const Messages&);
}
