#include "ArchiveShelf.h"
#include "PCMenuLayout.h"
#include <cassert>
#include <set>
#include <iostream>
using namespace woh_ios;
int main(){
 std::set<int> order,books;for(int g:archiveDrawOrder)assert(archiveGroupValid(g)&&order.insert(g).second);
 for(int g=0;g<20;++g){auto b=archiveBooks[g];assert(books.insert(b.number).second);assert(!archiveBookAsset(g).empty());assert(pcMenuCropFits(archiveBookRect(g),1920,1080));for(bool neighbor:{false,true})assert(pcMenuCropFits(archiveBookHit(g,neighbor),1920,1080));for(int s=0;s<4;++s){auto r=archiveBookCrop(g,s);assert(pcMenuCropFits(r,4*b.w,b.h));assert(r.w==b.cropW&&r.h==b.cropH);if(s)assert(r.x-archiveBookCrop(g,s-1).x==b.stride);}}
 assert(books.size()==20&&order.size()==20&&books.count(2)==0);assert(archiveBookAsset(-1).empty()&&archiveBookAsset(20).empty());assert(!archiveBookRect(-1).contains(0,0));assert(archiveBookState(false,true,true)==3&&archiveBookState(true,true,false)==2&&archiveBookState(true,false,true)==1&&archiveBookState(true,false,false)==0);
 assert(archiveBookRect(0).x==96&&archiveBookRect(0).y==110&&archiveBookRect(19).x==1624);assert(archiveBookHit(0,true).w==297&&archiveBookHit(0,false).w==366);assert(archiveDrawOrder.front()==19&&archiveDrawOrder.back()==4);
 std::set<int> gaps;for(auto g:archiveGaps){assert(gaps.insert(g.number).second&&g.group>=0&&g.group<19);assert(pcMenuCropFits({double(g.x),double(g.y),double(g.w),double(g.h)},1920,1080));}assert(gaps.size()==18&&gaps.count(10)==0);
 for(int g:{0,9}){assert(pcMenuCropFits(archiveWindowRect(g),1920,1080));assert(pcMenuCropFits(archiveWindowPreview(g),1920,1080));assert(pcMenuCropFits(archiveHeaderRect(g),1920,1080));for(bool back:{false,true})assert(pcMenuCropFits(archiveReadRect(g,back),1920,1080));for(int row=0;row<4;++row){auto r=archiveChapterRect(row,g);assert(pcMenuCropFits(r,1920,1080));for(auto child:{archiveChapterText(r),archiveUnreadRect(r)})assert(child.x>=r.x&&child.y>=r.y&&child.x+child.w<=r.x+r.w&&child.y+child.h<=r.y+r.h);if(row)assert(r.y>=archiveChapterRect(row-1,g).y+archiveChapterRect(row-1,g).h);}
 for(int count=0;count<=73;++count){int pages=archivePages(count);assert(pages==std::max(1,count-3));assert(archiveClampPage(count,-1)==0&&archiveClampPage(count,100)==pages-1);auto track=archiveScrollTrack(g);assert(archiveScrollAt(count,g,track.y-10)==0&&archiveScrollAt(count,g,track.y+track.h+10)==pages-1);for(int page=0;page<pages;++page){auto slider=archiveSliderRect(page,count,g);assert(slider.y>=track.y-1e-6&&slider.y+slider.h<=track.y+track.h+1e-6);assert(archiveScrollAt(count,g,track.y+(page+.5)*track.h/pages)==page);}}}
 for(bool p:{false,true}){assert(pcMenuCropFits(archiveBackCrop(p),1168,104));assert(pcMenuCropFits(archiveSelectionCrop(p),800,160));assert(pcMenuCropFits(archiveSliderCrop(p),128,56));for(bool en:{false,true})assert(pcMenuCropFits(archiveActionCrop(en,p),688,88));}
 int extent=0;for(int i=0;i<9;++i)extent=archiveVisibleExtent(extent,i,i==0||i==8);assert(extent==9&&archivePages(extent)==6);
 std::cout<<"20 Switch-derived book positions; 80 true-stride crop bounds; dynamic hit widths; 18 gap patches; upper/lower chapter panels; 148 scroll counts and every row-scroll position passed\n";
}
