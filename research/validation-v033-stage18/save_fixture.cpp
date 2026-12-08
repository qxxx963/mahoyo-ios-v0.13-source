#include "SavePreview.h"
#include <iostream>
int main(int argc,char**argv){mahoyo::save::Document doc;doc.vm={1,2,3};doc.text=u8"这是存档功能测试使用的示例文本，并不是游戏剧情。选中存档后，程序从该存档读取文字并显示在详情栏中。";mahoyo::save::writeAtomic(argv[1],doc);auto p=woh_ios::readSavePreview(argv[1]);if(!p)return 1;std::cout<<*p;}
