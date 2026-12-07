#pragma once
#include "save_store.h"
#include <optional>
namespace woh_ios {
// Portable save reader: never executes VM or modifies save. The existing reader
// checks size, version signature, checksum, and all record bounds.
inline std::optional<std::string> readSavePreview(const std::filesystem::path& path){
 try {return mahoyo::save::read(path).text;}catch(const std::exception&){return std::nullopt;}
}
}
