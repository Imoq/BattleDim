// SPDX-License-Identifier: GPL-3.0-or-later
// In-game Gameplay > Sound, IDs and metadata from Ashita Config by atom0s.
// https://github.com/AshitaXI/Ashita-v4beta/blob/f07db74aec3c5f0523386012969b0a35951374d8/addons/config/README.md#L31-L32
#pragma once
#include "visual.hpp"

namespace audio {
enum class Mode { probe, set, reset };
constexpr bool channel(int key) { return key==9 || key==10; } // Effects, music
constexpr bool percent(int value) { return value>=0 && value<=100; }

inline const char* action(effects::Api& api,Mode op,int key,int& value,
                          effects::Focus focus,int expected,int target,bool& called) {
    called=false;
    if (!channel(key)) return "invalid-id";
    if (op!=Mode::probe && op!=Mode::set && op!=Mode::reset) return "invalid-operation";
    if (op!=Mode::probe && !percent(expected)) return "invalid-expected";
    if (op!=Mode::probe && !percent(target)) return "invalid-target";

    // Reuse only the metadata-checked reader. No volume ID belongs to
    // visual::settings, and no graphics profile supplies a volume target.
    const visual::Setting item{key,0,100,100,0,0,0};
    if (auto err=visual::read(api,item,value)) return err;
    if (op==Mode::probe) return nullptr;
    if (!api.set) return "no-verified-setter";
    if (op==Mode::set && focus!=effects::Focus::front) return "focus-changed";
    if (op==Mode::reset && value==target) return nullptr;
    if (value!=expected) return "value-conflict";
    if (value==target) return nullptr;
    called=true;
    const int ret=api.set(key,target);
    if (auto err=visual::read(api,item,value)) return err;
    if (ret==-1 && value!=target) return "setter-failed";
    return value==target ? nullptr : "readback-failed";
}
inline const char* guarded(effects::Api& api,Mode op,int key,int& value,
                           int expected,int target,bool& called) {
    __try {
        auto focus=op==Mode::set ? effects::whichWindow() : effects::Focus::unknown;
        return action(api,op,key,value,focus,expected,target,called);
    }
    __except(EXCEPTION_EXECUTE_HANDLER) { api=effects::Api{}; return "native-fault"; }
}
}
