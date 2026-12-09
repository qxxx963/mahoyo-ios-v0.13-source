#include "SavePreview.h"
#include <cassert>
#include <chrono>
#include <fstream>
#include <iostream>
int main(){using namespace woh_ios; namespace fs=std::filesystem;
 auto dir=fs::temp_directory_path()/("woh-save-preview-"+std::to_string(std::chrono::steady_clock::now().time_since_epoch().count()));
 fs::create_directories(dir);auto file=dir/"slot1.whs";assert(!readSavePreview(file));
 mahoyo::save::Document doc;doc.vm={1,2,3};doc.text=u8"魔法使いの夜\n<夜|よる>";doc.history={"old"};mahoyo::save::writeAtomic(file,doc);
 auto before=fs::last_write_time(file);auto p=readSavePreview(file);assert(p&&*p==doc.text);assert(fs::last_write_time(file)==before);
 doc.text="";mahoyo::save::writeAtomic(file,doc);p=readSavePreview(file);assert(p&&p->empty());
 {std::fstream f(file,std::ios::in|std::ios::out|std::ios::binary);f.seekp(16);f.put('\xff');}
 assert(!readSavePreview(file));{std::ofstream f(file,std::ios::trunc);f<<"WOHSAVE2";}assert(!readSavePreview(file));
 fs::remove_all(dir);std::cout<<"save preview: missing, valid UTF-8, read-only, empty, checksum failure, truncated container passed\n";
}
