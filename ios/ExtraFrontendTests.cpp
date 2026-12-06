#include "ExtraFrontend.h"
#include <cstdlib>
#define CHECK(expr) do { if(!(expr)){std::cerr<<"Failed: "<<#expr<<"\n";std::exit(1);} } while(0)
#include <iostream>
using namespace woh_ios;
int main(){CHECK(extraResource("music_ja.cbg"));for(auto s:{"../abc","A.cbg","a/b","a\\b",".","..",""})CHECK(!extraResource(s));CHECK(!extraResource(std::string(128,'a')));for(int x:{0,528})for(int y=0;y<=936;y+=72){CHECK(musicCrop(x,y,528,72));CHECK(cropWithin(x,y,528,72,1056,1008));}CHECK(!musicCrop(1,0,528,72));CHECK(!musicCrop(0,1,528,72));CHECK(!cropWithin(528,936,528,72,1055,1008));CHECK(!cropWithin(-1,0,1,1,100,100));CHECK(extraPayload(5,"variant",419,36)=="5 variant 419 36");CHECK(extraPayload(5,"next",2)=="5 next 2");CHECK(extraPayload(5,"play",55)=="5 play 55");CHECK(extraPayload(5,"stop")=="5 stop");CHECK(extraPayload(0,"back").empty());CHECK(extraPayload(5,"play",56).empty());CHECK(extraPayload(5,"variant",1,37).empty());CHECK(extraPayload(5,"unknown").empty());std::cout<<"Extra resource, 28 atlas crops and command boundary tests passed\n";}
