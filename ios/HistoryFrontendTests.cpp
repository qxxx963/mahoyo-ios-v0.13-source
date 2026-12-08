#include "HistoryFrontend.h"
#include "WikFrontend.h"
#include <cmath>
#include <cstdlib>
#include <iostream>
using namespace woh_ios;
static void check(bool b,const char* msg){if(!b){std::cerr<<msg<<'\n';std::exit(1);}}
int main(){
 check(pcHistoryFadeMs==500.,"PC backlog duration");
 for(int ms=0;ms<=500;++ms){double a=pcHistoryVisibility(ms,false),b=pcHistoryVisibility(ms,true);check(std::abs(a+b-1.)<1e-12,"complementary history fades");}
 check(pcHistoryVisibility(250,false)==.5&&pcHistoryVisibility(250,true,.4)==.2,"halfway and interrupted exit");
 check(pcHistoryVisibility(-1,false)==0&&pcHistoryVisibility(501,false)==1&&pcHistoryVisibility(501,true)==0,"history endpoints");
 HistoryRow a{0,true,true,false,true,1,true,false,false},b{1,true,false,true,true,0,false,false,false};
 HistoryRow legacy{2,false,false,false,false,0,false,false,false};
 HistoryRow c{3,true,true,true,true,1,true,false,true};
 auto g=historyGroups({a,b,legacy,c},true);
 check(g.size()==3,"group boundaries");check(g[0].start==0&&g[0].count==2&&g[0].playable&&g[0].rewindable,"complete group");
 check(!g[1].playable&&!g[1].rewindable,"legacy");check(!g[2].playable&&g[2].hasVoice&&g[2].rewindable,"missing voice");
 check(historyPayload("123",g[0])=="123 0 2","payload");check(historyPayload("123 x",g[0]).empty(),"bad token");
 b.index=4;check(!historyGroups({a,b},true)[0].playable,"noncontiguous");b.index=1;b.eligible=2;b.anyVoice=true;check(!historyGroups({a,b},true)[0].playable,"multi voice");
 b.eligible=0;b.unsupportedVoice=true;check(!historyGroups({a,b},true)[0].playable,"unsupported voice");b.unsupportedVoice=false;
 check(!historyGroups({a,b},false)[0].playable,"revision missing");check(!historyGroups({a},true)[0].rewindable,"incomplete group");check(historyGroups({},true).empty(),"empty");
 check(std::abs(historyGain(80,50)-.4f)<1e-6f&&historyGain(-1,100)==0&&historyGain(200,100)==1,"gain");
 for(int i=0;i<14;++i){check(validWikImageName(wikImageName(i,true)),"mono image");check(validWikImageName(wikImageName(i,false)),"color image");}
 check(wikImageName(0,true)=="wik_sel00_mono.mzp"&&wikImageName(13,false)=="wik_sel13.mzp","exact WIK names");
 check(!validWikImageName("wik_sel14.mzp")&&!validWikImageName("../wik_sel00.mzp")&&!validWikImageName("wik_sel0.mzp")&&wikImageName(-1,true).empty(),"invalid WIK asset");
 check(wikPadding(14,wikColumns(false))==2&&wikPadding(14,wikColumns(true))==0,"WIK grid padding");
 std::cout<<"History group, payload, gain and WIK image/grid checks passed\n";
}
