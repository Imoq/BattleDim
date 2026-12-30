// SPDX-License-Identifier: GPL-3.0-or-later
// Only an in-process fake. Never loads POL, FFXI or Windower.
#include "../src/menu.hpp"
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
void testMenu(){
    using ui::Menu;
    assert(ui::classify("menu    fxfilter")==Menu::effects);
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
    std::puts("PASS menu - Effects, ordinary, ambiguous, inactive, unavailable, malformed and stale windows");
}
int main() {
    testMenu();
    v.key=id; v.kind=4; v.maxValue=-1;
    void* owner=&v;
    Api api{setStub,infoStub,&owner};
    int value=0;
    using F=Focus;
    auto run=[&](Mode m,int original=0,int expected=0,F f=F::back){
        return action(api,m,value,f,original,expected);
    };
    assert(!run(Mode::probe) && calls==0 && value==0);
    for (int i=0;i<=maxMask;++i) {
        const int fg=i>=0x20000?0x20000:0;
        const int bg=fg+0x1fffe;
        const unsigned toFront=i==fg?0:1, toBack=i==bg?0:1;
        calls=0; v.value=i;
        assert(run(Mode::show,i,i,F::back)&&run(Mode::show,i,i,F::unknown));
        assert(run(Mode::apply,i,i,F::front)&&run(Mode::apply,i,i,F::unknown));
        const int alien=i==fg+3?fg+5:fg+3;
        assert(run(Mode::show,i,alien,F::front)&&run(Mode::apply,i,alien));
        assert(calls==0 && v.value==i);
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
    std::puts("PASS native - 262144 foreground/background round trips, conflicts, exact G2 S1 I1 P2 layout and ambiguous/foreign rejections");
}
