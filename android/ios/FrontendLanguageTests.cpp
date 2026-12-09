#include "FrontendLanguage.h"
#include "../runtime/language_assets.h"
#include "SettingsMath.h"
#include <cassert>
#include <iostream>
int main(){using namespace woh_ios;assert(defaultLanguageIndex==0);for(int i=0;i<4;++i){assert(frontendLanguageIndex(frontendLanguages[i])==i);assert(normalizedLanguageIndex(i)==i);assert(mahoyo::language::suffix(std::string(frontendLanguages[i]))==frontendSuffixes[i]);assert(languageCycle(i,4)==i);assert(languageCycle(languageCycle(i,1),-1)==i);}for(long long i:{-999LL,-1LL,4LL,999LL,9223372036854775807LL})assert(normalizedLanguageIndex(i)==0);assert(frontendLanguageIndex("ko")==-1&&frontendLanguageIndex("")==-1);std::cout<<"frontend language preference, four locale/suffix mappings and cycles passed\n";}
