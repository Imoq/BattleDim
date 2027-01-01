// SPDX-License-Identifier: GPL-3.0-or-later
// Config entry IDs, ranges and defaults from the Ashita Config add-on by
// atom0s (Ashita Development Team). See config146.hpp for the shared ABI.
// https://github.com/AshitaXI/Ashita-v4beta/blob/f07db74aec3c5f0523386012969b0a35951374d8/addons/config/README.md
#pragma once
#include "config146.hpp"

namespace visual {
struct Setting {
    int key, low, high, initial, front, medium, back;
    constexpr bool contains(int x) const { return x>=low && x<=high; }
};
// Low in front shares the default background targets. Preserve 51 for a user's
// original model limit, but use the documented /localsettings maximum of 50.
inline constexpr Setting settings[] = {
    // key, min, max, default, high, medium, low/background
    {58,  0,  2,  0,  2,  0,  1}, // Shadows (Normal = 0, Off = 1, High = 2)
    {60, 25, 51, 50, 50, 38, 25}, // Character Models Displayed
    {62,  0, 25, 25, 25, 13,  0}, // Clipping Plane
    {63,  0,  1,  0,  0,  0,  1}, // Footstep Effects (On = 0)
    {64,  0,  3,  3,  3,  3,  0}, // Animation Frame Rate
    {200, 0,  1,  1,  1,  0,  0}, // /localsettings blureffect
    {59,  0,  1,  1,  1,  0,  0}, // Weather Effects (On = 1)
};
inline const Setting* lookup(int key) {
    for (const auto& item:settings) if (item.key==key) return &item;
    return nullptr;
}
inline const char* read(effects::Api& api,const Setting& item,int& value) {
    if (!api.info) { if (auto err=effects::locate(api)) return err; }
    if (!effects::dataRange(api.owner,sizeof(void*)) || !effects::dataRange(*api.owner,8))
        return "config-unavailable";
    const auto entry=api.info(*api.owner,nullptr,item.key);
    if (!effects::dataRange(entry,sizeof(effects::Entry))) return "no-entry";
    const effects::Entry e=*entry;
    if (e.key!=item.key) return "wrong-key";
    if (e.kind!=4) return "wrong-type";
    if (e.minValue!=item.low || e.maxValue!=item.high || e.initial!=item.initial ||
        !item.contains(e.value)) return "wrong-range";
    value=e.value;
    return nullptr;
}
inline const char* action(effects::Api& api,effects::Mode op,int key,int& value,
                          effects::Focus focus,int original,int expected,bool& called) {
    using effects::Mode;
    called=false;
    const auto item=lookup(key);
    if (!item) return "invalid-id";
    if (op==Mode::probe) return read(api,*item,value);
    if (op!=Mode::show && op!=Mode::medium && op!=Mode::low &&
        op!=Mode::backHigh && op!=Mode::backMedium &&
        op!=Mode::apply && op!=Mode::restore) return "invalid-operation";
    if (!item->contains(original)) return "invalid-original";
    if (expected!=original && expected!=item->front && expected!=item->medium &&
        expected!=item->back) return "invalid-expected";
    if (auto err=read(api,*item,value)) return err;
    if (!api.set) return "no-verified-setter";
    if (op!=Mode::restore && focus!=effects::requiredFocus(op)) return "focus-changed";
    if (op==Mode::restore && value==original) return nullptr;
    if (value!=expected) return "value-conflict";
    const int target=op==Mode::restore ? original :
                     (op==Mode::show || op==Mode::backHigh) ? item->front :
                     (op==Mode::medium || op==Mode::backMedium) ? item->medium : item->back;
    if (value==target) return nullptr;
    called=true;
    const int ret=api.set(item->key,target);
    if (auto err=read(api,*item,value)) return err;
    if (ret==-1 && value!=target) return "setter-failed";
    return value==target ? nullptr : "readback-failed";
}
inline const char* guarded(effects::Api& api,effects::Mode op,int key,int& value,
                           int original,int expected,bool& called) {
    __try {
        const auto focus=effects::requiredFocus(op)!=effects::Focus::unknown
            ? effects::whichWindow() : effects::Focus::unknown;
        return action(api,op,key,value,focus,original,expected,called);
    }
    __except(EXCEPTION_EXECUTE_HANDLER) { api=effects::Api{}; return "native-fault"; }
}
}
