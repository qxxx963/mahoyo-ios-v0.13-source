#include "CaptureFrame.h"
#include <cassert>
#include <iostream>
#include <map>
#include <string>
using namespace woh_ios::capture_frame;
int main(){for(int flags=0;flags<32;++flags)assert(allowed(flags&1,flags&2,flags&4,flags&8,flags&16)==(flags==13));std::map<std::string_view,std::string> before,after;for(auto k:identityFields)before[k]="value";after=before;auto equal=[&](){for(auto k:identityFields)if(before.at(k)!=after.at(k))return false;return true;};after["notice"]="Paused";after["version"]="2";assert(equal());for(auto k:identityFields){after[k]="changed";assert(!equal());after[k]=before[k];assert(equal());}assert(identityFields.size()==18);std::cout<<"PASS: 32 capture eligibility combinations, 18 visual/execution identity fields, nonvisual updates ignored\n";}
