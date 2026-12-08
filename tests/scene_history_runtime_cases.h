#pragma once
namespace scene_history_cases {
static void run(){
#ifdef WOH_SCENE_HISTORY_DIAGNOSTICS
    Program p;p.image();historyVoice(p,"rewind_first");fontText(p,"FIRST",0,0);p.push(1);p.op(0x10e);
    p.position(0,100,70);historyVoice(p,"rewind_second");fontText(p,"SECOND",0,0);p.push(8);p.op(0x10e);
    p.position(0,200,90);historyVoice(p,"rewind_third");fontText(p,"THIRD",0,0);p.push(2);p.op(0x10e);
    p.position(0,300,100);fontText(p,"FOURTH",1,1);p.op(0xf4);
    Fixture f(std::move(p),true,"","",history_rewind_cases::loops());f.command("textSpeed","0");auto first=f.firstComplete();
    check(number(first,"sceneCheckpointCount")==1,"first stable wait records checkpoint");
    auto repeated=std::string(woh_snapshot(f.handle));check(number(repeated,"sceneCheckpointCount")==1,"snapshot does not duplicate record");
    auto second=f.command("advance");check(number(second,"sceneCheckpointCount")==1,"arg 8 does not record checkpoint");
    auto third=f.command("advance");check(number(third,"sceneCheckpointCount")==2,"arg 2 records checkpoint");
    auto fourth=f.command("advance");check(number(fourth,"sceneCheckpointCount")==2,"ordinary text wait not a checkpoint");
    const auto rev=historyTokenValue(fourth,"sceneCheckpointRevision");
    auto rejected=f.command("diagnosticSceneRestore","0 1");check(visibleLayers(rejected)==visibleLayers(fourth)&&number(rejected,"sceneCheckpointCount")==2,"stale restore is atomic");
    auto invalid=f.command("diagnosticSceneRestore",(rev+" 9").c_str());check(number(invalid,"sceneCheckpointCount")==2,"invalid index preserves history");
    f.command("pause");auto paused=f.command("diagnosticSceneRestore",(rev+" 1").c_str());check(number(paused,"sceneCheckpointCount")==2,"paused restore rejected");f.command("resume");
    f.command("save","2");const auto path=f.root/"savedata/slot2.whs";auto before=mahoyo::save::read(path);
    const auto common=f.root/"savedata/shared.whp";auto readFile=[](const fs::path& path){std::ifstream in(path,std::ios::binary);return std::string(std::istreambuf_iterator<char>(in),{});};
    const auto commonBefore=readFile(common);const auto saveBefore=readFile(path);
    const auto badMeta=f.game/"meta/native-exact-layouts.tsv";{std::ofstream out(badMeta);out<<"INVALID";}
    auto failed=f.command("diagnosticSceneRestore",(rev+" 1").c_str());fs::remove(badMeta);
    check(failed.find("scene-checkpoint-metadata-unavailable")!=std::string::npos&&visibleLayers(failed)==visibleLayers(fourth)&&number(failed,"sceneCheckpointCount")==2,"failed isolated candidate preserves live state and records");
    check(readFile(common)==commonBefore&&readFile(path)==saveBefore,"failed candidate leaves shared and ordinary save files intact");
    auto restored=f.command("diagnosticSceneRestore",(rev+" 1").c_str());
    check(number(restored,"sceneCheckpointCount")==0&&visibleLayers(restored)==visibleLayers(first)&&number(restored,"textLine")==number(first,"textLine"),"restore consumes prefix and restores geometry/text position");
    check(history_rewind_cases::visibleText(restored)==history_rewind_cases::visibleText(first),"restore actual text");
    check(audioChannel(restored,"voice").find("rewind_first.hw")!=std::string::npos&&number(audioChannel(restored,"voice"),"id")>number(audioChannel(fourth,"voice"),"id"),"restore voice with fresh callback identity");
    check(readFile(common)==commonBefore&&readFile(path)==saveBefore,"successful isolated candidate leaves files intact");
    auto after=mahoyo::save::read(path);check(before.vm==after.vm&&before.hostExtra==after.hostExtra,"diagnostic restore leaves ordinary save intact");
    auto continued=f.command("advance");check(visibleLayers(continued)==visibleLayers(second)&&number(continued,"sceneCheckpointCount")==0,"resume from restored VM point");
    continued=f.command("advance");check(number(continued,"sceneCheckpointCount")==1,"replayed wait can be recorded again");
    auto loaded=f.command("load","2");check(number(loaded,"sceneCheckpointCount")==0,"successful load clears volatile history");
    f.command("title");check(number(std::string(woh_snapshot(f.handle)),"sceneCheckpointCount")==0,"title clears checkpoints");f.passed=true;
    Program q;q.image();fontText(q,"ONE",0,0);q.push(1);q.op(0x10e);
    q.position(0,100,70);fontText(q,"TWO",0,0);q.push(8);q.op(0x10e);
    q.position(0,200,90);fontText(q,"THREE",0,0);q.push(2);q.op(0x10e);
    q.position(0,300,100);fontText(q,"FOUR",1,1);q.op(0xf4);
    Fixture g(std::move(q),true,"","",history_rewind_cases::loops());g.command("textSpeed","0");
    auto one=g.firstComplete();auto enabled=[](const std::string& state){return state.find("\"canPreviousScene\":true")!=std::string::npos;};
    check(!enabled(one),"current checkpoint alone cannot previous-scene");
    auto oneRev=historyTokenValue(one,"sceneCheckpointRevision");
    auto no=g.command("previousScene",oneRev.c_str());check(number(no,"sceneCheckpointCount")==1&&!enabled(no),"unavailable previous leaves checkpoint");
    auto two=g.command("advance");check(enabled(two),"between checkpoints newest target available");
    auto twoRev=historyTokenValue(two,"sceneCheckpointRevision");check(oneRev!=twoRev,"leaving checkpoint invalidates request even without new capture");
    auto stale=g.command("previousScene",oneRev.c_str());check(number(stale,"sceneCheckpointCount")==1&&visibleLayers(stale)==visibleLayers(two),"old cursor revision rejected");
    auto three=g.command("advance");check(enabled(three)&&number(three,"sceneCheckpointCount")==2,"at second checkpoint previous is available");
    auto threeRev=historyTokenValue(three,"sceneCheckpointRevision");
    auto hold=g.command("pause");check(!enabled(hold),"paused previous unavailable");g.command("resume");
    auto back=g.command("previousScene",threeRev.c_str());check(visibleLayers(back)==visibleLayers(one)&&number(back,"sceneCheckpointCount")==0&&!enabled(back),"at checkpoint skip self and consume selected plus newer");
    check(historyTokenValue(back,"runtimeEpoch")!=historyTokenValue(three,"runtimeEpoch"),"previous successful replacement refreshes epoch");
    g.command("advance");g.command("advance");auto four=g.command("advance");check(enabled(four)&&number(four,"sceneCheckpointCount")==1,"after replay, ordinary wait targets most recent checkpoint");
    auto fourRev=historyTokenValue(four,"sceneCheckpointRevision");
    const auto bad=g.game/"meta/native-exact-layouts.tsv";{std::ofstream out(bad);out<<"INVALID";}
    auto reject=g.command("previousScene",fourRev.c_str());fs::remove(bad);
    check(reject.find("scene-checkpoint-metadata-unavailable")!=std::string::npos&&enabled(reject)&&visibleLayers(reject)==visibleLayers(four)&&number(reject,"sceneCheckpointCount")==1,"failed preview restore preserves state");
    auto again=g.command("previousScene",fourRev.c_str());check(visibleLayers(again)==visibleLayers(three)&&number(again,"sceneCheckpointCount")==0&&!enabled(again),"ordinary wait selects index zero");
    g.passed=true;
    std::cout<<"Scene checkpoint Runtime diagnostics and previous-scene preview passed\n";
#endif
}
}
