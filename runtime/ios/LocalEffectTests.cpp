#include "LocalWave.h"
#include "NoiseTimeline.h"
#include <fstream>
#include <iostream>
#include <sstream>
#include <map>
#include <string>
#include <cstdlib>
using namespace woh_ios;
static void check(bool b,const std::string &message){if(!b){std::cerr<<message<<'\n';std::exit(1);}}
static bool near(float a,float b){return std::abs(a-b)<=0.00005f*std::max(1.f,std::abs(b));}
int main(int argc,char **argv){
 check(argc==2,"expected Java reference CSV path");std::ifstream input(argv[1]);check(bool(input),"fixture missing");
 const Quad basis={Vertex{-.8f,.7f,.1f,.2f},Vertex{-.9f,-.6f,.1f,.9f},Vertex{.6f,.8f,.9f,.2f},Vertex{.5f,-.5f,.9f,.9f}};
 std::map<int,std::vector<Vertex>> meshes;std::map<int,NoiseTimeline> clocks;size_t wave=0,mesh=0,noise=0;std::string line;
 while(std::getline(input,line)){for(char &c:line)if(c==',')c=' ';std::istringstream in(line);char kind;in>>kind;
 if(kind=='W'){int p,h;uint64_t t;float y,x,z;in>>p>>t>>y>>h>>x>>z;check(bool(in),"bad W fixture");local_wave::Spec s(p,.73f,uint32_t(t));auto d=local_wave::delta(s,y);check(s.cellHeight()==h&&near(d[0],x)&&near(d[1],z),"wave mismatch: "+line);++wave;}
 else if(kind=='M'){int p,i;float x,y,u,v;in>>p>>i>>x>>y>>u>>v;check(bool(in),"bad M fixture");if(!meshes.count(p))meshes[p]=local_wave::mesh(640,271,{p,.65f,137},basis);const auto &m=meshes[p];check(i>=0&&size_t(i)<m.size(),"mesh count mismatch");const auto &a=m[i];check(near(a.x,x)&&near(a.y,y)&&near(a.u,u)&&near(a.v,v),"mesh mismatch: "+line);++mesh;}
 else if(kind=='N'){int p,q;uint64_t t,n;in>>p>>t>>n>>q;check(bool(in),"bad N fixture");auto &clock=clocks[p];clock.sample(1,p,t);check(clock.serial==n&&clock.orientation==q,"noise mismatch: "+line);++noise;}
 else check(false,"invalid fixture kind");}
 check(wave==736&&mesh>100&&noise==57,"incomplete fixture");check(near(local_wave::rootOpacity(.5),127.f/255.f),"native alpha quantization");
 bool rejected=false;try{local_wave::Spec(9,1,0);}catch(const std::runtime_error &){rejected=true;}check(rejected,"global preset incorrectly accepted");
 rejected=false;try{local_wave::cells(16384,16384,{31,1,0});}catch(const std::runtime_error &){rejected=true;}check(rejected,"unbounded mesh accepted");
 rejected=false;try{clocks[50].sample(2,50,4294967401ULL);}catch(const std::runtime_error &){rejected=true;}check(rejected,"noise token config change accepted");
 std::cout<<wave<<" wave offsets, "<<mesh<<" mesh vertices, "<<noise<<" noise clock states match Android Java reference\n";
}
