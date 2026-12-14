// feat_cast_binding_test: the feature "cast" through the module's REAL Lua functions in Garry's Mod's own LuaJIT (1.0.0-beta2, lane b2-p2-module:
// sadc docs/research/gsa1_100_photo.md 4.5, 4.12, 6.2, 8.2; gsa1_100_b2.md 4.2, M-16, 8.2 item 7).
//
//   feat_cast_binding_test [--gdi GAME.gdi] [--module gmcl_gsa1_win64.dll] [--dump FILE] [--against FILE]
//
// Beta 1 passed every stand-in and was broken in the game, so this test loads Garry's Mod's bin/win64/lua_shared.dll read-only
// (tests/luajit_base.hpp), opens the module in a real LuaJIT state (gmod13_open: the module's own gsa1 table) and runs tests/feat_cast_real.lua there.
// With the disc that script makes characters on a flat floor and drives the module's real calls (feat_cast_real.lua's header lists every check):
// a made-up .saanim built from photo 6.2's layout by the script itself (never a mod's or Meme Maker 2's file) loaded by gsa1.MotionLoad, a three-step
// gsa1.EmoteQueue on a real world, gsa1.CastDrawTransform on the real gsa1.PrepareView / EmitBatch and on the native path (gsa1.DrawBatchNative into
// tests/nativemesh_fake.hpp's recording fake of the game's mesh, where this build has it), the identity when unset for Sonic, Metal Sonic, Mecha
// Sonic and a file skin made from numbers, gsa1.SetSilent dropping one-shots on the real mixer path, and the module's self-check lines.
// NEGATIVE CONTROLS: the script checks that its own transform and identity checks fail on untransformed / transformed data; and --module with
// beta 1b2's frozen DLL (g-sa1/build/release_1.0.0-beta1b2/gmcl_gsa1_win64.dll, no feature "cast") must fail this test.
// --dump FILE writes the untransformed batches' vertex hashes of Sonic, Metal Sonic, Mecha Sonic and the file skin; --against FILE (another build's
// dump) compares them: plain Sonic's, Metal's and Mecha's byte for byte (S-GOLD on the module side; the file skin's is information only: beta 1c's
// lanes change file skins on purpose).
// What only the game shows: Source's own drawing of the moved meshes, the sun shadow (it does not follow the transform), the sounds heard.
#include <chrono>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <memory>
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

// the native path's recording fake (one of the withheld files: the public build has neither it nor the native path)
#if defined(_WIN32) && __has_include("nativemesh_fake.hpp") && __has_include("../src/core/native_mesh.hpp")
#include "nativemesh_fake.hpp"
#define GSA1_CAST_NATIVE 1
#endif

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

std::vector<sa1_collision_tri> flat_floor(float half)
{
    std::vector<sa1_collision_tri> out;
    const float tile = 256.0f;
    for (float x = -half; x < half - 0.5f; x += tile) {
        for (float y = -half; y < half - 0.5f; y += tile) {
            const float p[4][3] = {{x, y, 0.0f}, {x + tile, y, 0.0f}, {x + tile, y + tile, 0.0f}, {x, y + tile, 0.0f}};
            sa1_collision_tri a, b;
            std::memset(&a, 0, sizeof a);
            std::memset(&b, 0, sizeof b);
            std::memcpy(a.v[0], p[0], 12);
            std::memcpy(a.v[1], p[1], 12);
            std::memcpy(a.v[2], p[2], 12);
            std::memcpy(b.v[0], p[0], 12);
            std::memcpy(b.v[1], p[2], 12);
            std::memcpy(b.v[2], p[3], 12);
            a.surface = b.surface = SA1_SURFACE_SOLID;
            out.push_back(a);
            out.push_back(b);
        }
    }
    return out;
}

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

int host_writefile(State *J)
{
    size_t np = 0, nd = 0;
    const char *p = lb().a.lua_tolstring(J, 1, &np);
    const char *d = lb().a.lua_tolstring(J, 2, &nd);
    bool ok = false;
    if (p && d) {
        FILE *f = std::fopen(std::string(p, np).c_str(), "wb");
        if (f) {
            ok = std::fwrite(d, 1, nd, f) == nd;
            ok = std::fclose(f) == 0 && ok;
        }
    }
    lb().a.lua_pushboolean(J, ok ? 1 : 0);
    return 1;
}

int host_sleep(State *J)
{
    double ms = lb().a.lua_tonumber(J, 1);
    std::this_thread::sleep_for(std::chrono::microseconds((long long)(ms * 1000.0)));
    return 0;
}

// a flat SOLID floor at z 0 under the characters (the linked module's session; false with --module: that module has its own)
int host_flat_floor(State *J)
{
    gsa1::Session *se = gsa1::mod::session();
    std::string err;
    bool ok = se && se->set_world(flat_floor(4096.0f), err);
    lb().a.lua_pushboolean(J, ok ? 1 : 0);
    lb().a.lua_pushstring(J, err.c_str());
    return 2;
}

#if defined(GSA1_CAST_NATIVE)
// the native path: a fresh recording fake of the game's material system for each draw (as feat_nativemesh_binding_test does)
nmfake::Scenario g_scenario;
std::unique_ptr<nmfake::Fake> g_nm;
gsa1::nm::Lookup g_lookup;

int host_native_reset(State *J)
{
    g_nm = std::make_unique<nmfake::Fake>(g_scenario);
    g_lookup = g_nm->lookup();
    gsa1::nm::engine().set_lookup(&g_lookup);
    lb().a.lua_pushboolean(J, 1);
    return 1;
}

// what the fake's mesh received: { positions x, y, z, ... }, { normals ... } (nil, nil before a draw)
int host_native_take(State *J)
{
    if (!g_nm) {
        lb().a.lua_pushnil(J);
        lb().a.lua_pushnil(J);
        return 2;
    }
    const std::vector<float> *v[2] = {&g_nm->pos, &g_nm->nrm};
    for (int k = 0; k < 2; k++) {
        lb().a.lua_createtable(J, (int)v[k]->size(), 0);
        for (size_t i = 0; i < v[k]->size(); i++) {
            lb().a.lua_pushnumber(J, (double)(*v[k])[i]);
            lb().a.lua_rawseti(J, -2, (int)i + 1);
        }
    }
    return 2;
}
#endif
#endif

}  // namespace

int main(int argc, char **argv)
{
    std::setvbuf(stdout, nullptr, _IONBF, 0);
    std::printf("G-SA1 feat_cast_binding_test\n");
    std::string gdi, dump, against;
    // gm_construct of the Garry's Mod install (read only): the world of the comparison scenes, the same in another module's run
    std::string bsp = gsa1_garrysmod_dir()[0] ? std::string(gsa1_garrysmod_dir()) + "\\maps\\gm_construct.bsp" : std::string();
    std::string module_dll;    // --module DLL: a BUILT G-SA1 module instead of the linked one (the negative control: beta 1b2's frozen copy)
    if (const char *e = std::getenv("SA1_TEST_GDI")) gdi = e;
    for (int i = 1; i + 1 < argc; i++) {
        if (std::string(argv[i]) == "--gdi") gdi = argv[++i];
        else if (std::string(argv[i]) == "--module") module_dll = argv[++i];
        else if (std::string(argv[i]) == "--dump") dump = argv[++i];
        else if (std::string(argv[i]) == "--against") against = argv[++i];
        else if (std::string(argv[i]) == "--bsp") bsp = argv[++i];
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
    std::string tests = gsa1::join_path(root, "tests");
    std::string script = gsa1::join_path(tests, "feat_cast_real.lua");
    std::string addon_lua = gsa1::join_path(gsa1::join_path(root, "addon"), "lua");
    std::string skins = gsa1::join_path(gsa1::join_path(gsa1::join_path(addon_lua, "gsa1"), "feat"), "sh_skins.lua");
    check(gsa1::file_exists(script) && gsa1::file_exists(skins), "the script and the addon's feat/sh_skins.lua: " + script + ", " + skins);

    // the module's config in a scratch APPDATA (as every binding test)
    std::string fake_appdata = gsa1::join_path(self.empty() ? "." : self, "feat_cast_appdata");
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
    base.global_fn("host_flat_floor", host_flat_floor);
    base.global_fn("host_writefile", host_writefile);
    bool native = false;
#if defined(GSA1_CAST_NATIVE)
    native = module_dll.empty();      // (another module's native path has its own engine: the fake reaches only the linked one)
    if (native) {
        base.global_fn("host_native_reset", host_native_reset);
        base.global_fn("host_native_take", host_native_take);
    }
#endif
    luajit::Api &a = base.a;
    State *J = base.main;
    a.lua_createtable(J, 0, 8);
    a.lua_pushstring(J, gdi.c_str());
    a.lua_setfield(J, -2, "gdi");
    a.lua_pushstring(J, skins.c_str());
    a.lua_setfield(J, -2, "skins");
    a.lua_pushstring(J, bsp.c_str());
    a.lua_setfield(J, -2, "bsp");
    a.lua_pushstring(J, dump.c_str());
    a.lua_setfield(J, -2, "dump");
    a.lua_pushstring(J, against.c_str());
    a.lua_setfield(J, -2, "against");
    a.lua_pushboolean(J, native ? 1 : 0);
    a.lua_setfield(J, -2, "native");
    a.lua_pushboolean(J, module_dll.empty() ? 0 : 1);
    a.lua_setfield(J, -2, "other_module");
    a.lua_setfield(J, luajit::kGlobals, "HOST");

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
    } else if (a.luaL_loadbuffer(J, src.data(), src.size(), "@feat_cast_real.lua") != 0 || a.lua_pcall(J, 0, 2, 0) != 0) {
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
#if defined(GSA1_CAST_NATIVE)
    gsa1::nm::engine().set_lookup(nullptr);
    g_nm.reset();
#endif
    base.close();
    return finish();
#endif
}
