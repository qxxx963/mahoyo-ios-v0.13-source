// Independent port storage namespace. Original .whs filenames remain compatible.
#pragma once
#include <string>
namespace mahoyo::save {
inline constexpr int ordinarySlotCount=120;
inline constexpr int bookmarkSlot=0;
inline constexpr int quickSlot=-1;
inline constexpr bool validSlot(int slot,bool bookmark=false,bool quick=false){return quick?!bookmark&&slot==quickSlot:bookmark?slot==bookmarkSlot:slot>=1&&slot<=ordinarySlotCount;}
inline std::string slotFilename(int slot){return slot==quickSlot?"quick.whs":slot==bookmarkSlot?"bookmark.whs":"slot"+std::to_string(slot)+".whs";}
}
