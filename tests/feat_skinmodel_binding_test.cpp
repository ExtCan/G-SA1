// feat_skinmodel_binding_test: custom skins (skin files and their pictures) through the module's REAL Lua functions in Garry's Mod's own LuaJIT
// (1.0.0-beta1b, lane r1b-module; sadc docs/research/gsa1_100_skins.md 3.10, 6 rows GM1 (with GM1p, GM1-S, GM1-K, MLT3) and GM3, RS2.14).
//
//   feat_skinmodel_binding_test [--gdi GAME.gdi] [--bsp gm_construct.bsp] [--module DLL]
//       the tests: tests/feat_skinmodel_real.lua in Garry's Mod's own LuaJIT with the module's real functions (GM1), then GM3 (the same calls through
//       the mock Lua stack of tests/mock_lua.hpp: every cap of src/module/skin_args.hpp). build.py --test runs this.
//       1.0.0-beta1b2 (lane jit-gsa1; sadc docs/research/gsa1_100_jitter.md 5.4): after GM1's script, tests/feat_skinsmooth_real.lua in the same state, SM1-SM4:
//       a made body worn as a custom skin, ticked and drawn as G-SA1 draws it (Tick, Render(id, -1), Batches, PrepareView, EmitBatch into a recorded
//       mesh.Position) beside plain Sonic at 60-165 Hz and uneven frame times: smoothness, the feet, the seams, the options, the new report fields and libsa1's
//       self-check lines. Beta 1b's negative control: --script tests/feat_skinsmooth_real.lua --module <beta 1b's DLL> [-- RATES] must fail it.
//       1.0.0-beta1b2 (lane jit-gsa1; the owner's log of 2026-11-21: the game stood still while nine skin folders loaded): then tests/feat_skinload_real.lua, the
//       addon's own skin load (feat/cl_skinsfile.lua's job, the module's check thread) on nine large skin folders the script makes from numbers in the made
//       folder below (host_made_data), every frame's G-SA1 work measured: none over 8 ms, the same reports as the game thread's check. fix-gsa1: each frame
//       also by the game thread's own processor time (host_cpu_ms), util.SHA256 a real hash (host_sha256: the module's own), and the check thread's idle end
//       made short for LD5 (host_setenv GSA1_CHECK_IDLE_MS).
//   feat_skinmodel_binding_test --script FILE.lua [--folder DIR] [--data DIR] [--gdi GAME.gdi] [--module DLL] [-- ARGS...]
//       THE --script MODE (r1b-module-host.done; for r1b-modloader's OFM, tests/feat_skinsmod_folder.lua, and the lanes' owner-folder checks): runs FILE.lua
//       in the same LuaJIT with the module's real functions and a READ-ONLY Garry's Mod `file` library on the "DATA" path that answers only inside the one
//       skin folder DIR (sadc/build/research/r100/r1b-module/API.md section 4). No default folder. Nothing is ever written: file.Write, Append, Delete,
//       Rename and CreateDir raise an error. EVERY open goes through one function that refuses every .dll and .exe in any case and every path the script
//       names with host_never_open (a mod's DLLFile), so a mod's program is never opened, read or run; the run ends with "program files opened: 0".
//       The names are taken as Win32 opens them (r1b-fix-module: trailing dots and spaces dropped, a ':' stream cut), and an opened file whose own final
//       name is a program's is closed unread and counted, so that last line is true; the normal run proves the rule on a made folder (host_rule_selftest).
//
// --module: a built G-SA1 module of this project in place of the linked one (by hand: the negative control, beta 1a's released DLL, has none of the new
// functions). The skin folder is read where it is (never copied); the script decides what it prints (numbers only for a third party's folder).
// What this does NOT show: Garry's Mod's own ILuaBase and file system are not these; what is drawn (render targets, materials) only the game shows.
#include <algorithm>
#include <atomic>
#include <chrono>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <map>
#include <memory>
#include <set>
#include <string>
#include <thread>
#include <vector>
#ifdef _WIN32
#include <io.h>
#endif

#include "GarrysMod/Lua/Interface.h"
#include "../src/core/config.hpp"
#include "../src/core/session.hpp"
#include "../src/core/util.hpp"
#include "../src/module/gsa1_module_internal.hpp"
#include "gmod_paths.hpp"
#include "luajit_base.hpp"
#include "mock_lua.hpp"

extern "C" int gmod13_open(lua_State *L);
extern "C" int gmod13_close(lua_State *L);
namespace gsa1 {
std::string sha256_hex(const uint8_t *data, size_t len);   // src/module/bind_skinmodel.cpp (linked: the module's objects)
}

namespace {

// (tests/mock_lua.hpp's own counters, g_checks / g_fail, count GM3's CHECKs; these count the rest)
int g_hc = 0, g_hf = 0;

[[maybe_unused]] void check(bool ok, const std::string &what)
{
    g_hc++;
    if (!ok) {
        g_hf++;
    }
    std::printf("  %s  %s\n", ok ? "ok  " : "FAIL", what.c_str());
}

int finish()
{
    std::printf("\n%d checks, %d failed\n", g_hc + g_checks, g_hf + g_fail);
    return (g_hf + g_fail) ? 1 : 0;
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

// ---- the read-only DATA path of the --script mode ------------------------------------------------------------------------------------------------
struct Data {
    std::string skin_rel;          // the skin folder as a DATA path ("gsa1/skins/sonic/<folder>"); "" none
    std::string skin_disk;         // that folder on disk
    std::string data_root;         // --data (Garry's Mod's garrysmod/data); "" none
    std::set<std::string> never;   // lower-case DATA paths never opened (host_never_open)
    std::string project;           // g-sa1 (host_read, host_list)
    uint64_t opened = 0, bytes = 0, refused = 0, program_opened = 0, outside = 0;
    std::vector<FILE *> handles;
};
Data g_data;

std::string lower(std::string s)
{
    for (char &c : s) {
        if (c >= 'A' && c <= 'Z') c = (char)(c - 'A' + 'a');
    }
    return s;
}

// '/' separators, no trailing '/', no empty part
std::string norm(const std::string &p)
{
    std::string o;
    for (char c : p) {
        char d = c == '\\' ? '/' : c;
        if (d == '/' && (o.empty() || o.back() == '/')) continue;
        o.push_back(d);
    }
    while (!o.empty() && o.back() == '/') o.pop_back();
    return o;
}

bool starts(const std::string &s, const std::string &pre) { return s.size() >= pre.size() && s.compare(0, pre.size(), pre) == 0; }

bool unsafe(const std::string &p)
{
    if (p.find(':') != std::string::npos) return true;
    std::string q = "/" + p + "/";
    return q.find("/../") != std::string::npos || q.find("/./") != std::string::npos;
}

// a path as Win32 opens it, for the program check (r1b-fix-module; r1b-verify-module's fail 1: "x.dll.", "x.dll ", "x.dll. ." and "Prog.EXE.." were
// opened and read, since Win32 drops a name's trailing dots and spaces, and "name:stream" opens a stream of the file "name"): lower case, '/' separators,
// each part cut at its first ':' and stripped of its trailing dots and spaces ("." and ".." kept as they are: disk_of's unsafe() refuses them)
std::string canon(const std::string &p)
{
    std::string n = lower(norm(p)), o, part;
    auto flush = [&]() {
        std::string q = part;
        size_t colon = q.find(':');
        if (colon != std::string::npos) q.resize(colon);
        while (!q.empty() && (q.back() == '.' || q.back() == ' ')) q.pop_back();
        if (q.empty()) q = part;
        if (!o.empty()) o.push_back('/');
        o += q;
        part.clear();
    };
    for (char c : n) {
        if (c == '/') flush();
        else part.push_back(c);
    }
    flush();
    return o;
}

bool program_suffix(const std::string &l)
{
    return l.size() >= 4 && (l.compare(l.size() - 4, 4, ".dll") == 0 || l.compare(l.size() - 4, 4, ".exe") == 0);
}

bool is_program(const std::string &dpath)
{
    std::string l = canon(dpath);
    if (program_suffix(l)) return true;
    return g_data.never.count(l) != 0;
}

// THE SECOND GUARD: the opened file's own final name (GetFinalPathNameByHandleW: a short 8.3 name or a link resolved) ends in .dll or .exe
bool handle_is_program(FILE *f)
{
    HANDLE h = f ? (HANDLE)_get_osfhandle(_fileno(f)) : INVALID_HANDLE_VALUE;
    if (h == INVALID_HANDLE_VALUE) return false;
    wchar_t w[2048];
    DWORD n = GetFinalPathNameByHandleW(h, w, 2048, FILE_NAME_NORMALIZED);
    if (n == 0 || n >= 2048) return false;
    std::string s;
    for (DWORD i = 0; i < n; i++) s.push_back(w[i] < 128 ? (char)w[i] : '_');
    return program_suffix(canon(s));
}

// a DATA path: its file on disk ("" = not answered); `ancestor`: a folder on the way to the skin folder (answered with that one name)
std::string disk_of(const std::string &dpath, bool &ancestor, std::string &next)
{
    ancestor = false;
    next.clear();
    std::string p = norm(dpath);
    if (unsafe(p)) return "";
    std::string lp = lower(p);
    if (!g_data.skin_rel.empty()) {
        std::string ls = lower(g_data.skin_rel);
        if (lp == ls || starts(lp, ls + "/")) {
            std::string rest = p.substr(ls.size());
            for (char &c : rest) if (c == '/') c = '\\';
            return g_data.skin_disk + rest;
        }
        if (lp.empty() || starts(ls, lp + "/")) {
            ancestor = true;
            size_t from = lp.empty() ? 0 : lp.size() + 1;
            size_t to = g_data.skin_rel.find('/', from);
            next = g_data.skin_rel.substr(from, to == std::string::npos ? std::string::npos : to - from);
            return "";
        }
    }
    if (g_data.skin_rel.empty() && !g_data.data_root.empty() && (lp == "gsa1/skins" || starts(lp, "gsa1/skins/"))) {
        std::string rest = p;
        for (char &c : rest) if (c == '/') c = '\\';
        return g_data.data_root + "\\" + rest;
    }
    return "";
}

bool wild(const char *pat, const char *s)
{
    for (; *pat; pat++, s++) {
        if (*pat == '*') {
            for (const char *t = s;; t++) {
                if (wild(pat + 1, t)) return true;
                if (!*t) return false;
            }
        }
        if (!*s) return false;
        char a = *pat, b = *s;
        if (a >= 'A' && a <= 'Z') a = (char)(a - 'A' + 'a');
        if (b >= 'A' && b <= 'Z') b = (char)(b - 'A' + 'a');
        if (a != '?' && a != b) return false;
    }
    return *s == 0;
}

bool ci_less(const std::string &a, const std::string &b)
{
    std::string la = lower(a), lb_ = lower(b);
    return la != lb_ ? la < lb_ : a < b;
}

const char *arg_str(State *J, int i, size_t *n = nullptr)
{
    return lb().a.lua_type(J, i) == 4 ? lb().a.lua_tolstring(J, i, n) : nullptr;
}

bool data_path_arg(State *J, int i)
{
    const char *gp = arg_str(J, i);
    return gp && std::strcmp(gp, "DATA") == 0;
}

void push_list(State *J, const std::vector<std::string> &v)
{
    luajit::Api &a = lb().a;
    a.lua_createtable(J, (int)v.size(), 0);
    for (size_t i = 0; i < v.size(); i++) {
        a.lua_pushlstring(J, v[i].data(), v[i].size());
        a.lua_rawseti(J, -2, (int)i + 1);
    }
}

// file.Find(pattern, "DATA") -> files, dirs
int f_find(State *J)
{
    std::vector<std::string> files, dirs;
    const char *pat0 = arg_str(J, 1);
    if (pat0 && data_path_arg(J, 2)) {
        std::string pat = norm(pat0);
        size_t cut = pat.rfind('/');
        std::string dir = cut == std::string::npos ? "" : pat.substr(0, cut), fp = cut == std::string::npos ? pat : pat.substr(cut + 1);
        bool anc = false;
        std::string next;
        std::string disk = disk_of(dir, anc, next);
        if (anc) {
            if (!next.empty() && wild(fp.c_str(), next.c_str())) dirs.push_back(next);
        } else if (!disk.empty()) {
            WIN32_FIND_DATAW fd;
            HANDLE h = FindFirstFileW(gsa1::widen(disk + "\\*").c_str(), &fd);
            if (h != INVALID_HANDLE_VALUE) {
                do {
                    std::string nm = gsa1::narrow(fd.cFileName);
                    if (nm == "." || nm == ".." || !wild(fp.c_str(), nm.c_str())) continue;
                    ((fd.dwFileAttributes & FILE_ATTRIBUTE_DIRECTORY) ? dirs : files).push_back(nm);
                } while (FindNextFileW(h, &fd));
                FindClose(h);
            }
        } else {
            g_data.outside++;
        }
    }
    std::sort(files.begin(), files.end(), ci_less);
    std::sort(dirs.begin(), dirs.end(), ci_less);
    push_list(J, files);
    push_list(J, dirs);
    return 2;
}

bool attr_of(State *J, WIN32_FILE_ATTRIBUTE_DATA &ad, bool &is_dir)
{
    const char *p = arg_str(J, 1);
    if (!p || !data_path_arg(J, 2)) return false;
    bool anc = false;
    std::string next;
    std::string disk = disk_of(p, anc, next);
    if (anc) {
        is_dir = true;
        std::memset(&ad, 0, sizeof ad);
        return true;
    }
    if (disk.empty()) {
        g_data.outside++;
        return false;
    }
    if (!GetFileAttributesExW(gsa1::widen(disk).c_str(), GetFileExInfoStandard, &ad)) return false;
    is_dir = (ad.dwFileAttributes & FILE_ATTRIBUTE_DIRECTORY) != 0;
    return true;
}

int f_exists(State *J)
{
    WIN32_FILE_ATTRIBUTE_DATA ad;
    bool d = false;
    lb().a.lua_pushboolean(J, attr_of(J, ad, d) ? 1 : 0);
    return 1;
}

int f_isdir(State *J)
{
    WIN32_FILE_ATTRIBUTE_DATA ad;
    bool d = false;
    lb().a.lua_pushboolean(J, attr_of(J, ad, d) && d ? 1 : 0);
    return 1;
}

int f_size(State *J)
{
    WIN32_FILE_ATTRIBUTE_DATA ad;
    bool d = false;
    if (!attr_of(J, ad, d) || d) {
        lb().a.lua_pushnumber(J, -1);
    } else {
        lb().a.lua_pushnumber(J, (double)(((uint64_t)ad.nFileSizeHigh << 32) | ad.nFileSizeLow));
    }
    return 1;
}

int f_time(State *J)
{
    WIN32_FILE_ATTRIBUTE_DATA ad;
    bool d = false;
    double t = 0.0;
    if (attr_of(J, ad, d) && !d) {
        uint64_t ft = ((uint64_t)ad.ftLastWriteTime.dwHighDateTime << 32) | ad.ftLastWriteTime.dwLowDateTime;
        t = (double)(ft / 10000000ull) - 11644473600.0;
    }
    lb().a.lua_pushnumber(J, t);
    return 1;
}

int f_never_write(State *J)
{
    lb().a.lua_pushstring(J, "feat_skinmodel_binding_test --script: this harness never writes a file (file.Write / Append / Delete / Rename / CreateDir)");
    return lb().a.lua_error(J);
}

// THE ONE OPEN FUNCTION of the --script mode: a program file (every .dll / .exe, host_never_open's paths) is refused and never opened
FILE *open_data(State *J, const char *p, std::string &why)
{
    if (is_program(p)) {
        g_data.refused++;
        why = "a program file: never opened";
        return nullptr;
    }
    bool anc = false;
    std::string next;
    std::string disk = disk_of(p, anc, next);
    if (disk.empty()) {
        if (!anc) g_data.outside++;
        why = "outside the skin folder";
        return nullptr;
    }
    FILE *f = _wfopen(gsa1::widen(disk).c_str(), L"rb");
    if (f) {
        g_data.opened++;
        if (is_program(disk) || handle_is_program(f)) {
            // (a program file reached by a name the check above did not know: counted as opened, closed unread, and the run fails on it)
            g_data.program_opened++;
            std::fclose(f);
            why = "a program file (by the opened file's own name): closed unread";
            return nullptr;
        }
    }
    return f;
}

FILE *handle_of(State *J)
{
    double i = lb().a.lua_tonumber(J, luajit::upvalue(1));
    size_t k = (size_t)i;
    return k < g_data.handles.size() ? g_data.handles[k] : nullptr;
}

int h_read(State *J)
{
    FILE *f = handle_of(J);
    double n = lb().a.lua_tonumber(J, 2);
    if (!f || !(n > 0)) {
        lb().a.lua_pushnil(J);
        return 1;
    }
    std::string buf((size_t)std::min(n, 1073741824.0), '\0');
    size_t got = std::fread(&buf[0], 1, buf.size(), f);
    g_data.bytes += got;
    if (got == 0) {
        lb().a.lua_pushnil(J);
    } else {
        lb().a.lua_pushlstring(J, buf.data(), got);
    }
    return 1;
}

int h_size(State *J)
{
    FILE *f = handle_of(J);
    double s = -1;
    if (f) {
        long long here = _ftelli64(f);
        _fseeki64(f, 0, SEEK_END);
        s = (double)_ftelli64(f);
        _fseeki64(f, here, SEEK_SET);
    }
    lb().a.lua_pushnumber(J, s);
    return 1;
}

int h_tell(State *J)
{
    FILE *f = handle_of(J);
    lb().a.lua_pushnumber(J, f ? (double)_ftelli64(f) : -1.0);
    return 1;
}

int h_seek(State *J)
{
    FILE *f = handle_of(J);
    if (f) _fseeki64(f, (long long)lb().a.lua_tonumber(J, 2), SEEK_SET);
    return 0;
}

int h_skip(State *J)
{
    FILE *f = handle_of(J);
    if (f) _fseeki64(f, (long long)lb().a.lua_tonumber(J, 2), SEEK_CUR);
    return 0;
}

int h_eof(State *J)
{
    FILE *f = handle_of(J);
    lb().a.lua_pushboolean(J, !f || std::feof(f) ? 1 : 0);
    return 1;
}

int h_close(State *J)
{
    double i = lb().a.lua_tonumber(J, luajit::upvalue(1));
    size_t k = (size_t)i;
    if (k < g_data.handles.size() && g_data.handles[k]) {
        std::fclose(g_data.handles[k]);
        g_data.handles[k] = nullptr;
    }
    return 0;
}

// file.Open(path, "rb", "DATA") -> a read-only handle | nil
int f_open(State *J)
{
    const char *p = arg_str(J, 1), *mode = arg_str(J, 2);
    if (mode && (std::strchr(mode, 'w') || std::strchr(mode, 'a') || std::strchr(mode, '+'))) return f_never_write(J);
    std::string why;
    FILE *f = p && data_path_arg(J, 3) ? open_data(J, p, why) : nullptr;
    if (!f) {
        lb().a.lua_pushnil(J);
        return 1;
    }
    g_data.handles.push_back(f);
    double idx = (double)(g_data.handles.size() - 1);
    luajit::Api &a = lb().a;
    a.lua_createtable(J, 0, 7);
    const struct { const char *n; luajit::CFn fn; } m[] = {{"Read", h_read}, {"Size", h_size}, {"Tell", h_tell}, {"Seek", h_seek},
                                                          {"Skip", h_skip}, {"EndOfFile", h_eof}, {"Close", h_close}};
    for (const auto &x : m) {
        a.lua_pushnumber(J, idx);
        a.lua_pushcclosure(J, x.fn, 1);
        a.lua_setfield(J, -2, x.n);
    }
    return 1;
}

// file.Read(path, "DATA") -> the whole file | nil
int f_readall(State *J)
{
    const char *p = arg_str(J, 1);
    std::string why;
    FILE *f = p && data_path_arg(J, 2) ? open_data(J, p, why) : nullptr;
    if (!f) {
        lb().a.lua_pushnil(J);
        return 1;
    }
    std::string out;
    char buf[65536];
    size_t got;
    while ((got = std::fread(buf, 1, sizeof buf, f)) > 0 && out.size() < (64u << 20)) out.append(buf, got);
    std::fclose(f);
    g_data.bytes += out.size();
    lb().a.lua_pushlstring(J, out.data(), out.size());
    return 1;
}

int host_never_open(State *J)
{
    const char *p = arg_str(J, 1);
    if (p) {
        std::string l = canon(p);
        g_data.never.insert(l);
        if (!g_data.skin_rel.empty() && !starts(l, "gsa1/")) g_data.never.insert(canon(g_data.skin_rel + "/" + p));
    }
    return 0;
}

// the bytes this process holds privately now (K32GetProcessMemoryInfo's PrivateUsage), for GM1's "the module keeps no byte" measure; -1 unknown
int host_private_bytes(State *J)
{
    struct Pmc {
        DWORD cb, faults;
        SIZE_T peak_ws, ws, qpp_peak, qpp, qnp_peak, qnp, pagefile, pagefile_peak, private_usage;
    } pm;
    std::memset(&pm, 0, sizeof pm);
    pm.cb = sizeof pm;
    typedef BOOL(WINAPI * Fn)(HANDLE, void *, DWORD);
    HMODULE k = GetModuleHandleW(L"kernel32.dll");
    Fn fn = k ? (Fn)(void *)GetProcAddress(k, "K32GetProcessMemoryInfo") : nullptr;
    double v = fn && fn(GetCurrentProcess(), &pm, sizeof pm) ? (double)pm.private_usage : -1.0;
    lb().a.lua_pushnumber(J, v);
    return 1;
}

// the --script mode's program rule on a made folder (r1b-fix-module; r1b-verify-module's fail 1), so every gate run proves it: the names Win32 opens a
// program file under are refused before any open, a never-open path in those spellings too, a plain file opens, and the second guard knows a program by
// the opened file's own name. The folder and its files are this test's own (made here, in the build folder).
void host_rule_selftest(const std::string &self)
{
    std::string dir = gsa1::join_path(gsa1::join_path(self.empty() ? std::string(".") : self, "feat_skinmodel_hostrule"), "Test Skin H");
    gsa1::make_dirs(dir);
    const struct { const char *n; const char *b; } made[] = {{"prog.dll", "MZ made by the test"}, {"Prog.EXE", "MZ made by the test"},
                                                            {"run.bin", "made by the test"}, {"skin.ini", "skin_for=sonic\n"}};
    for (const auto &m : made) {
        FILE *w = _wfopen(gsa1::widen(gsa1::join_path(dir, m.n)).c_str(), L"wb");
        if (w) {
            std::fwrite(m.b, 1, std::strlen(m.b), w);
            std::fclose(w);
        }
    }
    Data keep = g_data;
    g_data = Data();
    g_data.skin_rel = "gsa1/skins/sonic/Test Skin H";
    g_data.skin_disk = dir;
    g_data.never.insert(canon(g_data.skin_rel + "/run.bin"));
    const char *refuse[] = {"prog.dll", "PROG.DLL", "prog.dll.", "prog.dll ", "prog.dll. .", "Prog.EXE..", "prog.exe . ", "prog.dll::$DATA",
                            "prog.dll:x", "./prog.dll", "textures/../prog.dll", "run.bin", "RUN.BIN.", "run.bin ", "run.bin::$DATA"};
    int refused = 0, n = 0;
    std::string first_open;
    for (const char *r : refuse) {
        n++;
        std::string why;
        FILE *f = open_data(nullptr, (g_data.skin_rel + "/" + r).c_str(), why);
        if (f) {
            std::fclose(f);
            if (first_open.empty()) first_open = r;
        } else {
            refused++;
        }
    }
    check(refused == n && g_data.opened == 0 && g_data.program_opened == 0,
          "the --script mode's one open function refuses every spelling of a program file before an open (" + std::to_string(refused) + " of " +
              std::to_string(n) + " refused, " + std::to_string(g_data.opened) + " opened" + (first_open.empty() ? "" : ", first opened \"" + first_open + "\"") +
              ")");
    std::string why;
    FILE *ini = open_data(nullptr, (g_data.skin_rel + "/skin.ini").c_str(), why);
    check(ini != nullptr && g_data.opened == 1, "the same function opens a plain file of the skin folder (skin.ini)");
    bool plain = ini && !handle_is_program(ini);
    if (ini) std::fclose(ini);
    FILE *own = _wfopen(gsa1::widen(gsa1::join_path(dir, "prog.dll")).c_str(), L"rb");   // (the test's own made file, opened here only to try the guard)
    bool guard = own && handle_is_program(own);
    if (own) std::fclose(own);
    check(plain && guard, "the second guard knows a program file by the opened file's own name (GetFinalPathNameByHandleW), and a plain file is not one");
    g_data = keep;
}

int host_stats(State *J)
{
    luajit::Api &a = lb().a;
    a.lua_createtable(J, 0, 5);
    const struct { const char *n; uint64_t v; } f[] = {{"opened", g_data.opened}, {"bytes", g_data.bytes}, {"refused", g_data.refused},
                                                      {"program_opened", g_data.program_opened}, {"outside", g_data.outside}};
    for (const auto &x : f) {
        a.lua_pushnumber(J, (double)x.v);
        a.lua_setfield(J, -2, x.n);
    }
    return 1;
}

// ---- the script's other helpers (raw C functions of the test, not the module's) -----------------------------------------------------------------
bool project_file(const std::string &path)
{
    char full[4096];
    if (!GetFullPathNameA(path.c_str(), sizeof full, full, nullptr)) return false;
    std::string f = lower(norm(full)), r = lower(norm(g_data.project));
    if (is_program(f)) return false;
    if (!g_data.skin_disk.empty() && starts(f, lower(norm(g_data.skin_disk)) + "/")) return false;   // the skin folder: through file.* only
    if (starts(f, r + "/")) return true;
    // Garry's Mod's own maps (read only, as feat_skintex_binding_test reads gm_construct)
    const char *gm = gsa1_garrysmod_dir();
    return gm && gm[0] && starts(f, lower(norm(std::string(gm) + "/maps")) + "/");
}

int host_write(State *J)
{
    size_t n = 0;
    const char *s = lb().a.lua_tolstring(J, 1, &n);
    if (s) std::fwrite(s, 1, n, stdout);
    std::fflush(stdout);
    return 0;
}

int host_read(State *J)
{
    size_t n = 0;
    const char *p = lb().a.lua_tolstring(J, 1, &n);
    std::string data, err;
    if (!p || !project_file(std::string(p, n)) || !gsa1::read_small_file(std::string(p, n), 512u << 20, data, err)) {
        lb().a.lua_pushnil(J);
        return 1;
    }
    lb().a.lua_pushlstring(J, data.data(), data.size());
    return 1;
}

int host_list(State *J)
{
    const char *d = arg_str(J, 1), *pat = arg_str(J, 2);
    std::vector<std::string> out;
    if (d && project_file(std::string(d) + "\\x")) {
        WIN32_FIND_DATAW fd;
        HANDLE h = FindFirstFileW(gsa1::widen(std::string(d) + "\\*").c_str(), &fd);
        if (h != INVALID_HANDLE_VALUE) {
            do {
                std::string nm = gsa1::narrow(fd.cFileName);
                if (!(fd.dwFileAttributes & FILE_ATTRIBUTE_DIRECTORY) && wild(pat ? pat : "*", nm.c_str())) out.push_back(nm);
            } while (FindNextFileW(h, &fd));
            FindClose(h);
        }
    }
    std::sort(out.begin(), out.end(), ci_less);
    push_list(J, out);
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

int host_clock(State *J)
{
    lb().a.lua_pushnumber(J, gsa1::now_ms() / 1000.0);
    return 1;
}

// host_cpu_ms() -> the calling (game) thread's own processor time so far, ms (fix-gsa1; v-gsa1's MEDIUM 3: a frame of wall time also holds the time the
// machine gave other programs; tests/feat_skinload_real.lua judges G-SA1's own work by this and prints both). QueryThreadCycleTime's cycles (user and
// kernel: a read from the file cache counts), as ms by the cycles a ms of this thread measured spinning at the first call (the most of three 20 ms spins)
double g_cycles_per_ms = 0.0;
int host_cpu_ms(State *J)
{
    HANDLE th = GetCurrentThread();
    if (g_cycles_per_ms <= 0.0) {
        for (int k = 0; k < 3; k++) {
            ULONG64 c0 = 0, c1 = 0;
            QueryThreadCycleTime(th, &c0);
            const double t0 = gsa1::now_ms();
            double t1 = t0;
            while (t1 - t0 < 20.0) t1 = gsa1::now_ms();
            QueryThreadCycleTime(th, &c1);
            const double r = (double)(c1 - c0) / (t1 - t0);
            if (r > g_cycles_per_ms) g_cycles_per_ms = r;
        }
        if (g_cycles_per_ms <= 0.0) g_cycles_per_ms = 1.0;
        std::printf("  info  host_cpu_ms: this thread's cycles a ms %.0f (QueryThreadCycleTime against the performance counter, the most of three 20 ms spins)\n",
                    g_cycles_per_ms);
    }
    ULONG64 c = 0;
    QueryThreadCycleTime(th, &c);
    lb().a.lua_pushnumber(J, (double)c / g_cycles_per_ms);
    return 1;
}

// host_sha256(data) -> 64 hex digits: the module's own SHA-256 (bind_skinmodel.cpp gsa1::sha256_hex, linked here), the scripts' util.SHA256: as Garry's
// Mod's native one, a real hash that costs its time on the game thread (v-gsa1's MEDIUM 3: the stand-in cost nothing)
int host_sha256(State *J)
{
    size_t n = 0;
    const char *s = lb().a.lua_tolstring(J, 1, &n);
    if (!s) {
        lb().a.lua_pushnil(J);
        return 1;
    }
    const std::string h = gsa1::sha256_hex(reinterpret_cast<const uint8_t *>(s), n);
    lb().a.lua_pushlstring(J, h.data(), h.size());
    return 1;
}

// host_async_read(path, "DATA") -> id | nil, why: Garry's Mod's file.AsyncRead as the made folder's read-only DATA library can give it (fix-gsa1): the file
// is opened by the --script mode's one open function (open_data: never a program file), read whole on a thread of its own, and its answer taken by
// host_async_take(id) -> nil, "busy" | 0 (FSASYNC_OK), data (the script calls the callback, once a frame, as Garry's Mod does on its game thread)
struct AsyncRead {
    std::thread t;
    std::atomic<bool> done{false};
    std::string data;
    bool ok = false;
};
std::map<int, std::unique_ptr<AsyncRead>> g_async;
int g_async_next = 1;
int host_async_read(State *J)
{
    luajit::Api &a = lb().a;
    const char *p = arg_str(J, 1);
    if (!p || !data_path_arg(J, 2)) {
        a.lua_pushnil(J);
        a.lua_pushstring(J, "host_async_read(path, \"DATA\")");
        return 2;
    }
    std::string why;
    FILE *f = open_data(J, p, why);
    if (!f) {
        a.lua_pushnil(J);
        a.lua_pushstring(J, why.c_str());
        return 2;
    }
    std::unique_ptr<AsyncRead> r(new AsyncRead());
    AsyncRead *rp = r.get();
    rp->t = std::thread([rp, f]() {
        char buf[65536];
        size_t n;
        while ((n = std::fread(buf, 1, sizeof buf, f)) > 0) rp->data.append(buf, n);
        rp->ok = std::ferror(f) == 0;
        std::fclose(f);
        rp->done.store(true);
    });
    const int id = g_async_next++;
    g_async[id] = std::move(r);
    a.lua_pushnumber(J, id);
    return 1;
}
int host_async_take(State *J)
{
    luajit::Api &a = lb().a;
    const int id = (int)a.lua_tonumber(J, 1);
    auto it = g_async.find(id);
    if (it == g_async.end()) {
        a.lua_pushnil(J);
        a.lua_pushstring(J, "no such read");
        return 2;
    }
    if (!it->second->done.load()) {
        a.lua_pushnil(J);
        a.lua_pushstring(J, "busy");
        return 2;
    }
    it->second->t.join();
    std::unique_ptr<AsyncRead> r = std::move(it->second);
    g_async.erase(it);
    g_data.bytes += r->data.size();
    a.lua_pushnumber(J, r->ok ? 0 : -4);
    a.lua_pushlstring(J, r->data.data(), r->data.size());
    return 2;
}

// host_setenv(name, value) -> true: a GSA1_CHECK_* variable of this process (tests/feat_skinload_real.lua LD5: GSA1_CHECK_IDLE_MS, the module's check
// thread's idle time, short for the test of its exit); "" removes it
int host_setenv(State *J)
{
    const char *n = arg_str(J, 1), *v = arg_str(J, 2);
    const bool ok = n && v && starts(n, "GSA1_CHECK_") && std::strlen(n) < 64 && std::strlen(v) < 64;
    if (ok) {
        SetEnvironmentVariableA(n, v[0] ? v : nullptr);
        const std::string kv = std::string(n) + "=" + v;
        _putenv(kv.c_str());
    }
    lb().a.lua_pushboolean(J, ok ? 1 : 0);
    return 1;
}

// host_made_data(op[, rel, data]) -> true | nil, why: THE MADE SKINS FOLDER of tests/feat_skinload_real.lua, <this program's folder>/feat_skinload_data, the only
// place this harness writes (besides the scratch APPDATA): "reset" (made empty), "write" (rel: a DATA path under gsa1/skins/, no "..", ".", ":" or "\\"; data: its
// bytes, the script's own, made from numbers), "use" (the read-only DATA library of the --script mode on it, as the global `file`), "clean" (deleted)
std::string g_made_root;
bool remove_tree(const std::wstring &dir)
{
    WIN32_FIND_DATAW fd;
    HANDLE h = FindFirstFileW((dir + L"\\*").c_str(), &fd);
    if (h != INVALID_HANDLE_VALUE) {
        do {
            std::wstring n = fd.cFileName;
            if (n == L"." || n == L"..") continue;
            std::wstring f = dir + L"\\" + n;
            if (fd.dwFileAttributes & FILE_ATTRIBUTE_DIRECTORY) {
                if (!(fd.dwFileAttributes & FILE_ATTRIBUTE_REPARSE_POINT)) remove_tree(f);
                RemoveDirectoryW(f.c_str());
            } else {
                SetFileAttributesW(f.c_str(), FILE_ATTRIBUTE_NORMAL);
                DeleteFileW(f.c_str());
            }
        } while (FindNextFileW(h, &fd));
        FindClose(h);
    }
    return RemoveDirectoryW(dir.c_str()) != 0 || GetFileAttributesW(dir.c_str()) == INVALID_FILE_ATTRIBUTES;
}
int f_find(State *J);
int f_exists(State *J);
int f_isdir(State *J);
int f_size(State *J);
int f_time(State *J);
int f_open(State *J);
int f_readall(State *J);
int f_never_write(State *J);
void install_file_lib(luajit::Api &a, State *J)
{
    a.lua_createtable(J, 0, 12);
    const struct { const char *n; luajit::CFn fn; } fs[] = {{"Find", f_find}, {"Exists", f_exists}, {"IsDir", f_isdir}, {"Size", f_size},
                                                           {"Time", f_time}, {"Open", f_open}, {"Read", f_readall}, {"Write", f_never_write},
                                                           {"Append", f_never_write}, {"Delete", f_never_write}, {"Rename", f_never_write},
                                                           {"CreateDir", f_never_write}};
    for (const auto &x : fs) {
        a.lua_pushcclosure(J, x.fn, 0);
        a.lua_setfield(J, -2, x.n);
    }
    a.lua_setfield(J, luajit::kGlobals, "file");
}
int host_made_data(State *J)
{
    luajit::Api &a = lb().a;
    const char *op = arg_str(J, 1);
    std::string o = op ? op : "";
    auto fail = [&](const char *why) {
        a.lua_pushnil(J);
        a.lua_pushstring(J, why);
        return 2;
    };
    if (g_made_root.empty()) return fail("no made folder");
    std::wstring root = gsa1::widen(g_made_root);
    if (o == "reset" || o == "clean") {
        remove_tree(root);
        if (o == "reset" && !gsa1::make_dirs(g_made_root)) return fail("the made folder could not be made");
    } else if (o == "write") {
        const char *rel = arg_str(J, 2);
        size_t n = 0;
        const char *d = a.lua_tolstring(J, 3, &n);
        std::string r = rel ? rel : "";
        if (!d || !starts(r, "gsa1/skins/") || unsafe(r) || r.find('\\') != std::string::npos || r.size() > 400) return fail("a DATA path under gsa1/skins/ and its bytes");
        std::string disk = g_made_root + "\\";
        for (char c : r) disk.push_back(c == '/' ? '\\' : c);
        std::string err;
        if (!gsa1::make_dirs(gsa1::parent_dir(disk)) || !gsa1::write_file_replace(disk, std::string(d, n), err)) return fail("the made file could not be written");
    } else if (o == "use") {
        g_data.skin_rel.clear();
        g_data.skin_disk.clear();
        g_data.data_root = g_made_root;
        install_file_lib(a, J);
    } else {
        return fail("op: reset, write, use or clean");
    }
    a.lua_pushboolean(J, 1);
    return 1;
}

int host_flat_floor(State *J)
{
    gsa1::Session *se = gsa1::mod::session();
    std::string err;
    bool ok = se && se->set_world(flat_floor(4096.0f), err);
    lb().a.lua_pushboolean(J, ok ? 1 : 0);
    lb().a.lua_pushstring(J, err.c_str());
    return 2;
}

void set_str(luajit::Api &a, State *J, const char *k, const std::string &v)
{
    a.lua_pushlstring(J, v.data(), v.size());
    a.lua_setfield(J, -2, k);
}

// ---- GM3 (a STAND-IN: tests/mock_lua.hpp's value stack): the same calls, every cap of src/module/skin_args.hpp, each refused with false and a line ------
Val vtab(std::initializer_list<std::pair<const char *, Val>> kv)
{
    Val t = Val::table();
    for (const auto &p : kv) t.tab->set(Val::string(p.first), p.second);
    return t;
}
Val varr(const std::vector<Val> &v)
{
    Val t = Val::table();
    for (size_t i = 0; i < v.size(); i++) t.tab->set(Val::number((double)i + 1), v[i]);
    return t;
}
Val fdesc(const std::string &id) { return vtab({{"source", Val::string("file")}, {"id", Val::string(id)}, {"base_kind", Val::number(0)}, {"upgrade_compat", Val::number(3)}, {"glow_inflate", Val::number(0.3)}}); }
Val vfile(const std::string &name, size_t n) { return vtab({{"name", Val::string(name)}, {"data", Val::string(std::string(n, 'x'))}}); }
// false and a line naming `want`
bool refused(const std::vector<Val> &r, const char *want)
{
    return r.size() >= 2 && r[0].type == Type::Bool && !r[0].b && r[1].type == Type::String && r[1].str.find(want) != std::string::npos;
}
std::string said(const std::vector<Val> &r) { return r.size() >= 2 && r[1].type == Type::String ? r[1].str : std::string("(no line)"); }
// accepted by skin_args.hpp: the call went on to the session (no disc in the mock pass: false and a report table, fault not_now)
bool passed_args(const std::vector<Val> &r) { return r.size() >= 2 && r[1].type == Type::Table; }

[[maybe_unused]] void gm3(int (*open_fn)(lua_State *), int (*close_fn)(lua_State *))
{
    std::printf("  info  GM3, the mock pass (a stand-in: tests/mock_lua.hpp): the caps of skin_args.hpp\n");
    MockLua L;
    lua_State state;
    std::memset(&state, 0, sizeof state);
    state.luabase = &L;
    L.state = &state;
    open_fn(&state);
    Val g = L.globals.tab->field("gsa1");
    if (g.type != Type::Table || g.tab->field("SkinCheck").type != Type::Function) {
        CHECK(false, "GM3: the module has gsa1.SkinCheck");
        close_fn(&state);
        return;
    }
    const size_t MiB = 1u << 20;
    std::vector<Val> r = L.call("SkinCheck", {Val::number(5)});
    CHECK(refused(r, "description"), "GM3 not a table: false and \"%s\"", said(r).c_str());
    r = L.call("SkinCheck", {vtab({{"source", Val::string("disc")}})});
    CHECK(r.size() >= 2 && r[0].type == Type::Bool && !r[0].b && r[1].type == Type::String, "GM3 a disc skin's table missing its fields: \"%s\"", said(r).c_str());
    r = L.call("SkinCheck", {fdesc(std::string(201, 'a'))});
    CHECK(refused(r, "200 bytes"), "GM3 a 201-byte id: \"%s\"", said(r).c_str());
    r = L.call("SkinCheck", {fdesc(std::string(200, 'a'))});
    CHECK(passed_args(r), "GM3 a 200-byte id passes skin_args.hpp (then: no disc in the mock pass)");
    {
        std::vector<Val> fs;
        for (int i = 0; i < 33; i++) fs.push_back(vfile("m" + std::to_string(i) + ".sa1mdl", 8));
        Val d = fdesc("file:sonic/x#1");
        d.tab->set(Val::string("files"), varr(fs));
        r = L.call("SkinCheck", {d});
        CHECK(refused(r, "at most 32"), "GM3 33 files: \"%s\"", said(r).c_str());
        fs.resize(32);
        d.tab->set(Val::string("files"), varr(fs));
        CHECK(passed_args(L.call("SkinCheck", {d})), "GM3 32 files pass");
    }
    {
        Val d = fdesc("file:sonic/x#1");
        d.tab->set(Val::string("files"), varr({vfile("big.sa1mdl", 4 * MiB + 1)}));
        r = L.call("SkinCheck", {d});
        CHECK(refused(r, "4 MiB"), "GM3 a file of 4 MiB + 1: \"%s\"", said(r).c_str());
        d.tab->set(Val::string("files"), varr({vfile("a.sa1mdl", 4 * MiB), vfile("b.sa1mdl", 4 * MiB), vfile("c.sa1mdl", 1)}));
        r = L.call("SkinCheck", {d});
        CHECK(refused(r, "8 MiB"), "GM3 8 MiB + 1 in all: \"%s\"", said(r).c_str());
        d.tab->set(Val::string("files"), varr({vfile(std::string(261, 'n'), 8)}));
        r = L.call("SkinCheck", {d});
        CHECK(refused(r, "260 bytes"), "GM3 a 261-byte file name: \"%s\"", said(r).c_str());
        d.tab->set(Val::string("files"), varr({vfile(std::string(260, 'n'), 8)}));
        CHECK(passed_args(L.call("SkinCheck", {d})), "GM3 a 260-byte file name passes (RS2.17)");
    }
    {
        Val d = fdesc("file:sonic/x#1");
        std::vector<Val> its;
        for (int i = 0; i < 4097; i++) its.push_back(vtab({{"kind", Val::string("action")}, {"index", Val::number(i % 100)}, {"at", Val::number(1)}, {"len", Val::number(2)}}));
        Val items = varr(its);
        items.tab->set(Val::string("text"), Val::string("ab cd"));
        d.tab->set(Val::string("items"), items);
        r = L.call("SkinCheck", {d});
        CHECK(refused(r, "4096"), "GM3 4,097 items: \"%s\"", said(r).c_str());
        its.resize(4096);
        items = varr(its);
        items.tab->set(Val::string("text"), Val::string("ab cd"));
        d.tab->set(Val::string("items"), items);
        CHECK(passed_args(L.call("SkinCheck", {d})), "GM3 4,096 items pass");
        items = varr({vtab({{"kind", Val::string("object")}, {"index", Val::number(1)}, {"at", Val::number(4)}, {"len", Val::number(3)}})});
        items.tab->set(Val::string("text"), Val::string("ab cd"));
        d.tab->set(Val::string("items"), items);
        r = L.call("SkinCheck", {d});
        CHECK(refused(r, "inside the text"), "GM3 an item whose at / len leave items.text (RS2.5): \"%s\"", said(r).c_str());
        items = varr({vtab({{"kind", Val::string("object")}, {"index", Val::number(1)}, {"at", Val::number(1)}, {"len", Val::number(256)}})});
        items.tab->set(Val::string("text"), Val::string(std::string(300, 'l')));
        d.tab->set(Val::string("items"), items);
        r = L.call("SkinCheck", {d});
        CHECK(refused(r, "255 bytes"), "GM3 a 256-byte label: \"%s\"", said(r).c_str());
        d.tab->set(Val::string("items"), Val::number(3));
        r = L.call("SkinCheck", {d});
        CHECK(refused(r, "items: a table"), "GM3 items not a table: \"%s\"", said(r).c_str());
    }
    {
        Val d = fdesc("file:sonic/x#1");
        auto pic = [&](const char *kind, const char *set, double number, size_t n, double file_size) {
            return vtab({{"kind", Val::string(kind)}, {"set", Val::string(set)}, {"number", Val::number(number)}, {"group", Val::number(1)}, {"name", Val::string("textures/p")},
                         {"data", Val::string(std::string(n, 'p'))}, {"file_size", Val::number(file_size)}});
        };
        d.tab->set(Val::string("pics"), varr({pic("picture", "base", 0, 65536, 9.0 * MiB)}));
        r = L.call("SkinCheck", {d});
        CHECK(refused(r, "8 MiB"), "GM3 a 9 MiB picture: \"%s\"", said(r).c_str());
        d.tab->set(Val::string("pics"), varr({pic("archive", "auto", 0, MiB, 33.0 * MiB)}));
        r = L.call("SkinCheck", {d});
        CHECK(refused(r, "32 MiB"), "GM3 a 33 MiB archive: \"%s\"", said(r).c_str());
        d.tab->set(Val::string("pics"), varr({pic("archive", "bogus", 0, 16, 16)}));
        r = L.call("SkinCheck", {d});
        CHECK(refused(r, "set base / super / hud / auto"), "GM3 a set that is no set: \"%s\"", said(r).c_str());
        d.tab->set(Val::string("pics"), varr({pic("picture", "base", 256, 16, 16)}));
        r = L.call("SkinCheck", {d});
        CHECK(refused(r, "0 to 255"), "GM3 picture number 256: \"%s\"", said(r).c_str());
        d.tab->set(Val::string("pics"), varr({pic("picture", "base", 0, 16, 8)}));
        r = L.call("SkinCheck", {d});
        CHECK(refused(r, "file_size"), "GM3 file_size below the bytes given: \"%s\"", said(r).c_str());
        std::vector<Val> many;
        for (int i = 0; i < 33; i++) many.push_back(pic("archive", "auto", 0, 16, 16));
        d.tab->set(Val::string("pics"), varr(many));
        r = L.call("SkinCheck", {d});
        CHECK(refused(r, "32 picture archives"), "GM3 33 archives: \"%s\"", said(r).c_str());
        d.tab->set(Val::string("pics"), Val::number(5));
        r = L.call("SkinCheck", {d});
        CHECK(refused(r, "pics: a table"), "GM3 pics not a table: \"%s\"", said(r).c_str());
        d.tab->set(Val::string("pics"), Val());
        d.tab->set(Val::string("missing"), Val::string("purple"));
        r = L.call("SkinCheck", {d});
        CHECK(refused(r, "checker, white or sonic"), "GM3 missing \"purple\": \"%s\"", said(r).c_str());
        d.tab->set(Val::string("missing"), Val::string("sonic"));
        d.tab->set(Val::string("pic_max"), Val::number(300));
        r = L.call("SkinCheck", {d});
        CHECK(refused(r, "256, 512 or 1024"), "GM3 pic_max 300: \"%s\"", said(r).c_str());
        d.tab->set(Val::string("pic_max"), Val::number(512));
        d.tab->set(Val::string("glow_r"), Val::number(2));
        r = L.call("SkinCheck", {d});
        CHECK(refused(r, "0 to 1"), "GM3 glow_r 2 (GM1-K): \"%s\"", said(r).c_str());
        d.tab->set(Val::string("glow_r"), Val::number(0.5));
        CHECK(passed_args(L.call("SkinPreload", {d})) && passed_args(L.call("SkinPictures", {d})), "GM3 SkinPreload and SkinPictures read the same description");
    }
    r = L.call("SkinRelease", {Val::string(std::string(201, 'a'))});
    CHECK(refused(r, "200 bytes"), "GM3 SkinRelease with a 201-byte id: \"%s\"", said(r).c_str());
    r = L.call("SkinRelease", {Val::number(5)});
    CHECK(refused(r, "identity"), "GM3 SkinRelease(5): \"%s\"", said(r).c_str());
    r = L.call("TextureNames", {Val::string("x")});
    CHECK(r.size() >= 2 && r[0].type == Type::Nil && r[1].type == Type::String, "GM3 TextureNames(\"x\"): nil and \"%s\"", said(r).c_str());
    r = L.call("SkinFrame", {Val::string("x")});
    CHECK(r.size() >= 2 && r[0].type == Type::Nil, "GM3 SkinFrame(\"x\"): nil and \"%s\"", said(r).c_str());
    r = L.call("SkinState", {Val::string("x")});
    CHECK(r.size() >= 2 && r[0].type == Type::Nil, "GM3 SkinState(\"x\"): nil and \"%s\"", said(r).c_str());
    r = L.call("SkinHeld", {});
    CHECK(r.size() == 1 && r[0].type == Type::Number && r[0].num == 0, "GM3 SkinHeld(): 0 (the module keeps no byte of a file after a call)");
    close_fn(&state);
}
#endif

}  // namespace

int main(int argc, char **argv)
{
    std::setvbuf(stdout, nullptr, _IONBF, 0);
    std::printf("G-SA1 feat_skinmodel_binding_test\n");
    std::string gdi, bsp = gsa1_garrysmod_dir()[0] ? std::string(gsa1_garrysmod_dir()) + "\\maps\\gm_construct.bsp" : std::string();
    std::string module_dll, script, folder, data;
    std::vector<std::string> rest;
    if (const char *e = std::getenv("SA1_TEST_GDI")) gdi = e;
    for (int i = 1; i < argc; i++) {
        std::string a = argv[i];
        if (a == "--") {
            for (int j = i + 1; j < argc; j++) rest.push_back(argv[j]);
            break;
        }
        if (i + 1 >= argc) break;
        if (a == "--gdi") gdi = argv[++i];
        else if (a == "--bsp") bsp = argv[++i];
        else if (a == "--module") module_dll = argv[++i];
        else if (a == "--script") script = argv[++i];
        else if (a == "--folder") folder = argv[++i];
        else if (a == "--data") data = argv[++i];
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
    std::string self = gsa1::parent_dir(argv[0]);
    std::string root = gsa1::parent_dir(gsa1::parent_dir(self.empty() ? std::string(".") : self));
    char full[4096];
    if (GetFullPathNameA(root.empty() ? "." : root.c_str(), sizeof full, full, nullptr)) root = full;
    g_data.project = root;
    std::string tests = gsa1::join_path(root, "tests");
    std::string addon_lua = gsa1::join_path(gsa1::join_path(root, "addon"), "lua");
    const bool script_mode = !script.empty();
    if (script_mode) {
        // the skin folder: its DATA path from where it lies (...\data\gsa1\skins\<character>\<folder>), --data's, or gsa1/skins/sonic/<its name>
        if (!folder.empty()) {
            if (GetFullPathNameA(folder.c_str(), sizeof full, full, nullptr)) folder = full;
            std::string f = norm(folder), lf = lower(f);
            size_t at = lf.rfind("/data/gsa1/skins/");
            if (!data.empty()) {
                if (GetFullPathNameA(data.c_str(), sizeof full, full, nullptr)) data = full;
                std::string ld = lower(norm(data));
                if (starts(lf, ld + "/")) g_data.skin_rel = f.substr(ld.size() + 1);
            } else if (at != std::string::npos) {
                g_data.skin_rel = f.substr(at + 6);
            }
            if (g_data.skin_rel.empty()) g_data.skin_rel = "gsa1/skins/sonic/" + gsa1::base_name(folder);
            g_data.skin_disk = folder;
            while (!g_data.skin_disk.empty() && (g_data.skin_disk.back() == '\\' || g_data.skin_disk.back() == '/')) g_data.skin_disk.pop_back();
        } else if (!data.empty()) {
            if (GetFullPathNameA(data.c_str(), sizeof full, full, nullptr)) data = full;
        }
        g_data.data_root = data;
        std::printf("  info  --script %s; the skin folder %s as DATA \"%s\"%s\n", script.c_str(), folder.empty() ? "(none)" : "given",
                    g_data.skin_rel.c_str(), data.empty() ? "" : " (--data given)");
    }

    // the module's config in a scratch APPDATA (as every binding test)
    std::string fake_appdata = gsa1::join_path(self.empty() ? "." : self, "feat_skinmodel_appdata");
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
    base.global_fn("host_list", host_list);
    base.global_fn("host_load", host_load);
    base.global_fn("host_sleep", host_sleep);
    base.global_fn("host_clock", host_clock);
    base.global_fn("host_flat_floor", host_flat_floor);
    base.global_fn("host_never_open", host_never_open);
    base.global_fn("host_stats", host_stats);
    base.global_fn("host_private_bytes", host_private_bytes);
    base.global_fn("host_made_data", host_made_data);
    base.global_fn("host_cpu_ms", host_cpu_ms);
    base.global_fn("host_sha256", host_sha256);
    base.global_fn("host_setenv", host_setenv);
    base.global_fn("host_async_read", host_async_read);
    base.global_fn("host_async_take", host_async_take);
    g_made_root = gsa1::join_path(self.empty() ? std::string(".") : self, "feat_skinload_data");
    if (GetFullPathNameA(g_made_root.c_str(), sizeof full, full, nullptr)) g_made_root = full;
    if (!script_mode) host_rule_selftest(self);
    luajit::Api &a = base.a;
    State *J = base.main;
    if (script_mode) {
        a.lua_createtable(J, 0, 12);
        const struct { const char *n; luajit::CFn fn; } fs[] = {{"Find", f_find}, {"Exists", f_exists}, {"IsDir", f_isdir}, {"Size", f_size},
                                                               {"Time", f_time}, {"Open", f_open}, {"Read", f_readall}, {"Write", f_never_write},
                                                               {"Append", f_never_write}, {"Delete", f_never_write}, {"Rename", f_never_write},
                                                               {"CreateDir", f_never_write}};
        for (const auto &x : fs) {
            a.lua_pushcclosure(J, x.fn, 0);
            a.lua_setfield(J, -2, x.n);
        }
        a.lua_setfield(J, luajit::kGlobals, "file");
    }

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

    // HOST = { folder, data_rel, gdi, bsp, root, tests, addon_lua, args = { ... }, script_mode }
    a.lua_createtable(J, 0, 10);
    set_str(a, J, "folder", folder);
    if (!g_data.skin_rel.empty()) set_str(a, J, "data_rel", g_data.skin_rel);
    set_str(a, J, "gdi", gdi);
    set_str(a, J, "bsp", bsp);
    set_str(a, J, "root", root);
    set_str(a, J, "tests", tests);
    set_str(a, J, "addon_lua", addon_lua);
    a.lua_pushboolean(J, script_mode ? 1 : 0);
    a.lua_setfield(J, -2, "script_mode");
    a.lua_createtable(J, (int)rest.size(), 0);
    for (size_t i = 0; i < rest.size(); i++) {
        a.lua_pushlstring(J, rest[i].data(), rest[i].size());
        a.lua_rawseti(J, -2, (int)i + 1);
    }
    a.lua_setfield(J, -2, "args");
    a.lua_setfield(J, luajit::kGlobals, "HOST");

    // the scripts: --script's one, or the two of the gate (1.0.0-beta1b2, lane jit-gsa1: tests/feat_skinsmooth_real.lua, sadc docs/research/gsa1_100_jitter.md 5.4's
    // SM1-SM4, after GM1's script in the same state; the verifier runs it alone with --script and --module for beta 1b's negative control)
    std::vector<std::string> paths;
    if (script_mode) {
        paths.push_back(script);
    } else {
        paths.push_back(gsa1::join_path(tests, "feat_skinmodel_real.lua"));
        paths.push_back(gsa1::join_path(tests, "feat_skinsmooth_real.lua"));
        paths.push_back(gsa1::join_path(tests, "feat_skinload_real.lua"));
        paths.push_back(gsa1::join_path(tests, "feat_skinsuper_real.lua"));   // 1.0.0-beta2 (lane b2-1c-gsa1): GM-S, GM-P (plan100b2/1c section 7)
    }
    for (std::string path : paths) {
        if (GetFullPathNameA(path.c_str(), sizeof full, full, nullptr)) path = full;
        std::string src;
        if (!gsa1::read_small_file(path, 8u << 20, src, err)) {
            check(false, "read " + path + " (" + err + ")");
        } else if (a.luaL_loadbuffer(J, src.data(), src.size(), ("@" + gsa1::base_name(path)).c_str()) != 0 || a.lua_pcall(J, 0, 2, 0) != 0) {
            size_t n = 0;
            const char *m = a.lua_tolstring(J, -1, &n);
            check(false, std::string("the script ran: ") + (m ? std::string(m, n) : "?"));
        } else {
            int lc = (int)a.lua_tonumber(J, -2), lf = (int)a.lua_tonumber(J, -1);
            g_hc += lc;
            g_hf += lf;
            std::printf("  info  the script %s: %d checks, %d failed; %llu calls of the module's functions through LuaJIT\n", gsa1::base_name(path).c_str(), lc, lf,
                        (unsigned long long)base.calls);
            check(lc > 0, "the script " + gsa1::base_name(path) + " made its checks");
        }
        a.lua_settop(J, 0);
    }
    base.call_module(close_fn);
    base.close();
    for (auto &r : g_async) {
        if (r.second && r.second->t.joinable()) r.second->t.join();   // (a read nobody took: its thread ends here)
    }
    g_async.clear();
    for (FILE *&f : g_data.handles) {
        if (f) {
            std::fclose(f);
            f = nullptr;
        }
    }
#if defined(SA1_API_SKIN_FILE)
    if (!script_mode) gm3(open_fn, close_fn);
#endif
    if (script_mode) {
        std::printf("  files opened: %llu, bytes read: %llu, refused (program files): %llu, outside the skin folder: %llu\n",
                    (unsigned long long)g_data.opened, (unsigned long long)g_data.bytes, (unsigned long long)g_data.refused,
                    (unsigned long long)g_data.outside);
        std::printf("program files opened: %llu\n", (unsigned long long)g_data.program_opened);
        check(g_data.program_opened == 0, "program files opened: 0");
    }
    return finish();
#endif
}
