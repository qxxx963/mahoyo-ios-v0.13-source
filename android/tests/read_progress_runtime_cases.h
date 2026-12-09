#pragma once
#include "../runtime/read_progress.h"
namespace read_progress_cases {
static void run(){
    using namespace mahoyo::read_progress;
    State model;check(model.executed.mark("one#1",37,4,4),"valid map");check(model.confirm("point"),"confirm read point");
    check(model.known("point","one#1",4)&&!model.known("point","one#2",4)&&!model.known("unknown","one#1",4)&&!model.known("point","one#1",5),"read gate requires exact confirmation and execution span");
    auto bytes=encode(model);auto decoded=decode(bytes);check(decoded.known("point","one#1",4)&&decoded.executed.markedBytes()==4,"sidecar codec roundtrip");
    for(size_t n=0;n<bytes.size();++n){auto cut=bytes;cut.resize(n);bool rejected=false;try{decode(cut);}catch(const std::exception&){rejected=true;}check(rejected,"truncated progress rejected");}
    auto trailing=bytes;trailing.push_back(0);bool rejected=false;try{decode(trailing);}catch(const std::exception&){rejected=true;}check(rejected,"trailing progress rejected");
    check(!decoded.executed.import("bad",3,{0x80}),"padding bits rejected");
    State other;other.executed.mark("one#1",37,12,4);other.confirm("second");check(decoded.merge(other)&&decoded.executed.markedBytes()==8&&decoded.known("second","one#1",12),"progress union");
    Fixture f(appendProgram());const auto path=f.root/"savedata/read-progress.whp";
    f.command("textSpeed","0");auto first=f.command("action","start");check(!boolean(first,"canReadSkip"),"first visit unread");
    auto second=f.command("advance");check(!boolean(second,"canReadSkip"),"second visit unread");f.command("save","2");
    auto disk=read(path);check(disk.confirmed.size()==1&&disk.executed.markedBytes()>4,"actual completed span and confirmation persisted on save");
    auto slotBefore=mahoyo::save::read(f.root/"savedata/slot2.whs");
    woh_destroy(f.handle);f.handle=woh_create(f.game.string().c_str());f.command("textSpeed","0");
    first=f.command("action","start");check(boolean(first,"canReadSkip"),"fresh runtime recognizes read dialogue");
    f.command("readSkip","1");second=f.command("tick","1000");check(!boolean(second,"skipping")&&!boolean(second,"canReadSkip"),"persistent skip stops at unread");
    check(f.command("load","2").find("\"notice\":\"Loaded\"")!=std::string::npos,"old slot loads with sidecar");
    auto slotAfter=mahoyo::save::read(f.root/"savedata/slot2.whs");check(slotBefore.vm==slotAfter.vm&&slotBefore.hostExtra==slotAfter.hostExtra,"read progress never rewrites slot");
    woh_destroy(f.handle);
    {std::ofstream out(f.game/"text/script_text_ja.ctd");out<<"changed!!!\nklmnopqrst\n";}
    f.handle=woh_create(f.game.string().c_str());f.command("textSpeed","0");first=f.command("action","start");check(!boolean(first,"canReadSkip"),"changed CTD invalidates prior confirmation");woh_destroy(f.handle);
    {std::ofstream out(f.game/"text/script_text_ja.ctd");out<<"abcdefghij\nklmnopqrst\n";}
    auto altered=appendProgram();altered.op(0xf4);auto changed=altered.build();
    {std::ofstream out(f.game/"scripts/1_0.chs",std::ios::binary);out.write(reinterpret_cast<const char*>(changed.data()),changed.size());}
    f.handle=woh_create(f.game.string().c_str());f.command("textSpeed","0");first=f.command("action","start");check(!boolean(first,"canReadSkip"),"changed CHS invalidates prior confirmation");woh_destroy(f.handle);
    auto original=appendProgram().build();{std::ofstream out(f.game/"scripts/1_0.chs",std::ios::binary);out.write(reinterpret_cast<const char*>(original.data()),original.size());}
    {std::ofstream out(path,std::ios::binary|std::ios::trunc);out<<"corrupt";}
    f.handle=woh_create(f.game.string().c_str());f.command("textSpeed","0");first=f.command("action","start");check(boolean(first,"persistenceBlocked")&&!boolean(first,"canReadSkip"),"corrupt progress fails closed without failing game");f.command("advance");f.command("pause");
    {std::ifstream in(path,std::ios::binary);check(std::string(std::istreambuf_iterator<char>(in),{})=="corrupt","corrupt sidecar not overwritten");}
    f.command("resume");check(f.command("load","2").find("\"notice\":\"Loaded\"")!=std::string::npos,"corrupt sidecar does not break old slot");f.passed=true;
    std::cout<<"Read progress persistence/codec/corruption regressions passed\n";
}
}
