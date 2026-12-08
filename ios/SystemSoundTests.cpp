#include "SystemSound.h"
#include "HwRange.h"
#include "SettingsMath.h"
#include <cassert>
#include <cstring>
#include <iostream>
#include <vector>
using namespace woh_ios;
int main(int argc,char** argv){
 assert(systemSoundName(-1).empty()&&systemSoundName(7).empty());
 assert(systemSoundName(0)=="ssedecided.hw"&&systemSoundName(6)=="ssebookchoiced.hw");
 assert(selectionSound("save","page2")==SystemSound::TurnPage);
 assert(selectionSound("gallery","next")==SystemSound::TurnPage);
 assert(selectionSound("music","next")==SystemSound::Confirm);
 assert(selectionSound("archive","book2")==SystemSound::BookConfirm);
 assert(selectionSound("archive","row1")==SystemSound::BookChoose);
 assert(selectionSound("settings","back")==SystemSound::Cancel);
 assert(hoverSound("archive")==SystemSound::BookChoose);
 assert(hoverSound("save")==SystemSound::Choose);
 assert(configuredGain(1,100,30,false)==.3f&&configuredGain(1,100,100,true)==0);
 if(argc==2){std::ifstream f(argv[1],std::ios::binary);auto le=[](const unsigned char *p){return uint32_t(p[0])|(uint32_t(p[1])<<8)|(uint32_t(p[2])<<16)|(uint32_t(p[3])<<24);};unsigned char h[16];f.read((char*)h,16);assert(f&&memcmp(h,"HUNEXGGEFA10",12)==0&&le(h+12)==7);uint64_t base=16+7*128;for(int i=0;i<7;++i){unsigned char row[128];f.read((char*)row,128);assert(f&&memchr(row,0,96));std::string name((char*)row);for(char& c:name)if(c>='A'&&c<='Z')c+=32;assert(name==systemSoundName(i));HwRange r({argv[1],base+le(row+96),le(row+100)});char ogg[4];assert(r.read(ogg,1,4)==4&&memcmp(ogg,"OggS",4)==0);assert(r.seek(0,SEEK_END)&&r.read(ogg,1,4)==0);assert(!r.seek(1,SEEK_END));}std::cout<<"7 real HW ranges checked\n";}
 std::cout<<"System sound routing and independent gain passed\n";
}
