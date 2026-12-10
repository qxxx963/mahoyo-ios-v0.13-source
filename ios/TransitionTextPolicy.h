#pragma once
namespace woh_ios::transition_text {
// Only the renderer's existing transition targets/modes are reviewed here.
// The old snapshot must be flat, never a nested transition.
inline bool allowed(bool enabled,bool fault,bool oldScene,bool hasTransition,
                    double mode,bool nested,bool targetMatches){
 if(!oldScene&&!hasTransition)return true;
 if(!enabled||fault||!targetMatches||!hasTransition)return false;
 return oldScene ? mode==0&&!nested : (mode==0||mode==1);
}
inline unsigned cursorFrame(bool oldScene,unsigned live){return oldScene?0:live;}
inline unsigned cursorAlpha8(bool oldScene,unsigned live){return oldScene?255:live;}
}
