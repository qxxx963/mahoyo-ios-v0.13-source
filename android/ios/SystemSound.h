#pragma once
#include <array>
#include <string_view>
namespace woh_ios {
// PC initialization table, confirmed with the installed data00300.hfa.
enum class SystemSound : int { Confirm, Cancel, Choose, TurnPage, Unable, BookConfirm, BookChoose };
inline constexpr std::array<std::string_view,7> systemSoundNames={"ssedecided.hw","ssecancelled.hw","ssechoiced.hw","sseturnedpage.hw","sseunable.hw","ssebookdecided.hw","ssebookchoiced.hw"};
inline std::string_view systemSoundName(int id){return id>=0&&id<int(systemSoundNames.size())?systemSoundNames[id]:std::string_view{};}
inline bool soundStarts(std::string_view s,std::string_view p){return s.substr(0,p.size())==p;}
// Touch/virtual-pointer routing is a port policy, not a recovered PC call-site map.
inline SystemSound selectionSound(std::string_view style,std::string_view key){
 if(key=="back"||key=="close"||key=="closeGroup"||key=="cancel")return SystemSound::Cancel;
 if(key=="prevPage"||key=="nextPage"||key=="prevGroupPage"||key=="nextGroupPage"||soundStarts(key,"page")||soundStarts(key,"musicPage")||((style=="gallery"||style=="save"||style=="load"||style=="choice")&&(key=="prev"||key=="next")))return SystemSound::TurnPage;
 if(style=="archive"){if(soundStarts(key,"book")||key=="readGroup")return SystemSound::BookConfirm;if(soundStarts(key,"row"))return SystemSound::BookChoose;}
 return SystemSound::Confirm;
}
inline SystemSound hoverSound(std::string_view style){return style=="archive"?SystemSound::BookChoose:SystemSound::Choose;}
}
