#include "WindowGeometry.h"
#include "WindowRenderMath.h"
#include <fstream>
#include <iostream>
#include <sstream>
#include <vector>
#include <string>
#include <cstdlib>
using namespace woh_ios;
static void check(bool b,const std::string& m){if(!b){std::cerr<<m<<'\n';std::exit(1);}}
static bool near(float a,float b){return std::abs(a-b)<.00004f;}
int main(int argc,char**argv){
 check(argc==2,"Expected WindowReference.csv");std::ifstream f(argv[1]);check(bool(f),"Missing fixture");std::vector<WindowSpec> specs;int g=0,p=0,o=0,b=0,n=0;std::string line;
 while(std::getline(f,line)){for(char &c:line)if(c==',')c=' ';std::istringstream in(line);char type;in>>type;
  if(type=='G'){int id,x,y,w,h,soft,mode,atlas,color,count;float center[4];in>>id>>x>>y>>w>>h>>soft>>mode>>atlas>>color>>count;for(float& v:center)in>>v;check(bool(in)&&id==g,"Invalid G fixture");specs.emplace_back(x,y,w,h,soft,mode);auto& s=specs.back();check(s.atlas==atlas&&s.color()==uint32_t(color)&&s.patches().count==count,line);auto c=s.center();for(int i=0;i<4;i++)check(near(c[i],center[i]),line);++g;}
  else if(type=='P'){int id,pass,index;float coords[8];in>>id>>pass>>index;for(float& v:coords)in>>v;check(bool(in)&&id>=0&&size_t(id)<specs.size()&&(pass==0||pass==1),line);auto patches=specs[id].patches(pass==1);check(index>=0&&index<patches.count,line);auto &r=patches.items[index];for(int i=0;i<4;i++)check(near(r.dst[i],coords[i])&&near(r.src[i],coords[4+i]),line);++p;}
  else if(type=='O'){float a,ref;in>>a>>ref;check(bool(in)&&near(groupOpacity(a),ref),line);++o;}
  else if(type=='F'){int family,a;float d,s,sa,ref;in>>family>>a>>d>>s>>sa>>ref;check(bool(in)&&near(final28(d,s,sa,a/255.f,family),ref),line);++b;}
  else if(type=='N'){int x,m;float a,n0,n2,r,alpha;in>>x>>m>>a>>n0>>n2>>r>>alpha;check(bool(in)&&near(noise85Channel(m,n0,n2,x),r)&&near(std::min(a,noise85Stripe(x)),alpha),line);++n;}
  else check(false,line);
 }
 check(g==72&&p>700&&o==513&&b==2048&&n==3024,"Incomplete fixtures");
 check(near(windowWeight(.5f,.25f,1.f,.5f),64.f/255.f),"child weight quantization");
 check(near(windowChild(.2f,.8f,0.f,1.f,1.f,1.f,0,0),.2f),"transparent parent should retain RGB");
 check(near(windowChild(.2f,.8f,1.f,1.f,1.f,1.f,0,0),.8f),"opaque child replacement");
 check(near(windowChild(.2f,.5f,1.f,0.f,1.f,.5f,17,1),dodge17(.2f,.5f,.5f)),"native flag1 bypass");
 check(supportedWindowChild(17,1)&&supportedWindowChild(5,1)&&!supportedWindowChild(5,0)&&!supportedWindowChild(28,0)&&!supportedWindowChild(7,1),"unsupported child flags");
 bool rejected=false;try{WindowSpec bad(0,0,4096,100,0,0);}catch(const std::runtime_error&){rejected=true;}check(rejected,"invalid extent accepted");
 std::cout<<g<<" window specs, "<<p<<" edge patches, "<<o<<" opacity samples, "<<b<<" Blend28 and "<<n<<" Noise85 samples match original Java\n";
}
