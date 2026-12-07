#include "ArchiveShelf.h"
#include "PCMenuLayout.h"
#include <cassert>
#include <set>
#include <iostream>
using namespace woh_ios;
int main(){
 std::set<int> order,books;for(int g:archiveDrawOrder)assert(archiveGroupValid(g)&&order.insert(g).second);
 for(int g=0;g<20;++g){auto b=archiveBooks[g];assert(books.insert(b.number).second);assert(archiveBookAsset(g).size()>0);auto r=archiveBookRect(g),hit=archiveBookHit(g);assert(pcMenuCropFits(r,1920,1080));assert(pcMenuCropFits(hit,1920,1080));for(int s=0;s<4;++s)assert(pcMenuCropFits(archiveBookCrop(g,s),4*b.w,b.h));for(int j=0;j<g;++j){auto q=archiveBookHit(j);assert(hit.x>=q.x+q.w||q.x>=hit.x+hit.w||hit.y>=q.y+q.h||q.y>=hit.y+hit.h);}}
 assert(books.size()==20&&order.size()==20&&books.count(2)==0);assert(archiveBookAsset(-1).empty()&&archiveBookAsset(20).empty());assert(!archiveBookRect(-1).contains(0,0));assert(archiveBookState(false,true,true)==3&&archiveBookState(true,true,false)==2&&archiveBookState(true,false,true)==1&&archiveBookState(true,false,false)==0);
 for(int i=0;i<archiveGroupPageSize;++i)assert(pcMenuCropFits(archiveChapterRect(i),1920,1080));assert(pcMenuCropFits(archiveWindowRect(),1920,1080));assert(pcMenuCropFits(archiveWindowPreview(),1920,1080));for(bool p:{false,true}){assert(pcMenuCropFits(archiveBackCrop(p),1168,104));for(bool en:{false,true})assert(pcMenuCropFits(archiveActionCrop(en,p),688,88));}
 std::cout<<"20 unique book groups; 80 state crops; nonoverlapping spine hits; chapter window and back bounds passed\n";
}
