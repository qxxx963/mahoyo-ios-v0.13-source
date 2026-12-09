#include "ParticleGeometry.h"
#include <cmath>
#include <cstdlib>
#include <iostream>
using namespace woh_ios;
static void check(bool value){if(!value){std::cerr<<"particle geometry regression\n";std::exit(1);}}
static void close(float a,float b){check(std::abs(a-b)<1e-6f);}
int main(){
 std::array<float,8> p{{0,0,0,20,30,0,30,20}};
 auto q=particleQuad(p,{{10,20,30,40}},100,200);
 close(q[0].x,-1);close(q[0].y,1);close(q[0].u,.1f);close(q[0].v,.1f);
 close(q[1].x,-1);close(q[1].y,1-20.f/540.f);close(q[1].u,.1f);close(q[1].v,.3f);
 close(q[2].x,30.f/960.f-1);close(q[2].u,.4f);close(q[2].v,.1f);
 bool rejected=false;try{particleQuad(p,{{90,0,20,10}},100,100);}catch(...){rejected=true;}check(rejected);
 rejected=false;auto bad=p;bad[0]=NAN;try{particleQuad(bad,{{0,0,1,1}},100,100);}catch(...){rejected=true;}check(rejected);
 std::cout<<"particle quad mapping passed\n";
}
