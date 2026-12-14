// feat_photomenu_binding_test: the photo menu's Advance one frame through the module's REAL Lua functions in Garry's Mod's own LuaJIT (1.0.0-beta2, lane b2-menu; sadc docs/research/gsa1_100_photo.md
// 4.12, 10 MN5; gsa1_100_b2.md 4.2 b2-menu, 8.1, 8.2 item 7: beta 1's lesson, beta 1 passed every stand-in test and was broken in the game).
//
//   feat_photomenu_binding_test [--gdi GAME.gdi] [--bsp gm_construct.bsp] [--module gmcl_gsa1_win64.dll] [--skip-pair]
//
// THIS TEST loads Garry's Mod's bin/win64/lua_shared.dll read-only (tests/luajit_base.hpp), opens the module in a real LuaJIT state (gmod13_open: the module's own gsa1 table) and runs
// tests/feat_photomenu_real.lua there, which takes the menu's own plan of a press from the addon's feat/sh_photomenu.lua (PM.StepPlan, loaded from addon/lua as it ships) and makes the calls
// feat/cl_photomenu.lua makes for it on real worlds of the disc: gsa1.SetSilent(id, true), one gsa1.Tick of 1/30 s with a still pad, gsa1.Render(id, 0.5), then (id, 1) at the next press,
// gsa1.SetSilent(id, false). Each stepped world has a twin ticked one ordinary pair with the same still pad; the script checks, with plain Sonic, Mecha Sonic (feat/sh_skins.lua's entry) and a
// custom skin made from numbers (no byte of a game or a mod):
//   * the stepped world's Dreamcast RAM (16 MB, read here through libsa1's own world reader) equals its twin's, word for word, after the two presses (the step is one ordinary pair: no game
//     logic, nothing a reference world does); a third twin whose pair is skipped differs (the comparison has teeth);
//   * the picture at alpha 0.5 is the one the ordinary path draws between the same two pairs (gsa1.EmitBatch's vertex stream equal to the twin's at 0.5: the plain lerp beta 1b2 makes), lies between
//     the pictures at 0 and 1, and the picture at 1 is the twin's at 1;
//   * the silent switch answers around the step with its counts and changes nothing of the game.
// THE NEGATIVE CONTROLS: --module beta 1b2's DLL (g-sa1/build/release_1.0.0-beta1b2/gmcl_gsa1_win64.dll) has no gsa1.SetSilent and its worlds are not this process's session (no RAM to compare):
// the script fails; --skip-pair (the press's tick left out, as a broken Advance would) fails the RAM and picture checks.
// What only the game shows: the step on the screen, at the owner's frame rate, and its sounds held (the owner's checklist).
#include <chrono>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <string>
#include <thread>
#include <vector>

#include "GarrysMod/Lua/Interface.h"
#include "../src/core/config.hpp"
#include "../src/core/libsa1_internal_api.hpp"
#include "../src/core/session.hpp"
#include "../src/core/util.hpp"
#include "../src/module/gsa1_module_internal.hpp"
#include "gmod_paths.hpp"
#include "luajit_base.hpp"

extern "C" int gmod13_open(lua_State *L);
extern "C" int gmod13_close(lua_State *L);

namespace {

int g_checks = 0, g_fail = 0;

[[maybe_unused]] void check(bool ok, const std::string &what)
{
    g_checks++;
    if (!ok) {
        g_fail++;
    }
    std::printf("  %s  %s\n", ok ? "ok  " : "FAIL", what.c_str());
}

int finish()
{
    std::printf("\n%d checks, %d failed\n", g_checks, g_fail);
    return g_fail ? 1 : 0;
}

#ifdef _WIN32
using luajit::LuajitBase;
using luajit::State;

LuajitBase &lb() { return *LuajitBase::self(); }

int host_write(State *J)
{
    size_t n = 0;
    const char *s = lb().a.lua_tolstring(J, 1, &n);
    if (s) {
        std::fwrite(s, 1, n, stdout);
    }
    std::fflush(stdout);
    return 0;
}

int host_read(State *J)
{
    size_t n = 0;
    const char *p = lb().a.lua_tolstring(J, 1, &n);
    std::string data, err;
    if (!p || !gsa1::read_small_file(std::string(p, n), 512u << 20, data, err)) {
        lb().a.lua_pushnil(J);
        return 1;
    }
    lb().a.lua_pushlstring(J, data.data(), data.size());
    return 1;
}

int host_load(State *J)
{
    size_t n = 0;
    const char *src = lb().a.lua_tolstring(J, 1, &n);
    const char *name = lb().a.lua_tolstring(J, 2, nullptr);
    if (!src) {
        lb().a.lua_pushnil(J);
        return 1;
    }
    if (lb().a.luaL_loadbuffer(J, src, n, name ? name : "chunk") != 0) {
        lb().a.lua_pushnil(J);
        lb().a.lua_insert(J, -2);
        return 2;
    }
    return 1;
}

int host_sleep(State *J)
{
    double ms = lb().a.lua_tonumber(J, 1);
    std::this_thread::sleep_for(std::chrono::microseconds((long long)(ms * 1000.0)));
    return 0;
}

// the world of a character of THIS process's session (the linked module's): nullptr for an id it does not hold (and for every id when --module loaded another DLL)
sa1g_world *world_of(int32_t id)
{
    gsa1::Session *se = gsa1::mod::session();
    gsa1::Character *c = se ? se->get(id) : nullptr;
    if (!c || !se->ctx()) {
        return nullptr;
    }
    return sa1_character_world(se->ctx(), c->id);
}

// host_ram_hash(id) -> "<16 hex digits>" | nil: FNV-1a 64 over the world's 16 MB of Dreamcast RAM (guest 0x8C000000-0x8CFFFFFF), read with libsa1's own bounded reader
int host_ram_hash(State *J)
{
    sa1g_world *w = world_of((int32_t)lb().a.lua_tonumber(J, 1));
    if (!w) {
        lb().a.lua_pushnil(J);
        return 1;
    }
    uint64_t h = 1469598103934665603ull;
    for (uint32_t a = 0x8C000000u; a < 0x8C000000u + 0x01000000u; a += 4u) {
        uint32_t v = 0;
        if (sa1g_world_rd32(w, a, &v) != 0) {
            break;
        }
        for (int k = 0; k < 4; k++) {
            h ^= (v >> (8 * k)) & 0xFFu;
            h *= 1099511628211ull;
        }
    }
    char buf[32];
    std::snprintf(buf, sizeof buf, "%016llx", (unsigned long long)h);
    lb().a.lua_pushstring(J, buf);
    return 1;
}

// host_ram_diff(a, b) -> words that differ, the first differing guest address | nil: the two worlds' RAM word for word
int host_ram_diff(State *J)
{
    sa1g_world *wa = world_of((int32_t)lb().a.lua_tonumber(J, 1));
    sa1g_world *wb = world_of((int32_t)lb().a.lua_tonumber(J, 2));
    if (!wa || !wb) {
        lb().a.lua_pushnil(J);
        return 1;
    }
    double n = 0;
    uint32_t first = 0;
    for (uint32_t a = 0x8C000000u; a < 0x8C000000u + 0x01000000u; a += 4u) {
        uint32_t va = 0, vb = 0;
        if (sa1g_world_rd32(wa, a, &va) != 0 || sa1g_world_rd32(wb, a, &vb) != 0) {
            break;
        }
        if (va != vb) {
            if (n == 0) {
                first = a;
            }
            n += 1;
        }
    }
    lb().a.lua_pushnumber(J, n);
    lb().a.lua_pushnumber(J, (double)first);
    return 2;
}
#endif

}  // namespace

int main(int argc, char **argv)
{
    std::setvbuf(stdout, nullptr, _IONBF, 0);
    std::printf("G-SA1 feat_photomenu_binding_test\n");
    std::string gdi, bsp = gsa1_garrysmod_dir()[0] ? std::string(gsa1_garrysmod_dir()) + "\\maps\\gm_construct.bsp" : std::string();
    std::string module_dll;     // --module DLL: a BUILT G-SA1 module of this project instead of the linked one (the negative control: beta 1b2's frozen copy)
    bool skip_pair = false;     // --skip-pair: the press's tick left out (the negative control of a broken Advance)
    if (const char *e = std::getenv("SA1_TEST_GDI")) gdi = e;
    for (int i = 1; i < argc; i++) {
        std::string a = argv[i];
        if (a == "--skip-pair") skip_pair = true;
        else if (i + 1 < argc && a == "--gdi") gdi = argv[++i];
        else if (i + 1 < argc && a == "--bsp") bsp = argv[++i];
        else if (i + 1 < argc && a == "--module") module_dll = argv[++i];
    }
#ifndef _WIN32
    (void)skip_pair;
    std::printf("  info  Garry's Mod's lua_shared.dll is a Windows DLL: this test runs on Windows\n");
    return finish();
#else
    std::string dll;
    if (const char *e = std::getenv("GMOD_LUA_SHARED")) dll = e;
    char buf[1100];
    if (dll.empty() && gsa1_garrysmod_rel(buf, sizeof buf, 1, "bin\\win64\\lua_shared.dll")) dll = buf;
    if (dll.empty() || !gsa1::file_exists(dll)) {
        std::printf("SKIP the real binding: Garry's Mod's lua_shared.dll is not here (%s): set GMOD_LUA_SHARED or GARRYSMOD_DIR\n", dll.c_str());
        return finish();
    }
    // where the sources are: <g-sa1>/build/<target>/this.exe
    std::string self = gsa1::parent_dir(argv[0]);
    std::string root = gsa1::parent_dir(gsa1::parent_dir(self.empty() ? std::string(".") : self));
    char full[4096];
    if (GetFullPathNameA(root.empty() ? "." : root.c_str(), sizeof full, full, nullptr)) root = full;
    std::string tests = gsa1::join_path(root, "tests");
    std::string script = gsa1::join_path(tests, "feat_photomenu_real.lua");
    std::string addon_lua = gsa1::join_path(gsa1::join_path(root, "addon"), "lua");
    check(gsa1::file_exists(script) && gsa1::file_exists(gsa1::join_path(addon_lua, "gsa1\\feat\\sh_photomenu.lua")),
          "the script and the addon's feat/sh_photomenu.lua: " + script);

    // the module's config in a scratch APPDATA (as every binding test)
    std::string fake_appdata = gsa1::join_path(self.empty() ? "." : self, "feat_photomenu_appdata");
    GetFullPathNameA(fake_appdata.c_str(), sizeof full, full, nullptr);
    fake_appdata = full;
    SetEnvironmentVariableW(L"APPDATA", gsa1::widen(fake_appdata).c_str());
    std::string err;
    if (!gdi.empty()) {
        gsa1::make_dirs(fake_appdata);
        gsa1::Config cfg;
        cfg.disc = gdi;
        check(gsa1::save_config(cfg, err), "the config in the scratch APPDATA (" + err + ")");
    }

    static LuajitBase base;
    bool loaded = base.load(dll, err);
    check(loaded, "Garry's Mod's LuaJIT, loaded read-only: " + dll + (loaded ? "" : " (" + err + ")"));
    if (!loaded || !base.open()) {
        check(false, "a LuaJIT state");
        return finish();
    }
    base.global_fn("host_write", host_write);
    base.global_fn("host_read", host_read);
    base.global_fn("host_load", host_load);
    base.global_fn("host_sleep", host_sleep);
    base.global_fn("host_ram_hash", host_ram_hash);
    base.global_fn("host_ram_diff", host_ram_diff);
    luajit::Api &a = base.a;
    State *J = base.main;
    a.lua_createtable(J, 0, 8);
    a.lua_pushstring(J, gdi.c_str());
    a.lua_setfield(J, -2, "gdi");
    a.lua_pushstring(J, bsp.c_str());
    a.lua_setfield(J, -2, "bsp");
    a.lua_pushstring(J, root.c_str());
    a.lua_setfield(J, -2, "root");
    a.lua_pushstring(J, tests.c_str());
    a.lua_setfield(J, -2, "tests");
    a.lua_pushstring(J, addon_lua.c_str());
    a.lua_setfield(J, -2, "addon_lua");
    a.lua_pushboolean(J, skip_pair ? 1 : 0);
    a.lua_setfield(J, -2, "skip_pair");
    a.lua_pushboolean(J, module_dll.empty() ? 0 : 1);
    a.lua_setfield(J, -2, "other_module");
    a.lua_setfield(J, luajit::kGlobals, "HOST");

    int (*open_fn)(lua_State *) = gmod13_open;
    int (*close_fn)(lua_State *) = gmod13_close;
    if (!module_dll.empty()) {
        HMODULE m = LoadLibraryW(gsa1::widen(module_dll).c_str());
        *(FARPROC *)&open_fn = m ? GetProcAddress(m, "gmod13_open") : nullptr;
        *(FARPROC *)&close_fn = m ? GetProcAddress(m, "gmod13_close") : nullptr;
        std::printf("  info  the module under test: %s (not the linked one: its worlds are not this process's session, host_ram_hash answers nil)\n", module_dll.c_str());
        if (!open_fn || !close_fn) {
            check(false, "load " + module_dll);
            return finish();
        }
    }
    int rc = base.call_module(open_fn);
    a.lua_getfield(J, luajit::kGlobals, "gsa1");
    bool has_gsa1 = a.lua_type(J, -1) == 5;
    a.lua_settop(J, 0);
    check(rc == 0 && has_gsa1, "gmod13_open in Garry's Mod's LuaJIT: the module's gsa1 table is a real Lua table");

    std::string src;
    if (!gsa1::read_small_file(script, 4u << 20, src, err)) {
        check(false, "read " + script + " (" + err + ")");
    } else if (a.luaL_loadbuffer(J, src.data(), src.size(), "@feat_photomenu_real.lua") != 0 || a.lua_pcall(J, 0, 2, 0) != 0) {
        size_t n = 0;
        const char *m = a.lua_tolstring(J, -1, &n);
        check(false, std::string("the script ran: ") + (m ? std::string(m, n) : "?"));
    } else {
        int lc = (int)a.lua_tonumber(J, -2), lf = (int)a.lua_tonumber(J, -1);
        g_checks += lc;
        g_fail += lf;
        std::printf("  info  the script: %d checks, %d failed; %llu calls of the module's functions through LuaJIT\n", lc, lf, (unsigned long long)base.calls);
        check(lc > 0, "the script made its checks");
    }
    a.lua_settop(J, 0);
    base.call_module(close_fn);
    base.close();
    return finish();
#endif
}
