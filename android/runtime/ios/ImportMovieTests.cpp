#include "PackedAssets.h"
#include <filesystem>
#include <fstream>
#include <iostream>
#include <cstring>
#include <chrono>
int main(){namespace fs=std::filesystem;auto root=fs::temp_directory_path()/("woh-v014-video-"+std::to_string(std::chrono::steady_clock::now().time_since_epoch().count()));fs::create_directory(root);try{
 const uint32_t n=1024*1024+17;std::vector<uint8_t> h(144,0);std::memcpy(h.data(),"HUNEXGGEFA10",12);h[12]=1;std::memcpy(h.data()+16,"opening_ja.mp4",14);for(int i=0;i<4;++i)h[116+i]=(n>>(8*i))&255;std::vector<uint8_t> data(n);for(uint32_t i=0;i<n;++i)data[i]=i%251;
 {std::ofstream f(root/"a.hfa",std::ios::binary);f.write((char*)h.data(),h.size());f.write((char*)data.data(),data.size());}
 woh_ios::PackedAssets packed(root);auto m=packed.range("opening_ja.mp4");if(m.length!=n)throw std::runtime_error("size");packed.extract("opening_ja.mp4",root/"movie.mp4");std::ifstream f(root/"movie.mp4",std::ios::binary);std::vector<uint8_t> read((std::istreambuf_iterator<char>(f)),{});if(read!=data)throw std::runtime_error("byte mismatch");fs::remove_all(root);std::cout<<"Synthetic HFA MP4 stream extraction passed ("<<n<<" bytes)\n";return 0;
 }catch(const std::exception& e){fs::remove_all(root);std::cerr<<e.what()<<"\n";return 1;}}
