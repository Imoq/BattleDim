// SPDX-License-Identifier: GPL-3.0-or-later
// x86 smoke test in its own Lua state. Uses LuaCore's exported Lua API only.
#include <cstdio>
#include <cstddef>
extern "C" {
struct lua_State;
lua_State* luaL_newstate();
void luaL_openlibs(lua_State*);
int luaL_loadfile(lua_State*,const char*);
int lua_pcall(lua_State*,int,int,int);
const char* lua_tolstring(lua_State*,int,size_t*);
void lua_close(lua_State*);
}
int main(int argc, char** argv) {
    if (argc!=2) return 2;
    auto* L=luaL_newstate(); if(!L)return 3;
    luaL_openlibs(L);
    int rc=luaL_loadfile(L,argv[1]);
    if(!rc)rc=lua_pcall(L,0,0,0);
    if(rc)std::fprintf(stderr,"%s\n",lua_tolstring(L,-1,nullptr));
    lua_close(L);
    return rc;
}
