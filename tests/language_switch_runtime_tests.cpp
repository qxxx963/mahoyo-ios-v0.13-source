// Synthetic text tables; no commercial game content or user saves.
#include "../runtime/runtime_api.h"
#include <filesystem>
#include <fstream>
#include <chrono>
#include <iostream>
#include <stdexcept>
#include <string>
#include <vector>
#include <cstring>
namespace fs=std::filesystem;
static void require(bool ok,const char* what){if(!ok)throw std::runtime_error(what);}
static bool has(const std::string& s,const char* v){return s.find(v)!=std::string::npos;}
int main(){const auto root=fs::temp_directory_path()/("mahoyo-language-test-"+std::to_string(std::chrono::steady_clock::now().time_since_epoch().count()));uint64_t h=0;try{
 require(fs::create_directories(root/"game/text"),"private fixture");auto game=root/"game";
 fs::create_directories(game/"meta");fs::create_directories(game/"images");
 {std::ofstream dims(game/"meta/image-dimensions.tsv");dims<<"WOH_IMAGE_DIMENSIONS1\ntitle_bg1.cbg 1920 1080\n";for(auto suffix:{"zc","zt","ja","en"})for(auto prefix:{"title_titlelogo_","title_menu_"}){auto name=std::string(prefix)+suffix+".cbg";dims<<name<<(std::string(prefix)=="title_titlelogo_"?" 952 303\n":" 991 1068\n");std::ofstream placeholder(game/"images"/(name+".png"));placeholder<<"synthetic existence marker";}}
 auto text=[&](const char* suffix,const char* contents){std::ofstream f(game/"text"/(std::string("script_text_")+suffix+".ctd"));f<<contents;require(bool(f),"write fixture");};
 // Minimal synthetic script: show window, display CTD row zero, wait for input.
 fs::create_directories(game/"scripts");{std::vector<uint32_t> words{0,0,0x153,0,1,0,1,0,0,0,0,3,15*4,0x140,0xf4};std::vector<unsigned char> bytes(48);std::memcpy(bytes.data(),"HunexCompiledScriptVer1.00",26);bytes[27]=21;for(auto word:words)for(unsigned k=0;k<4;++k)bytes.push_back((word>>(8*k))&255);const char ref[]="$000000";bytes.insert(bytes.end(),ref,ref+sizeof(ref));std::ofstream f(game/"scripts/1_0.chs",std::ios::binary);f.write(reinterpret_cast<char*>(bytes.data()),bytes.size());}
 text("zc","sample-zc\nsecond-zc\n");text("zt","sample-zt\nsecond-zt\n");text("ja","sample-ja\nsecond-ja\n");text("en","sample-en\nsecond-en\n");
 h=woh_create_configured(game.string().c_str(),"vanilla","zh-Hans");require(h!=0,"create configured runtime");std::string s=woh_snapshot(h);require(has(s,"\"error\":\"\"")&&has(s,"\"language\":\"zh-Hans\""),"startup Chinese");
 auto cmd=[&](const char* locale){std::string v=woh_command(h,"language",locale);require(has(v,"\"error\":\"\""),"language failure must not poison runtime");return v;};
 for(auto locale:{"zh-Hant","ja","en","zh-Hans"}){s=cmd(locale);require(has(s,(std::string("\"language\":\"")+locale+"\"").c_str()),"locale switch");const std::string suffix=std::string(locale)=="zh-Hans"?"zc":std::string(locale)=="zh-Hant"?"zt":locale;require(has(s,("title_menu_"+suffix+".cbg").c_str()),"localized title asset");}
 fs::remove(game/"text/script_text_en.ctd");s=cmd("en");require(has(s,"\"language\":\"zh-Hans\"")&&has(s,"Language resources could not be loaded."),"missing table rejected");
 text("en","wrong-row-count\n");s=cmd("en");require(has(s,"\"language\":\"zh-Hans\"")&&has(s,"Language resources could not be loaded."),"mismatched table rejected");
 s=cmd("ko");require(has(s,"\"language\":\"zh-Hans\"")&&has(s,"Language not available in this edition."),"unsupported locale rejected");
 text("en","sample-en\nsecond-en\n");s=cmd("en");require(has(s,"\"language\":\"en\"")&&has(s,"\"notice\":\"\""),"successful retry clears notice");
 s=woh_command(h,"textSpeed","0");s=woh_command(h,"action","start");require(has(s,"\"error\":\"\"")&&has(s,"sample-en")&&has(s,"\"waiting\":\"input\""),"English dialogue reached");s=cmd("zh-Hans");require(has(s,"sample-zc")&&!has(s,"sample-en")&&has(s,"\"language\":\"zh-Hans\""),"live paragraph and history relocalized");
 woh_destroy(h);h=0;fs::remove_all(root);std::cout<<"Chinese startup, four language switches, missing/mismatched/unsupported rejection, retry and live dialogue passed\n";return 0;
 }catch(const std::exception& e){if(h)woh_destroy(h);std::cerr<<e.what()<<"; fixture: "<<root<<'\n';return 1;}}
