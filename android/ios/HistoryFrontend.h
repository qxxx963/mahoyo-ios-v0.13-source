#pragma once
#include <cstddef>
#include <algorithm>
#include <cmath>
#include <string>
#include <vector>
namespace woh_ios {
// PC backlog: 500 ms alpha tracks, e.g. 0x3d205/0x3db9c.
// iOS composes the whole scrolling screen as a group, not native individual slots.
inline constexpr double pcHistoryFadeMs=500.;
inline double pcHistoryVisibility(double elapsed,bool exiting,double start=1.) {
    double t=std::isfinite(elapsed)?std::clamp(elapsed/pcHistoryFadeMs,0.,1.):0.;
    return exiting?std::clamp(start,0.,1.)*(1.-t):t;
}
// Mirror HistoryModel.java and the Runtime's historyGroupStart() predicate.
struct HistoryRow {
    int index=-1;
    bool known=false, starts=false, ends=false, rewindable=false;
    int eligible=0; // active nonempty voice names, backend 0 only
    bool anyVoice=false, unsupportedVoice=false, unavailableVoice=false;
};
struct HistoryGroup {
    int start=-1; std::size_t offset=0,count=0;
    bool hasVoice=false, playable=false, rewindable=false;
};
inline std::vector<HistoryGroup> historyGroups(const std::vector<HistoryRow>& rows,bool revisionValid){
    std::vector<HistoryGroup> groups;
    std::size_t i=0;
    while(i<rows.size()){
        auto begin=i++;
        while(i<rows.size()&&rows[i].known&&rows[i-1].known&&!rows[i].starts&&!rows[i-1].ends)++i;
        HistoryGroup g;g.start=rows[begin].index;g.offset=begin;g.count=i-begin;
        bool valid=revisionValid&&g.start>=0,rewind=valid&&rows[i-1].ends;
        for(std::size_t j=begin;j<i;++j){const auto& r=rows[j];
            bool ordered=r.index>=0&&static_cast<long long>(r.index)==static_cast<long long>(g.start)+static_cast<long long>(j-begin);
            g.hasVoice|=r.known&&r.anyVoice;
            valid=valid&&ordered&&r.known&&!r.unsupportedVoice&&!r.unavailableVoice&&r.eligible<=1;
            rewind=rewind&&ordered&&r.known&&r.rewindable;
        }
        g.playable=valid&&g.hasVoice;g.rewindable=rewind;groups.push_back(g);
    }
    return groups;
}
inline bool historyToken(const std::string& s){if(s.empty()||s.size()>20)return false;for(char c:s)if(c<'0'||c>'9')return false;return true;}
inline std::string historyPayload(const std::string& revision,const HistoryGroup& g){if(!historyToken(revision)||g.start<0||!g.count)return {};return revision+" "+std::to_string(g.start)+" "+std::to_string(g.count);}
inline float historyGain(int row,int actor){return (row<0?0:row>100?100:row)*(actor<0?0:actor>100?100:actor)/10000.f;}
}
