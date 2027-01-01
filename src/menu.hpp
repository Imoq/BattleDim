// SPDX-License-Identifier: GPL-3.0-or-later
// The focused FFXI window, read in-process. Layout and menu lookup based on
// KraturLabs/XIris (GPLv3), src/native/client_discovery.cpp and game_time.cpp.
// Window key confirmed in RaraProjects/metrics, windows/menu.lua.
// This reader has no write accessors and installs no hooks.
#pragma once
#include "config146.hpp"

namespace ui {
using effects::dataRange;
enum class Menu { unknown, other, effects, misc, misc2, gameplay };
inline const char* label(Menu state) {
    if (state==Menu::gameplay) return "gameplay";
    if (state==Menu::effects) return "effects";
    if (state==Menu::misc) return "misc";
    if (state==Menu::misc2) return "misc2";
    return state==Menu::other ? "other" : "unknown";
}
constexpr int focusPattern[] = {0x8b,0x48,0x0c,0x85,0xc9,0x74,-1,0x8b,0x51,0x08,
    0x85,0xd2,0x74,-1,0x3b,0x05,-1,-1,-1,-1};
inline const BYTE* focusSlot(const BYTE* code,size_t length,uintptr_t base,size_t imageSize) {
    const auto hits=effects::findAll(code,length,focusPattern);
    if (hits.count!=1 || imageSize<sizeof(uintptr_t)) return nullptr;
    uintptr_t slot=0;
    std::memcpy(&slot,hits.items[0]+16,sizeof(slot));
    if (!slot || slot%alignof(uintptr_t) || slot<base ||
        slot-base>imageSize-sizeof(uintptr_t)) return nullptr;
    return reinterpret_cast<const BYTE*>(slot);
}
inline Menu classify(const char* id) {
    if (std::memcmp(id,"menu    ",8)) return Menu::unknown;
    if (!std::memcmp(id+8,"conf2win",8)) return Menu::gameplay;
    if (!std::memcmp(id+8,"fxfilter",8)) return Menu::effects;
    if (!std::memcmp(id+8,"conf3win",8)) return Menu::misc;
    if (!std::memcmp(id+8,"conf6win",8)) return Menu::misc2;
    // A blank, truncated or malformed resource is not evidence of another menu.
    bool padded=false;
    for (int j=8;j<16;++j) {
        const char c=id[j];
        if (c==' ') {
            if (j==8) return Menu::unknown;
            padded=true;
        } else if (padded || !((c>='a' && c<='z') || (c>='0' && c<='9') || c=='_'))
            return Menu::unknown;
    }
    return Menu::other;
}
inline Menu focused(const BYTE* slot) {
    uintptr_t window=0,definition=0;
    if (!dataRange(slot,sizeof(window))) return Menu::unknown;
    std::memcpy(&window,slot,sizeof(window));
    auto head=reinterpret_cast<const BYTE*>(window);
    if (!dataRange(head,0x74)) return Menu::unknown;
    int32_t kind=0;
    std::memcpy(&kind,head+0x10,4);
    if (kind==0xe || head[0x70]) return Menu::unknown;
    std::memcpy(&definition,head+4,sizeof(definition));
    const auto data=reinterpret_cast<const BYTE*>(definition);
    if (!dataRange(data,0x46+16)) return Menu::unknown;
    char id[16];
    std::memcpy(id,data+0x46,sizeof(id));
    return classify(id);
}
// api.info is only set after the existing client build and section checks.
// Find the slot once on the first menu inspection. Only cache the slot,
// never a window object or the previously selected menu.
inline Menu current(const effects::Api& api) {
    if (!api.info) return Menu::unknown;
    static bool tried=false;
    static const BYTE* slot=nullptr;
    __try {
        if (!tried) {
            const auto base=reinterpret_cast<const BYTE*>(GetModuleHandleW(L"FFXiMain.dll"));
            if (!base) return Menu::unknown;
            tried=true;
            slot=focusSlot(base+0x1000,0x328d2e,reinterpret_cast<uintptr_t>(base),0xc17000);
        }
        return focused(slot);
    } __except(EXCEPTION_EXECUTE_HANDLER) { return Menu::unknown; }
}
}
