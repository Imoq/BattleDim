// SPDX-License-Identifier: GPL-3.0-or-later
// Adapted for a 32-bit Windower graphics experiment by Teo (ChatGPT), 2026.
// FFXI configuration ABI, entry layout and lookup patterns adapted from
// Config by atom0s, Copyright (c) 2025 Ashita Development Team.
// https://github.com/AshitaXI/Ashita-v4beta/tree/main/addons/config
// No warranty. See LICENSE. No executable patch, hook, background worker or file writes.
#pragma once
#define WIN32_LEAN_AND_MEAN
#define NOMINMAX
#include <windows.h>
#include <cstdint>
#include <cstring>

namespace effects {
constexpr int id = 146, allCategories = 0x1fffe, camera = 0x20000, maxMask = 0x3ffff;
// Filter party/non-party actions aimed at monsters or other players.
// Preserve actions by the local player, by monsters, or aimed at the local player.
constexpr int otherActions = 0x01c00 | 0x1c000;
constexpr int partial(int original) { return (original & camera) | otherActions; }
constexpr int dim(int original) { return (original & camera) | allCategories; }
static_assert(sizeof(void*) == 4, "Requires Windower x86");
struct Entry {
    uintptr_t vtable;
    int key, value, kind;
    char polName[8];
    int minValue, maxValue, initial;
    uintptr_t callbacks;
    int flags;
};
static_assert(sizeof(Entry)==44);
using Change = int (__cdecl*)(int,int);
using Info = const Entry* (__fastcall*)(void*,void*,int);
struct Api { Change set; Info info; void** owner; };
struct Counts { unsigned reads=0, writes=0, metadata=0, pairs=0; };
inline Counts counts{};

// Only search the loaded client's .text for these three config functions.
// Never use partial results or the first of multiple matches.
constexpr int G[] = {0x8b,0x0d,-1,-1,-1,-1,0x85,0xc9,0x74,-1,0x8b,0x44,0x24,0x04,0x50,0xe8,-1,-1,-1,-1,0xc3,0x83,0xc8,0xff,0xc3};
constexpr int S[] = {0x8b,0x0d,-1,-1,-1,-1,0x85,0xc9,0x74,-1,0x8b,0x44,0x24,0x08,0x8b,0x54,0x24,0x04,0x50,0x52,0xe8,-1,-1,-1,-1,0xc3,0x83,0xc8,0xff,0xc3};
constexpr int I[] = {0x8b,0x49,0x04,0x85,0xc9,0x74,0x10,0x8b,0x44,0x24,0x04,0x8d,0x14,0x80,0x8d,0x04,0x50,0x8d,0x04,0x81,0xc2,0x04,0x00,0x33,0xc0,0xc2,0x04,0x00};
// The two G wrappers are evidence of a common config object only.
// Neither is converted to a function pointer or called. Like Config's
// /config info command, read m_configValue from the verified entry.
struct Hits {
    static constexpr unsigned cap=64;
    const BYTE* items[cap]{};
    unsigned count=0;
};
template<size_t N>
inline Hits findAll(const BYTE* p, size_t n, const int (&sig)[N]) {
    Hits r{};
    if(n<N) return r;
    for (size_t i=0;i<=n-N;++i) {
        if (p[i]!=sig[0]) continue;
        size_t j=1;
        for (;j<N;++j) if(sig[j]>=0 && p[i+j]!=sig[j]) break;
        if(j==N) { if(r.count<Hits::cap) r.items[r.count]=p+i; ++r.count; }
    }
    return r;
}
struct Lookup {const BYTE *set=nullptr, *info=nullptr;};
inline const char* resolve(const BYTE* text,size_t len,Lookup& result,Counts& c) {
    const auto g=findAll(text,len,G), s=findAll(text,len,S), i=findAll(text,len,I);
    c={g.count,s.count,i.count,0};
    result={};
    if(!g.count) return "get-missing";
    if(!s.count) return "set-missing";
    if(!i.count) return "info-missing";
    if(i.count!=1) return "info-ambiguous";
    if(s.count!=1) return "set-ambiguous";
    if(g.count!=2) return "other-layout";
    for(unsigned a=0;a<g.count;++a) {
        if(std::memcmp(g.items[a]+2,s.items[0]+2,sizeof(void*))==0) ++c.pairs;
    }
    if(c.pairs!=g.count) return "owner-mismatch";
    result={s.items[0],i.items[0]};
    return nullptr;
}
inline bool dataRange(const void* p,size_t n) {
    MEMORY_BASIC_INFORMATION q{};
    if (!p || !VirtualQuery(p,&q,sizeof(q)) || q.State!=MEM_COMMIT ||
        (q.Protect&(PAGE_GUARD|PAGE_NOACCESS))) return false;
    const auto off=reinterpret_cast<uintptr_t>(p)-reinterpret_cast<uintptr_t>(q.BaseAddress);
    return off<=q.RegionSize && n<=q.RegionSize-off;
}
inline bool valid(const Entry& e) {
    return e.key==id && e.kind==4 && e.minValue==0 && e.maxValue==-1 &&
           e.initial==0 && e.value>=0 && e.value<=0x3ffff;
}
inline const char* locate(Api& api) {
    auto base=reinterpret_cast<BYTE*>(GetModuleHandleW(L"FFXiMain.dll"));
    if (!base) return "no-ffxi";
    auto d=reinterpret_cast<IMAGE_DOS_HEADER*>(base);
    if (d->e_magic!=IMAGE_DOS_SIGNATURE || d->e_lfanew<0 || d->e_lfanew>4096) return "bad-image";
    auto h=reinterpret_cast<IMAGE_NT_HEADERS32*>(base+d->e_lfanew);
    // This pilot accepts only the client build checked on the December 2026 test system.
    if (h->Signature!=IMAGE_NT_SIGNATURE || h->FileHeader.Machine!=IMAGE_FILE_MACHINE_I386 ||
        h->FileHeader.TimeDateStamp!=0x6b113b4b || h->OptionalHeader.SizeOfImage!=0xc17000 ||
        h->FileHeader.NumberOfSections!=7) return "other-build";
    auto t=IMAGE_FIRST_SECTION(h);
    if (std::memcmp(t->Name,".text",5) || t->VirtualAddress!=0x1000 ||
        t->Misc.VirtualSize!=0x328d2e || !(t->Characteristics&IMAGE_SCN_MEM_EXECUTE)) return "other-layout";
    auto text=base+t->VirtualAddress;
    const auto len=t->Misc.VirtualSize;
    Lookup lookup{};
    if(auto error=resolve(text,len,lookup,counts)) return error;
    void** owner=nullptr;
    std::memcpy(&owner,lookup.set+2,sizeof owner);
    if (reinterpret_cast<uintptr_t>(owner)<reinterpret_cast<uintptr_t>(base) ||
        reinterpret_cast<uintptr_t>(owner)-reinterpret_cast<uintptr_t>(base)>h->OptionalHeader.SizeOfImage-sizeof(void*) ||
        !dataRange(owner,sizeof(void*))) return "config-object-unverified";
    api.owner=owner;
    api.info=reinterpret_cast<Info>(lookup.info);
    api.set=reinterpret_cast<Change>(lookup.set);
    return nullptr;
}

inline const char* read(Api& api, int& v) {
    if(!api.info) { auto e=locate(api); if(e) return e; }
    if(!dataRange(api.owner,4) || !dataRange(*api.owner,8)) return "config-unavailable";
    const Entry* entry=api.info(*api.owner,nullptr,id);
    if(!dataRange(entry,sizeof(Entry))) return "no-entry";
    // One coherent snapshot of the entry. No generic getter is linked.
    const Entry e=*entry;
    if(e.key!=id) return "wrong-key";
    if(e.kind!=4) return "wrong-type";
    if(!valid(e)) return "wrong-range";
    v=e.value;
    return nullptr;
}
enum class Focus { unknown, front, back };
inline Focus whichWindow() {
    DWORD pid=0;
    auto h=GetForegroundWindow();
    if(!h || !GetWindowThreadProcessId(h,&pid) || !pid) return Focus::unknown;
    return pid==GetCurrentProcessId()?Focus::front:Focus::back;
}
// Equal targets in front and behind still require distinct focus checks.
enum class Mode { probe, apply, show, restore, hide, partial, medium, low, backHigh, backMedium };
constexpr Focus requiredFocus(Mode op) {
    if (op==Mode::apply || op==Mode::backHigh || op==Mode::backMedium) return Focus::back;
    if (op==Mode::show || op==Mode::hide || op==Mode::partial || op==Mode::medium || op==Mode::low) return Focus::front;
    return Focus::unknown;
}
constexpr int visible(int original) { return original & camera; }
// Targets are derived from the session's initial config. Only Effects is
// writable. The previous mask is checked again immediately before any write.
inline const char* action(Api& api,Mode op,int& value,Focus focus,int original,int expected,bool* called=nullptr) {
    if (called) *called=false;
    if (op!=Mode::probe && op!=Mode::show && op!=Mode::hide && op!=Mode::partial &&
        op!=Mode::backHigh && op!=Mode::backMedium &&
        op!=Mode::apply && op!=Mode::restore) return "invalid-operation";
    auto error=read(api,value);
    if (error || op==Mode::probe) return error;
    if (!api.set) return "no-verified-setter";
    if (original<0 || original>maxMask) return "invalid-original";
    if (expected!=original && expected!=dim(original) && expected!=visible(original) &&
        expected!=partial(original)) return "invalid-expected";
    if (op!=Mode::restore && focus!=requiredFocus(op)) return "focus-changed";
    if (op==Mode::restore && value==original) return nullptr;
    if (value!=expected) return "value-conflict";
    const int wanted=op==Mode::restore ? original :
                     (op==Mode::show || op==Mode::backHigh) ? visible(original) :
                     (op==Mode::partial || op==Mode::backMedium) ? partial(original) : dim(original);
    if (value==wanted) return nullptr;
    if (called) *called=true;
    const int ret=api.set(id,wanted);
    if (auto err=read(api,value)) return err;
    if (ret == -1 && value!=wanted) return "setter-failed";
    return value==wanted?nullptr:"readback-failed";
}
inline const char* guarded(Api& api,Mode op,int& value,int original,int expected,bool& called) {
    __try {
        const Focus focus=requiredFocus(op)!=Focus::unknown ? whichWindow() : Focus::unknown;
        return action(api,op,value,focus,original,expected,&called);
    }
    __except(EXCEPTION_EXECUTE_HANDLER) { api=Api{}; return "native-fault"; }
}
}
