// SPDX-License-Identifier: GPL-3.0-or-later
// Only an in-process fake. Never loads POL, FFXI or Windower.
#include "../src/menu.hpp"
#include "../src/visual.hpp"
#include "../src/audio.hpp"
#include <cstdio>
#include <cassert>
#include <vector>
template<size_t N> static size_t put(std::vector<BYTE>& b,const int (&sig)[N],unsigned token=0) {
    const auto at=b.size();
    for (int code:sig) b.push_back(static_cast<BYTE>(code<0?0x5a:code));
    if (token) std::memcpy(b.data()+at+2,&token,sizeof(token));
    b.push_back(0xcc);
    return at;
}
using namespace effects;
static Entry v{};
static unsigned calls;
static bool ignore;
static int __cdecl setStub(int k,int x){
    assert(k==id && x>=0 && x<=maxMask);++calls;
    if(!ignore) v.value=x;
    return ignore?-1:0;
}
static const Entry* __fastcall infoStub(void* obj,void*,int k){assert(obj==&v && k==id);return &v;}
namespace visualTests {
static Entry entry{};
static unsigned writes,reads;
static int requested;
enum class Result { ok, reject, stale, missing };
static Result result=Result::ok;
static int __cdecl set(int key,int x) {
    assert(key==requested && x>=entry.minValue && x<=entry.maxValue);
    ++writes;
    if (result==Result::reject) return -1;
    if (result!=Result::stale) entry.value=x;
    return 0;
}
static const Entry* __fastcall info(void* obj,void*,int key) {
    assert(obj==&entry && key==requested);
    ++reads;
    return result==Result::missing && writes ? nullptr : &entry;
}
void test() {
    void* owner=&entry;
    Api api{set,info,&owner};
    int value=-1;
    bool called=false;
    auto run=[&](Mode op,Focus focus,int original,int expected) {
        return visual::action(api,op,requested,value,focus,original,expected,called);
    };
    const visual::Setting cases[]={
        {58,0,2,0,2,0,1},{60,25,51,50,50,38,25},{62,0,25,25,25,13,0},
        {63,0,1,0,0,0,1},{64,0,3,3,3,3,0},{200,0,1,1,1,0,0},{59,0,1,1,1,0,0}
    };
    using F=Focus;
    static_assert(requiredFocus(Mode::backHigh)==F::back && requiredFocus(Mode::backMedium)==F::back);
    for (int key:{-1,0,9,10,57,61,65,146,199,201,999}) {
        requested=key;
        assert(run(Mode::probe,F::unknown,0,0));
        assert(run(Mode::apply,F::back,0,0));
        assert(run(Mode::backHigh,F::back,0,0) && run(Mode::backMedium,F::back,0,0));
        assert(run(Mode::medium,F::front,0,0) && run(Mode::low,F::front,0,0));
        assert(!called && !writes && !reads);
    }
    for (const auto& s:cases) {
        requested=s.key;
        for (auto invalid:{Mode::hide,Mode::partial,static_cast<Mode>(99)}) {
            const char* error=run(invalid,F::front,s.front,s.front);
            assert(error && !std::strcmp(error,"invalid-operation") && !called);
        }
        entry={};
        entry.key=s.key;entry.kind=4;entry.minValue=s.low;entry.maxValue=s.high;entry.initial=s.initial;
        for (int orig=s.low;orig<=s.high;++orig) {
            entry.value=orig;
            reads=writes=0;
            assert(!run(Mode::probe,F::unknown,0,0) && !called && value==orig && reads==1);
            assert(run(Mode::show,F::back,orig,orig) && run(Mode::show,F::unknown,orig,orig));
            assert(run(Mode::apply,F::front,orig,orig) && run(Mode::apply,F::unknown,orig,orig));
            assert(run(Mode::restore,F::unknown,s.low-1,orig) && run(Mode::apply,F::back,s.high+1,orig));
            assert(run(Mode::apply,F::back,orig,s.high+1) && !called && !writes);
            assert(!run(Mode::show,F::front,orig,orig) && value==s.front && called==(orig!=s.front));
            assert(!run(Mode::show,F::front,orig,s.front) && value==s.front && !called);
            assert(!run(Mode::apply,F::back,orig,s.front) && value==s.back && called);
            assert(run(Mode::show,F::front,orig,s.front) && !called);
            assert(!run(Mode::show,F::front,orig,s.back) && value==s.front && called);
            assert(!run(Mode::restore,F::unknown,orig,s.front) && value==orig && called==(orig!=s.front));
            assert(!run(Mode::restore,F::unknown,orig,s.back) && value==orig && !called);
            assert(!run(Mode::apply,F::back,orig,orig) && value==s.back && called==(orig!=s.back));
            assert(!run(Mode::restore,F::back,orig,s.back) && value==orig && called==(orig!=s.back));
            // Every profile can follow any other one, including a focus
            // change while applying low. Restoring must use the first baseline.
            for (int previous:{orig,s.front,s.medium,s.back}) {
                for (Mode op:{Mode::show,Mode::medium,Mode::low,Mode::apply,Mode::backHigh,Mode::backMedium}) {
                    entry.value=previous;
                    writes=0;
                    const F real=(op==Mode::apply || op==Mode::backHigh || op==Mode::backMedium) ? F::back : F::front;
                    const F wrong=real==F::front ? F::back : F::front;
                    const int target=(op==Mode::show || op==Mode::backHigh) ? s.front :
                                     (op==Mode::medium || op==Mode::backMedium) ? s.medium : s.back;
                    for (F invalid:{wrong,F::unknown}) {
                        const char* err=run(op,invalid,orig,previous);
                        assert(err && !std::strcmp(err,"focus-changed") && !called && !writes && entry.value==previous);
                    }
                    assert(!run(op,real,orig,previous) && value==target && called==(target!=previous));
                    assert(writes==(target==previous ? 0u : 1u));
                    assert(!run(op,real,orig,target) && !called && value==target);
                    assert(!run(Mode::restore,F::unknown,orig,target) && value==orig && called==(orig!=target));
                }
            }
        }
        // Refuse unexpected metadata or a value outside the native bounds.
        writes=0;
        entry.value=s.front;
        for (auto field:{&entry.key,&entry.kind,&entry.minValue,&entry.maxValue,&entry.initial}) {
            ++*field;
            assert(run(Mode::apply,F::back,s.front,s.front) && !called);
            --*field;
        }
        entry.value=s.high+1;assert(run(Mode::apply,F::back,s.front,s.front) && !called);
        entry.value=s.low-1;assert(run(Mode::probe,F::unknown,0,0) && !called);
        entry.value=s.front;
        api.set=nullptr;assert(run(Mode::apply,F::back,s.front,s.front) && !called);
        api.set=set;owner=nullptr;assert(run(Mode::apply,F::back,s.front,s.front) && !called);
        owner=&entry;
        assert(!writes);
        for (Mode op:{Mode::apply,Mode::low,Mode::medium,Mode::backHigh,Mode::backMedium}) {
            const int previous=(op==Mode::backHigh ||
                ((op==Mode::medium || op==Mode::backMedium) && s.medium!=s.back)) ? s.back : s.front;
            for (auto outcome:{Result::reject,Result::stale,Result::missing}) {
                result=outcome;
                entry.value=previous;
                writes=reads=0;
                const char* error=run(op,requiredFocus(op),previous,previous);
                const char* want=outcome==Result::reject?"setter-failed":
                    outcome==Result::stale?"readback-failed":"no-entry";
                assert(error && !std::strcmp(error,want) && called && writes==1 && reads==2);
            }
        }
        result=Result::ok;
    }
    requested=60;
    entry={};entry.key=60;entry.kind=4;entry.minValue=25;entry.maxValue=51;entry.initial=50;
    entry.value=39;writes=0;
    assert(run(Mode::restore,F::unknown,51,25) && !called);
    assert(run(Mode::restore,F::unknown,51,39) && !called);
    assert(run(Mode::apply,F::back,50,39) && !called);
    assert(run(Mode::low,F::front,50,38) && !called);
    assert(run(Mode::medium,F::front,50,39) && !called);
    for (Mode op:{Mode::backHigh,Mode::backMedium}) {
        const char* err=run(op,F::back,50,38);
        assert(err && !std::strcmp(err,"value-conflict") && !called);
        err=run(op,F::back,50,39);
        assert(err && !std::strcmp(err,"invalid-expected") && !called);
    }
    assert(entry.value==39 && !writes);
    std::puts("PASS visuals - including blur and weather, all original values, all quality transitions, focus, conflicts, exact restore, metadata and readback");
}
}
void testAudio() {
    using namespace visualTests;
    using A=audio::Mode;
    using F=effects::Focus;
    void* owner=&entry;
    Api api{set,info,&owner};
    int value=-1;
    bool called=false;
    auto run=[&](A op,F focus,int expected,int target) {
        return audio::action(api,op,requested,value,focus,expected,target,called);
    };
    auto failed=[&](const char* want,const char* err) {
        assert(err && !std::strcmp(err,want) && !called && !writes);
    };
    reads=writes=0;
    for (int key:{-1,0,8,11,58,59,64,72,146,168,175,200}) {
        requested=key;
        for (A op:{A::probe,A::set,A::reset})
            failed("invalid-id",run(op,F::front,0,100));
    }
    assert(!reads);
    for (int key:{9,10}) {
        requested=key;
        assert(!visual::lookup(key));
        entry={};
        entry.key=key; entry.kind=4; entry.maxValue=100; entry.initial=100;
        result=Result::ok;
        writes=reads=0;
        failed("invalid-operation",run(static_cast<A>(99),F::front,0,100));
        for (A op:{A::set,A::reset}) {
            for (int bad:{-1,101}) {
                failed("invalid-expected",run(op,F::front,bad,0));
                failed("invalid-target",run(op,F::front,0,bad));
            }
        }
        assert(!reads);
        for (int original=0;original<=100;++original) {
            entry.value=original;
            reads=writes=0;
            assert(!run(A::probe,F::unknown,0,0) && !called && value==original && reads==1);
            for (F wrong:{F::back,F::unknown})
                failed("focus-changed",run(A::set,wrong,original,50));
            for (int target=0;target<=100;++target) {
                reads=writes=0;
                const bool change=target!=original;
                assert(!run(A::set,F::front,original,target) && value==target && called==change);
                assert(reads==(change?2u:1u) && writes==(change?1u:0u));
                assert(!run(A::set,F::front,target,target) && !called);
                assert(!run(A::reset,F::back,target,original) && value==original && called==change);
                assert(!run(A::reset,F::unknown,target,original) && !called);
                assert(entry.value==original && writes==(change?2u:0u));
            }
        }
        entry.value=30;
        writes=0;
        for (A op:{A::set,A::reset})
            failed("value-conflict",run(op,F::front,40,50));
        assert(entry.value==30);
        for (auto field:{&entry.key,&entry.kind,&entry.minValue,&entry.maxValue,&entry.initial}) {
            ++*field;
            assert(run(A::set,F::front,30,50) && !called && !writes);
            --*field;
        }
        for (int bad:{-1,101}) {
            entry.value=bad;
            failed("wrong-range",run(A::probe,F::front,0,0));
        }
        entry.value=30;
        api.set=nullptr;
        failed("no-verified-setter",run(A::set,F::front,30,50));
        api.set=set;
        for (A op:{A::set,A::reset}) {
            for (auto outcome:{Result::reject,Result::stale,Result::missing}) {
                result=outcome;
                entry.value=30;
                reads=writes=0;
                const auto err=run(op,op==A::set ? F::front : F::unknown,30,50);
                const auto want=outcome==Result::reject?"setter-failed":
                    outcome==Result::stale?"readback-failed":"no-entry";
                assert(err && !std::strcmp(err,want) && called && writes==1 && reads==2);
            }
        }
    }
    std::puts("PASS audio - effects and music, all 20402 level pairs, focus, reset, conflicts, metadata and readback");
}
void testMenu(){
    using ui::Menu;
    assert(ui::classify("menu    fxfilter")==Menu::effects);
    assert(ui::classify("menu    conf2win")==Menu::gameplay);
    assert(!std::strcmp(ui::label(Menu::gameplay),"gameplay"));
    assert(ui::classify("menu    conf3win")==Menu::misc);
    assert(ui::classify("menu    conf6win")==Menu::misc2);
    assert(ui::classify("menu    cfilter ")==Menu::other);
    assert(ui::classify("menu    actionm1")==Menu::other);
    assert(ui::classify("menu    configwi")==Menu::other);
    assert(ui::classify("menu    inventor")==Menu::other);
    assert(ui::classify("menu    mgcmenu ")==Menu::other);
    assert(ui::classify("menu            ")==Menu::unknown);
    assert(ui::classify("menu    fxfi ter")==Menu::unknown);
    assert(ui::classify("notmenu fxfilter")==Menu::unknown);
    assert(ui::classify("menu    fxfilte\0")==Menu::unknown);
    assert(ui::focused(nullptr)==Menu::unknown);
    BYTE head[0x74]{},data[0x46+16]{};
    const BYTE* win=head;
    const BYTE* def=data;
    const auto slot=reinterpret_cast<const BYTE*>(&win);
    std::memcpy(head+4,&def,sizeof(def));
    std::memcpy(data+0x46,"menu    fxfilter",16);
    assert(ui::focused(slot)==Menu::effects);
    head[0x70]=1; assert(ui::focused(slot)==Menu::unknown);
    head[0x70]=0;head[0x10]=0xe;assert(ui::focused(slot)==Menu::unknown);
    head[0x10]=0;std::memcpy(data+0x46,"menu    actionm2",16);
    assert(ui::focused(slot)==Menu::other);
    win=nullptr;assert(ui::focused(slot)==Menu::unknown);
    std::vector<BYTE> sample;
    for(auto b:ui::focusPattern) sample.push_back(b<0?0:static_cast<BYTE>(b));
    const auto base=reinterpret_cast<uintptr_t>(slot);
    std::memcpy(sample.data()+16,&base,sizeof(base));
    assert(ui::focusSlot(sample.data(),sample.size(),base,4)==slot);
    assert(!ui::focusSlot(sample.data(),sample.size()-1,base,4));
    assert(!ui::focusSlot(sample.data(),sample.size(),base+4,8));
    auto duplicate=sample;
    duplicate.insert(duplicate.end(),sample.begin(),sample.end());
    assert(!ui::focusSlot(duplicate.data(),duplicate.size(),base,4));
    std::puts("PASS menu - Gameplay, Effects, ordinary, ambiguous, inactive, unavailable, malformed and stale windows");
}
int main() {
    testMenu();
    visualTests::test();
    testAudio();
    v.key=id; v.kind=4; v.maxValue=-1;
    void* owner=&v;
    Api api{setStub,infoStub,&owner};
    int value=0;
    using F=Focus;
    auto run=[&](Mode m,int original=0,int expected=0,F f=F::back){
        return action(api,m,value,f,original,expected);
    };
    assert(!run(Mode::probe) && calls==0 && value==0);
    for (auto invalid:{Mode::medium,Mode::low,static_cast<Mode>(99)}) {
        const char* error=run(invalid,0,0,F::front);
        assert(error && !std::strcmp(error,"invalid-operation") && !calls);
    }
    assert(run(Mode::hide,0,0,F::back) && run(Mode::hide,0,0,F::unknown) && !calls);
    assert(run(Mode::hide,-1,0,F::front) && run(Mode::hide,0,42,F::front) && !calls);
    assert(run(Mode::partial,0,0,F::back) && run(Mode::partial,0,0,F::unknown) && !calls);
    assert(run(Mode::partial,-1,0,F::front) && run(Mode::partial,0,42,F::front) && !calls);
    assert(run(Mode::partial,0,0x3dc00,F::front) && !calls);
    bool called=false;
    ignore=true;
    const char* rejected=action(api,Mode::hide,value,F::front,0,0,&called);
    assert(rejected && !std::strcmp(rejected,"setter-failed") && called && calls==1 && value==0);
    rejected=action(api,Mode::partial,value,F::front,0,0,&called);
    assert(rejected && !std::strcmp(rejected,"setter-failed") && called && calls==2 && value==0);
    for (Mode op:{Mode::backHigh,Mode::backMedium}) {
        calls=0;
        v.value=0x1fffe;
        assert(run(op,-1,0x1fffe) && run(op,maxMask+1,0x1fffe) && !calls);
        assert(run(op,0,42) && run(op,0,0x3dc00) && !calls);
        rejected=action(api,op,value,F::back,0,0x1fffe,&called);
        assert(rejected && !std::strcmp(rejected,"setter-failed") && called && calls==1 && value==0x1fffe);
    }
    ignore=false;
    for (int i=0;i<=maxMask;++i) {
        const int fg=i>=0x20000?0x20000:0;
        const int bg=fg+0x1fffe;
        const int mid=fg+0x1dc00;
        const unsigned toFront=i==fg?0:1, toBack=i==bg?0:1;
        calls=0; v.value=i;
        assert(run(Mode::show,i,i,F::back)&&run(Mode::show,i,i,F::unknown));
        assert(run(Mode::apply,i,i,F::front)&&run(Mode::apply,i,i,F::unknown));
        const int alien=i==fg+3?fg+5:fg+3;
        assert(run(Mode::show,i,alien,F::front)&&run(Mode::apply,i,alien));
        assert(calls==0 && v.value==i);
        // Medium preserves the original shake flag, works in either
        // direction with each other profile, and restores the first baseline.
        assert(!run(Mode::partial,i,i,F::front) && value==mid && calls==(i==mid?0u:1u));
        calls=0;
        assert(!run(Mode::partial,i,mid,F::front) && !calls);
        assert(!run(Mode::show,i,mid,F::front) && value==fg);
        assert(!run(Mode::partial,i,fg,F::front) && value==mid);
        assert(!run(Mode::apply,i,mid,F::back) && value==bg);
        assert(!run(Mode::partial,i,bg,F::front) && value==mid);
        assert(!run(Mode::hide,i,mid,F::front) && value==bg);
        assert(!run(Mode::partial,i,bg,F::front) && value==mid && calls==6);
        v.value=alien;
        assert(run(Mode::restore,i,mid) && run(Mode::partial,i,mid,F::front) && calls==6);
        v.value=mid;
        assert(!run(Mode::restore,i,mid,F::unknown) && value==i && calls==(i==mid?6u:7u));
        calls=0;
        // Activate in front. Two direct transitions. Stop in front.
        assert(!run(Mode::show,i,i,F::front) && value==fg && calls==toFront);
        assert(!run(Mode::show,i,fg,F::front) && calls==toFront);
        assert(!run(Mode::apply,i,fg) && value==bg && calls==toFront+1);
        assert(run(Mode::show,i,fg,F::front)&&run(Mode::apply,i,fg));
        assert(!run(Mode::show,i,bg,F::front) && value==fg && calls==toFront+2);
        assert(!run(Mode::restore,i,fg,F::unknown) && value==i && calls==toFront*2+2);
        assert(!run(Mode::restore,i,bg) && calls==toFront*2+2);
        // Activate behind. Stop behind. Preserve unrelated edits.
        calls=0;
        assert(!run(Mode::apply,i,i) && value==bg && calls==toBack);
        assert(!run(Mode::apply,i,bg) && calls==toBack);
        v.value=(i==fg+2?fg+4:fg+2);
        assert(run(Mode::restore,i,bg) && run(Mode::show,i,bg,F::front) && calls==toBack);
        v.value=bg;
        assert(!run(Mode::restore,i,bg,F::front) && value==i && calls==toBack*2);
        // Low in the foreground preserves the screen-shake bit and can
        // pass through the background and back without a redundant write.
        calls=0;
        assert(!run(Mode::hide,i,i,F::front) && value==bg && calls==toBack);
        assert(!run(Mode::apply,i,bg) && value==bg && calls==toBack);
        assert(!run(Mode::hide,i,bg,F::front) && value==bg && calls==toBack);
        assert(!run(Mode::show,i,bg,F::front) && value==fg && calls==toBack+1);
        assert(!run(Mode::hide,i,fg,F::front) && value==bg && calls==toBack+2);
        assert(!run(Mode::restore,i,bg,F::front) && value==i && calls==toBack*2+2);
        // Background high and selective can start from any owned mask,
        // including one applied in front. A focus race must leave it alone.
        for (Mode op:{Mode::backHigh,Mode::backMedium}) {
            const int target=op==Mode::backHigh ? fg : mid;
            calls=0;
            v.value=alien;
            const char* conflict=run(op,i,i);
            assert(conflict && !std::strcmp(conflict,"value-conflict") && calls==0 && v.value==alien);
            for (int prior:{i,fg,mid,bg}) {
                calls=0;
                v.value=prior;
                for (F wrong:{F::front,F::unknown}) {
                    const char* err=action(api,op,value,wrong,i,prior,&called);
                    assert(err && !std::strcmp(err,"focus-changed") && !called && !calls && v.value==prior);
                }
                assert(!action(api,op,value,F::back,i,prior,&called));
                assert(value==target && called==(prior!=target) && calls==(prior==target?0u:1u));
                assert(!action(api,op,value,F::back,i,target,&called) && !called);
                assert(!run(Mode::restore,i,target,F::unknown) && value==i);
                assert(calls==(prior==target?0u:1u)+(i==target?0u:1u));
            }
        }
    }
    calls=0;v.value=0;
    assert(run(Mode::apply,-1) && run(Mode::apply,maxMask+1) && !calls);
    assert(run(Mode::restore,-1) && run(Mode::restore,maxMask+1) && !calls);
    assert(run(Mode::restore,0,1) && !calls);
    v.kind=7; assert(run(Mode::apply)&&!calls);
    v.kind=4;v.key=145;assert(run(Mode::apply)&&!calls);v.key=id;
    ignore=true;assert(run(Mode::apply)&&calls==1&&value==0);
    api.set=nullptr;assert(run(Mode::apply)&&calls==1);
    assert(!run(Mode::probe)); owner=nullptr; assert(run(Mode::probe));
    const BYTE bytes[]={1,2,9,3,1,4,9,3};
    const int want[]={1,-1,9,3};
    assert(!findAll(bytes,3,want).count);
    assert(findAll(bytes,4,want).items[0]==bytes);
    assert(findAll(bytes,8,want).count==2);
    // Synthetic signature fixtures. Neither getter can be invoked.
    std::vector<BYTE> code;
    Lookup match{};
    Counts c{};
    auto check=[&](const char* expected){
        auto err=resolve(code.data(),code.size(),match,c);
        if(expected) {
            assert(err && std::strcmp(expected,err)==0);
            assert(!match.set&&!match.info);
        } else assert(!err&&match.set&&match.info);
        assert(calls==1);
    };
    check("get-missing");
    put(code,G,1);check("set-missing");
    auto setter=put(code,S,1);check("info-missing");
    auto info=put(code,I);check("other-layout");
    const auto start=code.size();
    put(code,G,2);check("owner-mismatch");assert(c.pairs==1);
    code.resize(start);put(code,G,1);code.pop_back();check(nullptr);
    assert(match.set==code.data()+setter && match.info==code.data()+info);
    assert(c.reads==2&&c.writes==1&&c.metadata==1&&c.pairs==2);
    const auto size=code.size();
    put(code,S,1);check("set-ambiguous");
    code.resize(size);put(code,S,2);check("set-ambiguous");
    code.resize(size);put(code,I);check("info-ambiguous");
    code.resize(size);put(code,G,1);check("other-layout");
    for(unsigned j=0;j<Hits::cap;++j) put(code,G,2);
    check("other-layout");
    code.resize(size-1);check("other-layout");
    code.clear();put(code,I);put(code,S,1);check("get-missing");
    assert(c.reads==0&&c.writes==1&&c.metadata==1&&!c.pairs);
    std::puts("PASS native - 262144 masks, high/partial/low front and back, conflicts, exact G2 S1 I1 P2 layout and ambiguous/foreign rejections");
}
