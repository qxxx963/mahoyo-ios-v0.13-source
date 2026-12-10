#include "../runtime/vm/machine.h"
#include <cstring>
#include <iostream>
#include <map>
#include <utility>
using namespace mahoyo::vm;
static void check(bool condition,const char* what){if(!condition)throw std::runtime_error(what);}
static void append(std::vector<uint8_t>& v,uint32_t n){for(unsigned k=0;k<4;++k)v.push_back(uint8_t(n>>(k*8)));}
static std::vector<uint8_t> chs(const std::vector<uint32_t>& code,const std::string& suffix={}){
    std::vector<uint8_t> b(48);const char* signature="HunexCompiledScriptVer1.00";std::memcpy(b.data(),signature,std::strlen(signature));b[27]=21;
    for(auto n:code)append(b,n);b.insert(b.end(),suffix.begin(),suffix.end());b.push_back(0);return b;
}
struct TestHost:Host{
    std::map<std::string,std::vector<uint8_t>> modules;unsigned calls=0;
    std::vector<uint8_t> loadModule(const std::string& n)override{auto it=modules.find(n);if(it==modules.end())throw Error("No synthetic module");return it->second;}
    Flow invoke(uint32_t op,Machine& m)override{if(op!=0x300)throw Error("Unknown synthetic host opcode");++calls;m.setVariable(0,m.pop());return Flow::Yield;}
};

static std::vector<uint8_t> lookaheadChs(bool clone,bool branch) {
    std::vector<uint32_t> code;
    std::string suffix;
    auto push=[&](int32_t value){code.push_back(0);code.push_back(uint32_t(value));};
    auto string=[&](const std::string& value){code.push_back(3);const auto patch=code.size();code.push_back(0);const auto suffixOffset=suffix.size();suffix+=value;suffix.push_back('\0');return std::pair<size_t,size_t>{patch,suffixOffset};};
    // Yield at a manual input boundary; the scanner begins immediately after it.
    push(7);code.push_back(0x300);
    if(branch){push(0);code.push_back(0x18);} // deliberately not executed by the scan.
    if(clone)push(0); // 0x242 source layer id.
    for(int i=0;i<9;++i)push(0);
    const auto anchorPatch=string("CC");
    for(int value:{INT32_MIN,INT32_MIN,INT32_MIN,1000,INT32_MIN,INT32_MIN})push(value);
    const auto namePatch=string("scene_future");
    push(0);
    code.push_back(clone?0x242:0x240);
    code.push_back(0xf4);
    const auto codeBytes=code.size()*4;
    code[anchorPatch.first]=uint32_t(codeBytes+anchorPatch.second);
    code[namePatch.first]=uint32_t(codeBytes+namePatch.second);
    return chs(code,suffix);
}
static std::vector<uint8_t> shadowLookaheadChs(bool opaque=false){
    std::vector<uint32_t> code;std::string suffix;std::vector<std::pair<size_t,size_t>> patches;
    auto push=[&](uint32_t v){code.push_back(0);code.push_back(v);};
    auto str=[&](const std::string& v){code.push_back(1);patches.push_back({code.size(),suffix.size()});code.push_back(0);suffix+=v;suffix.push_back(0);};
    push(7);code.push_back(0x300);
    // A variable assignment and arithmetic expression in the future script.
    push(2);push(3);code.push_back(0xe0);
    if(opaque)code.push_back(0x222); // must invalidate speculative values
    auto image=[&](bool clone,bool explicitName){
        if(clone)push(0);
        for(int i=0;i<7;++i)push(0);
        push(0x80000000u); // default Y (or inherit on clone)
        if(clone)push(0x80000000u);else{push(3);code.push_back(0xe1);push(1);code.push_back(0x20);}
        str("CC");for(int i=0;i<6;++i)push(0);
        if(explicitName)str("Scene_Test");else push(0); // native empty string inherits base
        push(clone?1:0);code.push_back(clone?0x242:0x240);
    };
    image(false,true);image(true,false);
    // Normal, default-default image must resolve to the un-suffixed base.
    for(int i=0;i<7;++i)push(0);push(0x80000000u);push(0x80000000u);str("CC");for(int i=0;i<6;++i)push(0);str("default_image");push(2);code.push_back(0x240);
    code.push_back(0xf4);for(auto p:patches)code[p.first]=uint32_t(code.size()*4+p.second);return chs(code,suffix);
}
static std::vector<uint8_t> seededCloneChs(int mutation){
    std::vector<uint32_t> code;std::string suffix;std::vector<std::pair<size_t,size_t>> patches;
    auto push=[&](uint32_t v){code.push_back(0);code.push_back(v);};
    auto str=[&](const std::string& v){code.push_back(3);patches.push_back({code.size(),suffix.size()});code.push_back(0);suffix+=v;suffix.push_back(0);};
    push(7);code.push_back(0x300);
    if(mutation==1){push(5);code.push_back(0x241);} // delete source
    if(mutation==2){push(9);push(8);push(5);code.push_back(0x256);} // y,x,id
    if(mutation==3)code.push_back(0x222); // opaque invalidation
    if(mutation==4){push(uint32_t(-1));code.push_back(0x241);} // clear all
    if(mutation==5){push(6);code.push_back(0x241);} // unrelated delete
    code.push_back(0x223);
    push(5);for(int n=0;n<9;++n)push(0x80000000u);str("CC");for(int n=0;n<6;++n)push(0);
    str("future");push(7);code.push_back(0x242);
    // Clone the just-created layer, including both inherited coordinates.
    push(7);for(int n=0;n<9;++n)push(0x80000000u);str("CC");for(int n=0;n<6;++n)push(0);push(0);push(8);code.push_back(0x242);
    code.push_back(0xf4);for(auto p:patches)code[p.first]=uint32_t(code.size()*4+p.second);return chs(code,suffix);
}
static void runAll(){
    for(int mutation=0;mutation<=5;++mutation){
        TestHost h;h.modules["test.chs"]=seededCloneChs(mutation);Machine m(h);m.start("test");check(m.run()==Flow::Yield,"seeded clone yields");auto before=m.saveState();
        ImageLookaheadSources seeds{{5,{"source.mzp",3,4}}};auto scan=m.upcomingImageScan(seeds);
        if(mutation==0||mutation==5)check(scan.names==std::vector<std::string>{"future_03_04.mzp"}&&scan.malformedImageCalls==0,"seeded clone and chained inheritance");
        else if(mutation==2)check(scan.names==std::vector<std::string>{"future_08_09.mzp"}&&scan.malformedImageCalls==0,"direct variant update tracks shadow source");
        else check(scan.names.empty()&&scan.malformedImageCalls==2,"source invalidation prevents stale inheritance");
        check(m.saveState()==before&&h.calls==1&&seeds.at(5).x==3,"seed scan leaves VM, Host and seed untouched");
    }

    {
        TestHost h;h.modules["test.chs"]=shadowLookaheadChs();Machine m(h);m.start("test");check(m.run()==Flow::Yield,"shadow fixture yields");
        const auto before=m.saveState();auto scan=m.upcomingImageScan();
        check(scan.names==std::vector<std::string>({"scene_test_03_00.mzp","default_image.mzp"})&&scan.malformedImageCalls==0&&scan.imageOpcodes==3,"shadow variable, arithmetic, pointer opcode 1, defaults and empty clone inheritance");
        check(m.saveState()==before&&h.calls==1,"shadow scan does not mutate VM or invoke host");
    }
    {
        TestHost h;h.modules["test.chs"]=shadowLookaheadChs(true);Machine m(h);m.start("test");check(m.run()==Flow::Yield,"opaque fixture yields");
        auto scan=m.upcomingImageScan();check(scan.names==std::vector<std::string>({"default_image.mzp"})&&scan.reasons.at("unknown-variant")==1&&scan.reasons.at("unresolved-inherited-name")==1&&!scan.lastRejected.empty(),"opaque operation invalidates variable and inherited image knowledge");
    }

    {
        TestHost h;h.modules["test.chs"]=lookaheadChs(false,false);Machine m(h);m.start("test");
        check(m.run()==Flow::Yield,"lookahead reaches input yield");const auto pc=m.pc();const auto executed=m.instructionsExecuted();const auto stack=m.stack();
        auto scan=m.upcomingImageScan();check(scan.names.size()==1&&scan.names[0]=="scene_future.mzp","0x240 image call recognized");
        check(scan.imageOpcodes==1&&scan.instructionsScanned>0&&scan.stopReason=="module-halt","0x240 scan diagnostics");
        check(m.pc()==pc&&m.instructionsExecuted()==executed&&m.stack()==stack,"image lookahead is read-only");
    }
    {
        TestHost h;h.modules["test.chs"]=lookaheadChs(true,false);Machine m(h);m.start("test");check(m.run()==Flow::Yield,"clone lookahead reaches input yield");
        auto scan=m.upcomingImageScan();check(scan.names.size()==1&&scan.names[0]=="scene_future.mzp"&&scan.imageOpcodes==1,"0x242 19-argument clone recognized");
    }
    {
        TestHost h;h.modules["test.chs"]=lookaheadChs(false,true);Machine m(h);m.start("test");check(m.run()==Flow::Yield,"branch lookahead reaches input yield");
        auto scan=m.upcomingImageScan();check(scan.names.size()==1&&scan.names[0]=="scene_future.mzp"&&scan.controlFlowOpcodes==1,"lookahead continues across unconditional jump");
    }
    {
        TestHost h;h.modules["test.chs"]=chs({0,7,0x300,0xf4,0,0,0x240});Machine m(h);m.start("test");check(m.run()==Flow::Yield,"terminal lookahead yield");
        auto scan=m.upcomingImageScan();check(scan.names.empty()&&scan.stopReason=="module-halt","lookahead stops at terminal module halt");
    }
    {
        TestHost h;h.modules["test.chs"]=chs({0,123,0x300,0,124,0x300,0xf4});Machine m(h);m.enableExecutionBitmap(true);m.start("test");
        check(m.run()==Flow::Yield,"bitmap yield");check(m.executionBitmap().contains("TEST.CHS",7)&&!m.executionBitmap().contains("test.chs",8),"pending not marked");
        m.resume();check(m.executionBitmap().contains("test.chs",11),"resume marks completed opcode");
        check(m.run()==Flow::Yield&&!m.executionBitmap().contains("test.chs",20),"second pending not marked");
        auto state=m.saveState();m.loadState(state);check(m.executionBitmap().markedBytes()==0,"load resets diagnostics");m.resume();check(m.executionBitmap().markedBytes()==0,"restored pending not invented");
    }
    {
        TestHost h;h.modules["test.chs"]=chs({0,0,1,40,0x19,0,0,99,0xf4,0x7b,0,42,0xf4,0,0});Machine m(h);m.enableExecutionBitmap(true);m.start("test");m.run();
        check(m.executionBitmap().contains("test.chs",19)&&!m.executionBitmap().contains("test.chs",24)&&m.executionBitmap().contains("test.chs",47),"branch marks only consumed bytes");
        m.enableExecutionBitmap(false);m.start("test");m.run();check(m.executionBitmap().markedBytes()==0,"disabled diagnostics");
    }
    {
        TestHost h;h.modules["child.chs"]=chs({0,77,0x300,0x1b});h.modules["test.chs"]=chs({1,16,0xf0,0xf4},"child");Machine m(h);m.enableExecutionBitmap(true);m.start("test");m.run();
        check(m.executionBitmap().contains("test.chs",11)&&m.executionBitmap().contains("child.chs",7)&&!m.executionBitmap().contains("child.chs",8),"module origin and pending span");m.resume();m.run();check(m.executionBitmap().contains("child.chs",15),"return marked in child");
    }

    {
        TestHost h;h.modules["test.chs"]=chs({0,7,0,3,0x21,0,5,0x22,0xf4});Machine m(h);m.start("test");check(m.run()==Flow::Halt,"math halt");check(m.pop()==20,"left operand subtraction/multiplication");
    }
    {
        // Zero branch target is module code + 40, bypasses push99.
        TestHost h;h.modules["test.chs"]=chs({0,0,1,40,0x19,0,0,99,0xf4,0x7b,0,42,0xf4,0,0});Machine m(h);m.start("test");m.run();check(m.pop()==42,"conditional branch relocation");
    }
    {
        TestHost h;h.modules["test.chs"]=chs({1,16,0x1a,0xf4,0,8,0x1b});Machine m(h);m.start("test");m.run();check(m.pop()==8,"intra module call and return");
    }
    {
        TestHost h;h.modules["test.chs"]=chs({0,27,0,4,0xe0,0,4,0xe1,0,600,0,2,0xea,0xf4});Machine m(h);m.start("test");m.setVariable(0,9,true);m.run();check(m.pop()==9&&m.pop()==27,"global remap and variables");
    }
    {
        TestHost h;h.modules["test.chs"]=chs({0,123,0x300,0,124,0x300,0xf4});Machine m(h);m.start("test");check(m.run()==Flow::Yield&&h.calls==1,"initial host yield");check(m.run()==Flow::Yield&&h.calls==1,"blocked instruction not repeated");auto state=m.saveState();Machine restored(h);restored.loadState(state);check(restored.flow()==Flow::Yield,"yield state preserved");restored.resume();restored.run();check(h.calls==2&&restored.variable(0)==124,"resume consumes command once");
        auto before=restored.pc();state.back()^=1;bool error=false;try{restored.loadState(state);}catch(const Error&){error=true;}check(error&&before==restored.pc(),"corrupt save preserves live state");
    }
    {
        TestHost h;h.modules["child.chs"]=chs({0,77,0x300,0x1b});h.modules["test.chs"]=chs({1,16,0xf0,0xf4},"child");Machine m(h);m.start("test");check(m.run()==Flow::Yield,"module call yield");auto state=m.saveState();Machine r(h);r.loadState(state);check(r.moduleName()=="child.chs","module state restored");r.resume();check(r.run()==Flow::Halt&&r.moduleName()=="test.chs","module return after restored yield");
    }
    {
        TestHost h;std::vector<uint32_t> code;for(unsigned i=0;i<100;++i){code.push_back(1);code.push_back(1204);code.push_back(0xf0);}code.push_back(0xf4);h.modules["test.chs"]=chs(code,"child");h.modules["child.chs"]=chs({0x1b});Machine m(h);m.start("test");check(m.run()==Flow::Halt,"module call unload avoids64 module accumulation");
    }
    {
        TestHost h;h.modules["test.chs"]=chs({0x7f,0,12,0xdead});Machine m(h);m.start("test");bool error=false;try{m.run();}catch(const Error& e){std::string s=e.what();error=s.find("test.chs +0xc op 0xdead line 12")!=std::string::npos;}check(error,"unknown opcode carries exact source position");
    }
    {
        TestHost h;h.modules["test.chs"]=chs({1,0,0x18});Machine m(h);m.start("test");check(m.run(17)==Flow::Continue&&m.instructionsExecuted()==17,"bounded instruction budget");
    }
    {
        TestHost h;h.modules["test.chs"]=chs({0x20});Machine m(h);m.start("test");bool error=false;try{m.run();}catch(const Error&){error=true;}check(error,"underflow fails explicitly");
    }
    {
        // Local byte sign extension and dword stores use tagged addresses.
        TestHost h;h.modules["test.chs"]=chs({0,0x10000000,0,255,9,0,0,0x10000000,8,0,0xf4});Machine m(h);m.start("test");m.run();check(m.pop()==-1,"signed byte load from local address space");
    }
    {
        // Copy an actual CHS string into the engine's16x256 string pool.
        TestHost h;h.modules["test.chs"]=chs({1,44,0,2,0xe8,0x90,0,2,0xe8,0x94,0xf4},"ruby");Machine m(h);m.start("test");m.run();check(m.pop()==4&&m.stringAt(0x20000200)=="ruby","string pool pointer and length");
    }
    {
        TestHost h;h.modules["test.chs"]={1,2,3};Machine m(h);bool error=false;try{m.start("test");}catch(const Error&){error=true;}check(error,"malformed CHS rejected");
    }
    {
        TestHost h;h.modules["test.chs"]=chs({0,42,0,1,0x1e,0,5,0xe0,0x1f,0xf4});Machine m(h);m.start("test");m.run();check(m.pop()==42&&m.variable(5)==42,"scope restores native stack cells after argument pops");
    }
    {
        TestHost h;h.modules["test.chs"]=chs({0,0,0x95,0xf4});Machine m(h);m.start("test");check(m.stringAt(0).empty(),"null tagged string is empty");m.push(0);m.run();check(m.pop()==1,"two null strings compare equal");
    }
    {
        TestHost h;h.modules["test.chs"]=chs({0xf4});Machine m(h);m.start("test");m.setFlag(0,true,true);m.setFlag(16383,true,true);m.setFlag(2047,true);m.setFlag(3,false,true);
        Machine restored(h);restored.loadState(m.saveState());check(restored.flag(0,true)&&restored.flag(16383,true)&&restored.flag(2047)&&!restored.flag(3,true),"public flags preserve existing VM save format");
        restored.start("test");check(restored.flag(0,true)&&!restored.flag(2047),"shared global flag persists across fresh module start");
        for(const auto global:{false,true}){const size_t limit=global?16384:2048;bool readError=false,writeError=false;try{restored.flag(limit,global);}catch(const Error&){readError=true;}try{restored.setFlag(limit,true,global);}catch(const Error&){writeError=true;}check(readError&&writeError,"public flag range checks");}
    }
    {
        // The real1_0 tail clears the function name and replaces its own module
        // through f3. Variables/flags are shared across this chapter boundary.
        TestHost h;h.modules["test.chs"]=chs({0,37,0,4,0xe0,0,1,0,3,0xe4,0,0,0xf6,3,64,0xf3},"next");
        h.modules["next.chs"]=chs({0,4,0xe1,0,3,0xe5,0x20,0x300,0xf4});Machine m(h);m.start("test");m.setFlag(0,true,true);
        check(m.run()==Flow::Yield&&m.moduleName()=="next.chs"&&m.variable(0)==38&&m.flag(0,true),"chapter replacement preserves variables and flags");
        Machine restored(h);restored.loadState(m.saveState());restored.resume();check(restored.run()==Flow::Halt&&restored.moduleName()=="next.chs","replacement chapter persists across save and load");
    }
}
int main(){try{runAll();std::cout<<"32 VM behavioral cases passed\n";return 0;}catch(const std::exception& e){std::cerr<<"FAIL: "<<e.what()<<"\n";return 1;}}
