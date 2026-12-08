#pragma once
namespace next_scene_cases {
static void run(){
#ifdef WOH_SCENE_HISTORY_DIAGNOSTICS
    Program p;p.image();fontText(p,"ONE",0,0);p.push(1);p.op(0x10e);
    p.position(0,100,70);fontText(p,"TWO",1,1);p.push(8);p.op(0x10e);
    p.position(0,200,90);fontText(p,"THREE",0,0);p.push(2);p.op(0x10e);
    p.position(0,300,100);fontText(p,"FOUR",1,1);p.op(0xf4);
    Fixture f(std::move(p),true);f.command("textSpeed","0");auto one=f.firstComplete();check(boolean(one,"canNextScene"),"stable next scene offered");
    auto rev=historyTokenValue(one,"nextSceneRevision");auto stale=f.command("nextScene","0");check(!boolean(stale,"nextSceneActive")&&number(stale,"instructions")==number(one,"instructions"),"stale next command rejected");
    auto active=f.command("nextScene",rev.c_str());check(boolean(active,"nextSceneActive")&&!boolean(active,"canPreviousScene")&&!boolean(active,"canNextScene"),"next locks conflicting navigation");
    auto canceled=f.command("advance");check(!boolean(canceled,"nextSceneActive")&&number(canceled,"instructions")==number(one,"instructions"),"tap cancels without extra advance");
    active=f.command("nextScene",rev.c_str());f.command("pause");auto paused=std::string(woh_snapshot(f.handle));check(!boolean(paused,"nextSceneActive")&&!boolean(paused,"canNextScene"),"pause cancels next");f.command("resume");
    active=f.command("nextScene",rev.c_str());for(unsigned i=0;i<40&&boolean(active,"nextSceneActive");++i)active=f.command("tick",std::to_string(2000+i*50).c_str());
    check(!boolean(active,"nextSceneActive")&&waiting(active,"input")&&number(active,"sceneCheckpointCount")==2&&number(active,"textLine")==3,"next stops at arg2, not arg8 or fourth dialogue");
    check(!boolean(active,"canReadSkip")&&number(active,"confirmed")==0,"next preview does not confirm skipped dialogue");
    auto prev=f.command("previousScene",historyTokenValue(active,"sceneCheckpointRevision").c_str());check(visibleLayers(prev)==visibleLayers(one),"next and previous share candidate checkpoint history");f.passed=true;
    Program q;q.image();fontText(q,"BEFORE",1,1);choiceAppend(q,3,"Pick me");choiceAppend(q,9,"Other");choiceOpen(q);choiceBranch(q);
    Fixture g(std::move(q),true);g.command("textSpeed","0");auto ready=g.firstComplete();auto moving=g.command("nextScene",historyTokenValue(ready,"nextSceneRevision").c_str());
    moving=g.command("tick","2000");check(!boolean(moving,"nextSceneActive")&&waiting(moving,"transitionReady"),"next stops at choice prepare");
    auto choice=acknowledge(g,moving);check(waiting(choice,"choice")&&choicePart(choice).find("Pick me")!=std::string::npos,"choice displayed, not automatically selected");
    auto count=number(choice,"instructions");choice=g.command("tick","90000");check(number(choice,"instructions")==count&&waiting(choice,"choice"),"idle choice is not consumed");g.passed=true;
    std::cout<<"Next scene preview boundary/cancel/choice regressions passed\n";
#else
    Fixture f(appendProgram());f.command("textSpeed","0");auto first=f.command("action","start");check(!boolean(first,"canNextScene"),"default build does not enable next preview");auto state=f.command("nextScene","1");check(number(state,"instructions")==number(first,"instructions"),"default build cannot invoke next preview");f.passed=true;
#endif
}
}
