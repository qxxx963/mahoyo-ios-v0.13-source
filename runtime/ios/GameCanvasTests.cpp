#include "GameCanvas.h"
#include <cassert>
#include <cmath>
#include <iostream>
int main(){for(auto p:{woh_ios::CanvasRect{0,0,1792,828},{0,0,1920,1080},{0,0,1024,768},{0,0,768,1024},{0,0,2556,1179}}){auto r=woh_ios::gameCanvas(p.w,p.h);assert(std::abs(2*r.x+r.w-p.w)<1e-8);assert(std::abs(2*r.y+r.h-p.h)<1e-8);assert(std::abs(r.w/r.h-16./9)<1e-8);assert(std::abs(woh_ios::designX(r,p.w/2)-960)<1e-8);assert(std::abs(woh_ios::designY(r,p.h/2)-540)<1e-8);assert(r.contains(p.w/2,p.h/2));assert(!r.contains(r.x+r.w,r.y));}assert(!woh_ios::gameCanvas(0,0).contains(0,0));std::cout<<"Centered canvas, aspect fit and touch mapping passed\n";}
