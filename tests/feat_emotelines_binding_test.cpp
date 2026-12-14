// feat_emotelines_binding_test: the cutscenes' lines through the module's REAL Lua functions in Garry's Mod's own LuaJIT (G-SA1 1.0.0-beta2, lane
// b2-wheel; sadc docs/research/emotes_ev.md 16.3.5-16.3.7, 16.6 H5; gsa1_100_b2.md M-16, 8.2 item 7: the beta-1 lesson).
//
//   feat_emotelines_binding_test [--gdi GAME.gdi] [--module gmcl_gsa1_win64.dll]
//
// --module: a built G-SA1 module of this project in place of the linked one (by hand, the negative control: build/release_1.0.0-beta1b2's copy has no
// gsa1.EmoteLinesLoad / EmoteLines / EmoteLine and fails every check of the script). build.py --test runs the linked module.
// THIS TEST loads Garry's Mod's bin/win64/lua_shared.dll read-only (as tests/lua_host.c does; GMOD_LUA_SHARED overrides the path), opens the module in a real
// LuaJIT state through tests/luajit_base.hpp (gmod13_open: the module's own gsa1 table) and runs tests/feat_emotelines_real.lua there: with the disc, the
// module's EmoteLinesLoad / EmoteLines / EmoteLine / EmoteLinesInfo before and after a load (the short form at most 28 characters, cut at a word end), the
// catalogue's line beside each cutscene animation (EmoteList), and THE ADDON'S OWN feat/sh_wheel.lua and feat/cl_wheel.lua on those real answers: the
// background reading of Sonic's cutscenes and the session log's self-check line "cutscene lines: N of M cutscenes read for Sonic (English), D bytes
// dropped" filled at run time. No line of the game's text is printed, written or kept by this test: it compares lengths, counts and characters in memory.
// What only the game shows: the lines on the Emote wheel page (Garry's Mod's own fonts and menus).
#include <chrono>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <string>
#include <thread>
#include <vector>

#include "GarrysMod/Lua/Interface.h"
#include "../src/core/config.hpp"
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

// the script's helpers (raw C functions of the test, not the module's)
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
    if (!p || !gsa1::read_small_file(std::string(p, n), 64u << 20, data, err)) {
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

// seconds on a steady clock (the wheel's SysTime stand-in)
int host_now(State *J)
{
    static const auto t0 = std::chrono::steady_clock::now();
    lb().a.lua_pushnumber(J, std::chrono::duration<double>(std::chrono::steady_clock::now() - t0).count());
    return 1;
}
#endif

}  // namespace

int main(int argc, char **argv)
{
    std::setvbuf(stdout, nullptr, _IONBF, 0);
    std::printf("G-SA1 feat_emotelines_binding_test\n");
    std::string gdi;
    std::string module_dll;     // --module DLL: a BUILT G-SA1 module of this project instead of the linked one (the negative control: beta 1b2's frozen copy)
    if (const char *e = std::getenv("SA1_TEST_GDI")) gdi = e;
    for (int i = 1; i + 1 < argc; i++) {
        if (std::string(argv[i]) == "--gdi") gdi = argv[++i];
        else if (std::string(argv[i]) == "--module") module_dll = argv[++i];
        else if (std::string(argv[i]) == "--bsp") ++i;       // (build.py passes no --bsp to feature tests; taken all the same)
    }
#ifndef _WIN32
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
    std::string script = gsa1::join_path(gsa1::join_path(root, "tests"), "feat_emotelines_real.lua");
    std::string feat = gsa1::join_path(gsa1::join_path(gsa1::join_path(gsa1::join_path(root, "addon"), "lua"), "gsa1"), "feat");
    std::string wsh = gsa1::join_path(feat, "sh_wheel.lua"), wcl = gsa1::join_path(feat, "cl_wheel.lua");
    check(gsa1::file_exists(script) && gsa1::file_exists(wsh) && gsa1::file_exists(wcl),
          "the script and the addon's feat/sh_wheel.lua and feat/cl_wheel.lua: " + script + ", " + wsh + ", " + wcl);

    // the module's config in a scratch APPDATA (as every binding test)
    std::string fake_appdata = gsa1::join_path(self.empty() ? "." : self, "feat_emotelines_appdata");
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
    base.global_fn("host_now", host_now);
    luajit::Api &a = base.a;
    State *J = base.main;
    a.lua_createtable(J, 0, 4);
    a.lua_pushstring(J, gdi.c_str());
    a.lua_setfield(J, -2, "gdi");
    a.lua_pushstring(J, wsh.c_str());
    a.lua_setfield(J, -2, "wheel_sh");
    a.lua_pushstring(J, wcl.c_str());
    a.lua_setfield(J, -2, "wheel_cl");
    a.lua_setfield(J, luajit::kGlobals, "EMOTELINES");

    int (*open_fn)(lua_State *) = gmod13_open;
    int (*close_fn)(lua_State *) = gmod13_close;
    if (!module_dll.empty()) {
        HMODULE m = LoadLibraryW(gsa1::widen(module_dll).c_str());
        *(FARPROC *)&open_fn = m ? GetProcAddress(m, "gmod13_open") : nullptr;
        *(FARPROC *)&close_fn = m ? GetProcAddress(m, "gmod13_close") : nullptr;
        std::printf("  info  the module under test: %s (not the linked one)\n", module_dll.c_str());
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
    } else if (a.luaL_loadbuffer(J, src.data(), src.size(), "@feat_emotelines_real.lua") != 0 || a.lua_pcall(J, 0, 2, 0) != 0) {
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