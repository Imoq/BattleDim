// SPDX-License-Identifier: GPL-3.0-or-later
#include "menu.hpp"
#include "visual.hpp"
#include "audio.hpp"
#include <cstdio>
extern "C" {
struct lua_State;
using Callback=int(__cdecl*)(lua_State*);
int lua_type(lua_State*,int);
double lua_tonumber(lua_State*,int);
void lua_createtable(lua_State*,int,int);
void lua_pushcclosure(lua_State*,Callback,int);
void lua_setfield(lua_State*,int,const char*);
void lua_pushnil(lua_State*);
void lua_pushinteger(lua_State*,int);
void lua_pushnumber(lua_State*,double);
void lua_pushstring(lua_State*,const char*);
}
namespace {
effects::Api api{};
bool numberArg(lua_State* L,int idx,int& out){
    const double x=lua_type(L,idx)==3?lua_tonumber(L,idx):-1.0;
    if (!(x>=0 && x<=effects::maxMask) || x!=static_cast<int>(x)) return false;
    out=static_cast<int>(x);
    return true;
}
template<effects::Mode M> int call(lua_State* L){
    int v=-1; bool called=false;
    int original=0,expected=0;
    if constexpr (M!=effects::Mode::probe) {
        const bool valid=numberArg(L,1,original);
        if (!valid || !numberArg(L,2,expected)) {
            lua_pushnil(L); lua_pushstring(L,valid?"invalid-expected":"invalid-original");
            lua_pushinteger(L,0); return 3;
        }
    }
    if (auto err=effects::guarded(api,M,v,original,expected,called)) {
        lua_pushnil(L); lua_pushstring(L,err); lua_pushinteger(L,called ? 1:0); return 3;
    }
    lua_pushinteger(L,v);
    lua_pushstring(L,api.set?"ready":"read-only");
    return 2;
}
template<effects::Mode M> int visualCall(lua_State* L) {
    int key=0,value=-1,original=0,expected=0;
    bool called=false;
    const char* err=nullptr;
    if (!numberArg(L,1,key) || !visual::lookup(key)) err="invalid-id";
    else if constexpr (M!=effects::Mode::probe) {
        if (!numberArg(L,2,original)) err="invalid-original";
        else if (!numberArg(L,3,expected)) err="invalid-expected";
    }
    if (!err) err=visual::guarded(api,M,key,value,original,expected,called);
    if (err) {
        lua_pushnil(L); lua_pushstring(L,err);
        if constexpr (M==effects::Mode::probe) return 2;
        else { lua_pushinteger(L,called?1:0); return 3; }
    }
    lua_pushinteger(L,value); lua_pushstring(L,"ready"); return 2;
}
template<audio::Mode M> int volumeCall(lua_State* L) {
    int key=0,value=-1,expected=0,target=0;
    bool called=false;
    const char* err=nullptr;
    if (!numberArg(L,1,key) || !audio::channel(key)) err="invalid-id";
    else if constexpr (M!=audio::Mode::probe) {
        if (!numberArg(L,2,expected) || !audio::percent(expected)) err="invalid-expected";
        else if (!numberArg(L,3,target) || !audio::percent(target)) err="invalid-target";
    }
    if (!err) err=audio::guarded(api,M,key,value,expected,target,called);
    if (err) {
        lua_pushnil(L); lua_pushstring(L,err);
        if constexpr (M==audio::Mode::probe) return 2;
        else { lua_pushinteger(L,called?1:0); return 3; }
    }
    lua_pushinteger(L,value); lua_pushstring(L,"ready"); return 2;
}
// No window titles, handles or process IDs are exposed or logged.
// "changed" invalidates a sequence even when the next window is also external.
const char* classify(HWND h) {
    DWORD pid=0;
    if(!h) return "none";
    if(!GetWindowThreadProcessId(h,&pid) || !pid) return "unknown";
    return pid==GetCurrentProcessId()?"self":"other";
}
int focus(lua_State* L){
    static HWND previous=nullptr;
    const HWND fg=GetForegroundWindow();
    GUITHREADINFO gui{};
    gui.cbSize=sizeof(gui);
    const HWND active=GetGUIThreadInfo(0,&gui)?gui.hwndActive:nullptr;
    lua_pushstring(L,classify(fg));
    lua_pushstring(L,classify(active));
    lua_pushinteger(L,fg!=previous?1:0);
    previous=fg;
    return 3;
}
int menuState(lua_State* L){
    lua_pushstring(L,ui::label(ui::current(api)));
    return 1;
}
int diagnostics(lua_State* L){
    const auto c=effects::counts;
    char summary[96]{};
    std::snprintf(summary,sizeof(summary),"G%u S%u I%u P%u",c.reads,c.writes,c.metadata,c.pairs);
    lua_pushstring(L,summary); return 1;
}
int clock_ms(lua_State* L){lua_pushnumber(L,static_cast<double>(GetTickCount64()));return 1;}
}
extern "C" int __cdecl luaopen__battledim060(lua_State* L){
    lua_createtable(L,0,24);
    auto bind=[L](const char* k,Callback f){lua_pushcclosure(L,f,0);lua_setfield(L,-2,k);};
    bind("menu",menuState); bind("probe",call<effects::Mode::probe>); bind("apply",call<effects::Mode::apply>);
    bind("show",call<effects::Mode::show>); bind("hide",call<effects::Mode::hide>);
    bind("partial",call<effects::Mode::partial>);
    bind("bgshow",call<effects::Mode::backHigh>); bind("bgpartial",call<effects::Mode::backMedium>);
    bind("restore",call<effects::Mode::restore>);bind("ms",clock_ms);bind("summary",diagnostics);bind("focus",focus);
    bind("visual",visualCall<effects::Mode::probe>); bind("front",visualCall<effects::Mode::show>);
    bind("medium",visualCall<effects::Mode::medium>); bind("low",visualCall<effects::Mode::low>);
    bind("back",visualCall<effects::Mode::apply>); bind("reset",visualCall<effects::Mode::restore>);
    bind("bghigh",visualCall<effects::Mode::backHigh>); bind("bgmedium",visualCall<effects::Mode::backMedium>);
    bind("volume",volumeCall<audio::Mode::probe>);
    bind("setvolume",volumeCall<audio::Mode::set>);
    bind("resetvolume",volumeCall<audio::Mode::reset>);
    lua_pushstring(L,"0.6.0");lua_setfield(L,-2,"version");
    return 1;
}
