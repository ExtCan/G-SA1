// bind_skinmodel.cpp - custom skins from files (1.0.0-beta1b, lane r1b-module; sadc docs/research/gsa1_100_skins.md 3.10 with Review 2, 3.3's libsa1 API,
// 3.7's pictures): the Lua side of libsa1's sa1_skin_check / sa1_skin_preload / sa1_skin_release / sa1_skin_pictures / sa1_skin_pictures_selftest /
// sa1_character_skin_frame. Features gsa1.FEATURES.skin_file = 1 and skin_pics = 1. The owner's answers 31-42 (rounds plan 14.1bp, 14.1br): beta 1b draws a
// custom skin's plain parts only (Super Sonic, upgrade pieces, the aura file and the quills are beta 1c: their numbers are reported as libsa1 gives them).
// 1.0.0-beta2 (beta 1c's part, lane b2-1c-gsa1; sadc build/research/plan100b2/1c D-1c-8): with libsa1's SA1_API_SKIN_SUPER the linked libsa1 draws a file
// skin's Super body and ball, upgrade pieces, aura file and quills: gsa1.FEATURES.skin_file = 2 and gsa1.SKIN_FILE.SUPER = 1 (the addon's rows and
// GSA1.Skins.TurnsSuper need them); the description's super_glow_r, _g, _b (the owner's answer 52) reach sa1_skin_file_desc.super_glow_rgb (read_desc).
//   gsa1.SkinCheck(desc)    -> ok, report      parse, tell the roles and the picture sets; nothing kept, no slot taken, no picture decoded
//   gsa1.SkinPreload(desc)  -> ok, report      load (or find) the skin, decode its pictures into archive 64 + slot (report.slot, archive, generation)
//   gsa1.SkinRelease(id)    -> true | false, message, code      a file skin nothing wears: its slot, archive and memory freed
//   gsa1.SkinPictures(desc) -> ok, report      re-make the loaded skin's pictures in place (generation + 1: T10)
//   gsa1.SkinPicSelfTest()  -> ok, line        libsa1's decoders on libsa1's own samples, inside the owner's Garry's Mod (T11)
//   gsa1.SkinFrame(char id) -> table | nil, message, code         the last pair's read-out of a character wearing a file skin
//   gsa1.SkinState(char id) -> { slot, archive, voiceless, voices_muted } | nil, message, code
//   gsa1.TextureNames(kind, archive) -> { name, ... }, { global index, ... } | nil, message, code   a character archive's entry names, no pixels
//   gsa1.SkinCheckStart / SkinCheckPoll / SkinCheckDrop / SkinCheckState (1.0.0-beta1b2, feature skin_async): SkinCheck on a thread and context of its own,
//                              so the check pass never stops a frame (below, "THE CHECK ON ITS OWN THREAD")
//   gsa1.SkinHeld()         -> the bytes of skin files a call under way points at: 0 between calls BY CONSTRUCTION (r1b-verify-module's fail 8: it
//                              cannot see a kept copy). That the module keeps no byte rests on SkinArgs living on the stack and pointing into the desc's
//                              own Lua strings (skin_args.hpp), and on GM1's measure of the process's private bytes over many calls (feat_skinmodel_real.lua)
// desc: feat/sh_skins.lua K.FileDesc (source = "file", id, base_kind, upgrade_compat, glow_*, trail_*) with the call's extra (files, items, and
// feat/cl_skinpics.lua's pics, missing, pic_max, life_icon), read by src/module/skin_args.hpp, every cap checked before libsa1 is called. No function here
// raises a Lua error: a bad argument answers false and a line. report: sa1_skin_report as a Lua table of words and numbers (3.10): the module adds the host's
// own file names only (never a label, never a picture's entry name).
#include <atomic>
#include <chrono>
#include <cmath>
#include <condition_variable>
#include <cstddef>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <deque>
#include <map>
#include <memory>
#include <mutex>
#include <string>
#include <thread>
#include <vector>
#ifdef _WIN32
#ifndef WIN32_LEAN_AND_MEAN
#define WIN32_LEAN_AND_MEAN
#endif
#ifndef NOMINMAX
#define NOMINMAX
#endif
#include <windows.h>
#endif

#include "../core/config.hpp"
#include "../core/prepare.hpp"
#include "../core/util.hpp"
#include "gsa1_feature.hpp"
#include "gsa1_module_internal.hpp"
#include "skin_args.hpp"

namespace gsa1 {
// SHA-256 (FIPS 180-4) of n bytes as 64 lower-case hex digits (fix-gsa1, skin_async 2: the mod.manifest check's hash of a skin's model files on the check's
// own thread; feat_skinmodel_binding_test's util.SHA256 is this too, so the made manifests and the module agree). No state, any thread.
std::string sha256_hex(const uint8_t *data, size_t len);
std::string sha256_hex(const uint8_t *data, size_t len)
{
    static const uint32_t K[64] = {
        0x428a2f98u, 0x71374491u, 0xb5c0fbcfu, 0xe9b5dba5u, 0x3956c25bu, 0x59f111f1u, 0x923f82a4u, 0xab1c5ed5u, 0xd807aa98u, 0x12835b01u, 0x243185beu, 0x550c7dc3u,
        0x72be5d74u, 0x80deb1feu, 0x9bdc06a7u, 0xc19bf174u, 0xe49b69c1u, 0xefbe4786u, 0x0fc19dc6u, 0x240ca1ccu, 0x2de92c6fu, 0x4a7484aau, 0x5cb0a9dcu, 0x76f988dau,
        0x983e5152u, 0xa831c66du, 0xb00327c8u, 0xbf597fc7u, 0xc6e00bf3u, 0xd5a79147u, 0x06ca6351u, 0x14292967u, 0x27b70a85u, 0x2e1b2138u, 0x4d2c6dfcu, 0x53380d13u,
        0x650a7354u, 0x766a0abbu, 0x81c2c92eu, 0x92722c85u, 0xa2bfe8a1u, 0xa81a664bu, 0xc24b8b70u, 0xc76c51a3u, 0xd192e819u, 0xd6990624u, 0xf40e3585u, 0x106aa070u,
        0x19a4c116u, 0x1e376c08u, 0x2748774cu, 0x34b0bcb5u, 0x391c0cb3u, 0x4ed8aa4au, 0x5b9cca4fu, 0x682e6ff3u, 0x748f82eeu, 0x78a5636fu, 0x84c87814u, 0x8cc70208u,
        0x90befffau, 0xa4506cebu, 0xbef9a3f7u, 0xc67178f2u};
    uint32_t h[8] = {0x6a09e667u, 0xbb67ae85u, 0x3c6ef372u, 0xa54ff53au, 0x510e527fu, 0x9b05688cu, 0x1f83d9abu, 0x5be0cd19u};
    auto rotr = [](uint32_t x, int r) { return (x >> r) | (x << (32 - r)); };
    auto block = [&](const uint8_t *b) {
        uint32_t w[64];
        for (int i = 0; i < 16; i++) w[i] = (uint32_t)b[4 * i] << 24 | (uint32_t)b[4 * i + 1] << 16 | (uint32_t)b[4 * i + 2] << 8 | (uint32_t)b[4 * i + 3];
        for (int i = 16; i < 64; i++) {
            const uint32_t s0 = rotr(w[i - 15], 7) ^ rotr(w[i - 15], 18) ^ (w[i - 15] >> 3);
            const uint32_t s1 = rotr(w[i - 2], 17) ^ rotr(w[i - 2], 19) ^ (w[i - 2] >> 10);
            w[i] = w[i - 16] + s0 + w[i - 7] + s1;
        }
        uint32_t a = h[0], bb = h[1], c = h[2], d = h[3], e = h[4], f = h[5], g = h[6], hh = h[7];
        for (int i = 0; i < 64; i++) {
            const uint32_t t1 = hh + (rotr(e, 6) ^ rotr(e, 11) ^ rotr(e, 25)) + ((e & f) ^ (~e & g)) + K[i] + w[i];
            const uint32_t t2 = (rotr(a, 2) ^ rotr(a, 13) ^ rotr(a, 22)) + ((a & bb) ^ (a & c) ^ (bb & c));
            hh = g;
            g = f;
            f = e;
            e = d + t1;
            d = c;
            c = bb;
            bb = a;
            a = t1 + t2;
        }
        h[0] += a;
        h[1] += bb;
        h[2] += c;
        h[3] += d;
        h[4] += e;
        h[5] += f;
        h[6] += g;
        h[7] += hh;
    };
    size_t i = 0;
    if (data) {
        for (; i + 64 <= len; i += 64) block(data + i);
    }
    uint8_t tail[128];
    std::memset(tail, 0, sizeof tail);
    const size_t r = data ? len - i : 0;
    if (r) std::memcpy(tail, data + i, r);
    tail[r] = 0x80;
    const size_t tl = r + 1 + 8 <= 64 ? 64 : 128;
    const uint64_t bits = (uint64_t)len * 8u;
    for (int k = 0; k < 8; k++) tail[tl - 1 - k] = (uint8_t)(bits >> (8 * k));
    block(tail);
    if (tl == 128) block(tail + 64);
    char out[72];
    for (int k = 0; k < 8; k++) std::snprintf(out + 8 * k, 9, "%08x", (unsigned)h[k]);
    return std::string(out, 64);
}
}  // namespace gsa1

#if defined(SA1_API_SKIN_FILE)

namespace {

using namespace gsa1::mod;
using GarrysMod::Lua::ILuaBase;
namespace LT = GarrysMod::Lua::Type;

uint64_t g_held = 0;   // bytes of skin files referenced by a call under way (0 between calls)

// libsa1's last error as it is now ("" none)
std::string error_now(const sa1_context *ctx)
{
    const char *e = ctx ? sa1_last_error(ctx) : nullptr;
    return e ? std::string(e) : std::string();
}
// the words of a failed call: libsa1's last error when THIS call wrote it, else `own` and libsa1's status word. libsa1 keeps one message per context and
// never clears it, so a message equal to the one before the call is an older call's (r1b-fix-module, r1b-verify-module's fail 5: gsa1.TextureNames of an
// empty skin archive answered with the previous call's words, and a re-make of a skin never loaded answered fault "host" with no words at all)
std::string words_of(const sa1_context *ctx, const std::string &before, sa1_status st, const char *own)
{
    std::string now = error_now(ctx);
    if (!now.empty() && now != before) return now;
    std::string w = own && *own ? std::string(own) + " (" : std::string();
    w += sa1_status_string(st);
    if (own && *own) w += ")";
    return w;
}

const char *const ROLE[] = {"body", "curled", "ball", "ring", "shoes", "super_body", "super_ball", "head", "aura", "pickup_ring", "pickup_shoes", "other"};
const char *role_word(uint32_t r)
{
    if (r < sizeof ROLE / sizeof ROLE[0]) return ROLE[r];
    return r == SA1_SKIN_ROLE_REFUSED ? "refused" : "unknown";
}
const char *fault_word(uint32_t f)
{
    return f == SA1_SKIN_FAULT_FILES ? "files" : f == SA1_SKIN_FAULT_NOT_NOW ? "not_now" : f == SA1_SKIN_FAULT_HOST ? "host" : "";
}
const char *told_word(uint32_t t) { return t == SA1_SKIN_TOLD_HOST ? "host" : t == SA1_SKIN_TOLD_ORDER ? "order" : "measure"; }
const char *upg_word(uint32_t u)
{
    return u == SA1_SKIN_UPGRADES_PARTIAL ? "partial" : u == SA1_SKIN_UPGRADES_FULL ? "full" : u == SA1_SKIN_UPGRADES_AUTO ? "auto" : "none";
}
const char *set_word(uint32_t s) { return s == SA1_SKIN_SET_BASE ? "base" : s == SA1_SKIN_SET_SUPER ? "super" : s == SA1_SKIN_SET_HUD ? "hud" : "none"; }
const char *found_word(uint32_t f)
{
    return f == SA1_SKIN_FOUND_NODE ? "node" : f == SA1_SKIN_FOUND_ATTACH ? "attach" : f == SA1_SKIN_FOUND_OTHER ? "other" : f == SA1_SKIN_FOUND_KIND ? "kind" : "none";
}
// sa1_skin_pic_info.status / .why and sa1_skin_src_info.how, as libsa1's src/sa1_skin_pics.h numbers them (frozen at r1b-pics-header.done)
const char *status_word(uint32_t s)
{
    static const char *const w[] = {"ok", "no source", "no entry", "refused", "over"};
    return s < 5 ? w[s] : "unknown";
}
const char *why_text(uint32_t y)
{
    static const char *const w[] = {"",
                                    "no pictures for the set",
                                    "the pack has fewer entries",
                                    "its index.txt line names a file that is not there",
                                    "not a picture G-SA1 reads (unknown first bytes)",
                                    "a picture of a kind not read (BMP, TGA, GIF, a GameCube archive, ...)",
                                    "a PNG that breaks a rule",
                                    "a PNG with a bad CRC in a critical chunk",
                                    "its compressed data is broken, or longer or shorter than the picture",
                                    "a JPEG that breaks a rule",
                                    "a JPEG of a kind not read (arithmetic, lossless, hierarchical, 12-bit, CMYK)",
                                    "a DDS that breaks a rule, or short of its blocks",
                                    "a DDS of a kind not read (DX10 header, cube, volume, another format)",
                                    "a PVR the reader refuses",
                                    "a palettised or bump PVR (needs a palette file)",
                                    "its sides or pixels are over the caps",
                                    "the picture file or entry is over 8 MiB",
                                    "its archive (PVMX, PVM, PRS) was refused",
                                    "over the skin's 32 MiB of pictures",
                                    "over the call's budget of decoded pixels",
                                    "over the 64 MiB of picture bytes a skin hands over",
                                    "the bytes handed are not the whole file",
                                    "out of memory"};
    return y < sizeof w / sizeof w[0] ? w[y] : "another reason";
}
const char *how_word(uint32_t h)
{
    static const char *const w[] = {"named", "chosen", "measure", "candidate", "none", "colour"};
    return h < 6 ? w[h] : "unknown";
}
const char *format_word(uint32_t f)
{
    static const char *const w[] = {"", "png", "jpeg", "dds", "pvr"};
    return f < 5 ? w[f] : "";
}
const char *alpha_word(uint32_t a) { return a == SA1_TEXTURE_ALPHA_BINARY ? "1-bit" : a == SA1_TEXTURE_ALPHA_BLEND ? "graded" : "none"; }
const char *fill_word(uint32_t f)
{
    return f == 0xFFu ? "picture" : f == SA1_SKIN_MISSING_CHECKER ? "checker" : f == SA1_SKIN_MISSING_WHITE ? "white" : f == SA1_SKIN_MISSING_BASE ? "sonic" : "unknown";
}

// t[k] = { the names of the bits of `bits` } (upgrade bits: "ring", "shoes")
void raw_upg(ILuaBase *L, int t, const char *k, uint32_t bits)
{
    L->PushString(k);
    L->CreateTable();
    int a = L->Top();
    int n = 0;
    if (bits & SA1_UPGRADE_CRYSTAL_RING) {
        L->PushNumber(++n);
        L->PushString("ring");
        L->RawSet(a);
    }
    if (bits & SA1_UPGRADE_LIGHT_SPEED_SHOES) {
        L->PushNumber(++n);
        L->PushString("shoes");
        L->RawSet(a);
    }
    L->RawSet(t);
}

void raw_roles(ILuaBase *L, int t, const char *k, uint32_t bits)
{
    L->PushString(k);
    L->CreateTable();
    int a = L->Top();
    int n = 0;
    for (uint32_t r = 0; r < SA1_SKIN_ROLES && r < 32; r++) {
        if (bits & (1u << r)) {
            L->PushNumber(++n);
            L->PushString(role_word(r));
            L->RawSet(a);
        }
    }
    L->RawSet(t);
}

// the source name of a host pics index (0xFFFF: none)
const char *src_name(const gsa1::skinargs::SkinArgs &a, uint32_t i)
{
    return i < a.pics.size() && a.pics[i].name ? a.pics[i].name : nullptr;
}

// the report as a Lua table, left on the stack
void push_report(ILuaBase *L, const sa1_skin_report &r, const gsa1::skinargs::SkinArgs &a, bool loaded)
{
    L->CreateTable();
    int t = L->Top();
    raw_str(L, t, "fault", fault_word(r.fault));
    char reason[sizeof r.reason + 1];
    std::memcpy(reason, r.reason, sizeof r.reason);
    reason[sizeof r.reason] = 0;
    raw_str(L, t, "reason", scrubbed(reason));
    if (loaded && r.archive != 0xFFFFFFFFu) {
        raw_num(L, t, "slot", r.slot);
        raw_num(L, t, "archive", r.archive);
        raw_num(L, t, "generation", r.generation);
    }
    raw_roles(L, t, "roles_drawn", r.roles_drawn);
    raw_roles(L, t, "roles_unused", r.roles_unused);
    // the files, in the host's order
    L->PushString("files");
    L->CreateTable();
    int fa = L->Top();
    uint32_t nf = r.num_files < SA1_SKIN_FILE_MAX_FILES ? r.num_files : SA1_SKIN_FILE_MAX_FILES;
    for (uint32_t i = 0; i < nf; i++) {
        const sa1_skin_file_info &f = r.file[i];
        L->PushNumber(i + 1);
        L->CreateTable();
        int ft = L->Top();
        if (i < a.files.size() && a.files[i].name) raw_str(L, ft, "name", a.files[i].name);
        raw_str(L, ft, "role", role_word(f.role));
        raw_str(L, ft, "fault", fault_word(f.fault));
        raw_num(L, ft, "bytes", f.bytes);
        raw_num(L, ft, "version", f.version);
        raw_num(L, ft, "nodes", f.nodes);
        raw_num(L, ft, "depth", f.depth);
        char shape[16];
        std::snprintf(shape, sizeof shape, "%08X", (unsigned)f.shape);
        raw_str(L, ft, "shape", shape);
        raw_num(L, ft, "models", f.models);
        raw_num(L, ft, "points", f.points);
        raw_num(L, ft, "triangles", f.triangles);
        raw_num(L, ft, "textures", f.textures);
        raw_num(L, ft, "chunks", f.chunks);
        raw_num(L, ft, "hidden", f.hidden);
        raw_num(L, ft, "flattened", f.flattened);
        raw_num(L, ft, "vcolors", f.vcolors);
        raw_num(L, ft, "unit_over", f.unit_over);
        L->PushString("votes");
        L->CreateTable();
        int vt = L->Top();
        raw_num(L, vt, "action", f.votes_action);
        raw_num(L, vt, "object", f.votes_object);
        raw_num(L, vt, "other", f.votes_other);
        L->RawSet(ft);
        raw_str(L, ft, "told", told_word(f.told));
        raw_num(L, ft, "told_agrees", f.told_agrees);
        raw_num(L, ft, "head_rise", std::isfinite(f.head_rise) ? f.head_rise : 0.0);
        raw_num(L, ft, "rest_height", std::isfinite(f.rest_height) ? f.rest_height : 0.0);
        L->PushString("stitch");
        L->CreateTable();
        int st = L->Top();
        raw_num(L, st, "points", f.stitch_points);
        raw_num(L, st, "joins", f.stitch_joins);
        raw_num(L, st, "left", f.stitch_left);
        raw_num(L, st, "margin", std::isfinite(f.stitch_margin) ? f.stitch_margin : 0.0);
#if defined(SA1_API_SKIN_SMOOTH)
        // 1.0.0-beta1b2 (sadc docs/research/gsa1_100_jitter.md 4.7, 4.8; jit-weld's CONTRACT.md 3): the widened stitch's counts, only when libsa1's report
        // reaches them (struct_size); points (above) is exact + game + near. Absent with an older libsa1: feat/cl_modspage.lua then shows no stitch line
        if (r.struct_size >= offsetof(sa1_skin_report, stitch_rim_join) + sizeof r.stitch_rim_join) {
            raw_num(L, st, "exact", f.stitch_exact);
            raw_num(L, st, "near", f.stitch_near);
            raw_num(L, st, "game", f.stitch_game);
            raw_num(L, st, "game_joints", f.stitch_game_joints);
            raw_num(L, st, "rims", f.stitch_rims);
            raw_num(L, st, "rim_joins", f.stitch_rim_joins);
            raw_num(L, st, "open", f.stitch_open);
            raw_num(L, st, "open_far", std::isfinite(f.stitch_open_far) ? f.stitch_open_far : 0.0);
        }
#endif
        L->RawSet(ft);
        L->RawSet(fa);
    }
    L->RawSet(t);
    raw_num(L, t, "parts", r.parts);
    raw_num(L, t, "points", r.points);
    raw_num(L, t, "triangles", r.triangles);
    raw_num(L, t, "ball_points", r.ball_points);
    raw_num(L, t, "ball_triangles", r.ball_triangles);
    raw_num(L, t, "super_parts", r.super_parts);
    raw_num(L, t, "super_points", r.super_points);
    raw_num(L, t, "super_triangles", r.super_triangles);
    raw_num(L, t, "super_ball_triangles", r.super_ball_triangles);
    L->PushString("disc_head_rise");
    L->CreateTable();
    int dh = L->Top();
    raw_num(L, dh, "sonic", std::isfinite(r.disc_head_rise[0]) ? r.disc_head_rise[0] : 0.0);
    raw_num(L, dh, "super", std::isfinite(r.disc_head_rise[1]) ? r.disc_head_rise[1] : 0.0);
    L->RawSet(t);
    // the items (a Mod Loader data INI's), in the host's order
    if (!a.items.empty()) {
        L->PushString("items");
        L->CreateTable();
        int it = L->Top();
        for (size_t i = 0; i < a.items_out.size(); i++) {
            const sa1_skin_item_info &x = a.items_out[i];
            L->PushNumber((double)(i + 1));
            L->CreateTable();
            int xt = L->Top();
            raw_num(L, xt, "file", x.file == 0xFFFFFFFFu ? 0.0 : (double)x.file + 1.0);
            raw_str(L, xt, "found", found_word(x.found));
            raw_num(L, xt, "node", x.node);
            raw_num(L, xt, "also", x.also);
            L->RawSet(it);
        }
        L->RawSet(t);
    }
    raw_num(L, t, "items_found", r.items_found);
    raw_num(L, t, "items_missing", r.items_missing);
    raw_num(L, t, "items_other", r.items_other);
    raw_num(L, t, "roles_disagree", r.roles_disagree);
    raw_upg(L, t, "upg_own", r.upg_own);
    raw_upg(L, t, "upg_fit", r.upg_fit);
    raw_str(L, t, "upgrades_drawn", upg_word(r.upgrades_drawn));
    L->PushString("upg_dist");
    L->CreateTable();
    int ud = L->Top();
    for (int i = 0; i < 4; i++) {
        L->PushNumber(i + 1);
        L->PushNumber(std::isfinite(r.upg_dist[i]) ? r.upg_dist[i] : 0.0);
        L->RawSet(ud);
    }
    L->RawSet(t);
    raw_num(L, t, "aura_parts", r.aura_parts);
    raw_num(L, t, "aura_triangles", r.aura_triangles);
    raw_num(L, t, "quills_points", r.quills_points);
    raw_num(L, t, "quills_moved", r.quills_moved);
    L->PushString("stitch_joins");
    L->CreateTable();
    int sj = L->Top();
    int nj = 0;
    for (int i = 0; i < 16; i++) {
        if (r.stitch_join[i][2] == 0) continue;
        L->PushNumber(++nj);
        L->CreateTable();
        int jt = L->Top();
        raw_num(L, jt, "src", r.stitch_join[i][0]);
        raw_num(L, jt, "dst", r.stitch_join[i][1]);
        raw_num(L, jt, "points", r.stitch_join[i][2]);
        L->RawSet(sj);
    }
    L->RawSet(t);
#if defined(SA1_API_SKIN_SMOOTH)
    // 1.0.0-beta1b2 (4.7, 4.8): the BODY's first 16 joints with held edges, { src, dst, points } each (struct_size guarded, as the file counts above)
    if (r.struct_size >= offsetof(sa1_skin_report, stitch_rim_join) + sizeof r.stitch_rim_join) {
        L->PushString("stitch_rim_joins");
        L->CreateTable();
        int rj = L->Top();
        int nr = 0;
        for (int i = 0; i < 16; i++) {
            if (r.stitch_rim_join[i][2] == 0) continue;
            L->PushNumber(++nr);
            L->CreateTable();
            int jt = L->Top();
            raw_num(L, jt, "src", r.stitch_rim_join[i][0]);
            raw_num(L, jt, "dst", r.stitch_rim_join[i][1]);
            raw_num(L, jt, "points", r.stitch_rim_join[i][2]);
            L->RawSet(rj);
        }
        L->RawSet(t);
    }
#endif
    // the pictures, one per archive position (positions are 0-based, as gsa1.Texture's index)
    L->PushString("pictures");
    L->CreateTable();
    int pa = L->Top();
    uint32_t np = r.num_pics < SA1_SKIN_TEX_MAX ? r.num_pics : SA1_SKIN_TEX_MAX;
    for (uint32_t i = 0; i < np; i++) {
        const sa1_skin_pic_info &p = r.pic[i];
        L->PushNumber(i + 1);
        L->CreateTable();
        int pt = L->Top();
        raw_num(L, pt, "position", i);
        raw_str(L, pt, "set", set_word(p.set));
        raw_num(L, pt, "number", p.number);
        raw_str(L, pt, "status", status_word(p.status));
        raw_str(L, pt, "fill", fill_word(p.fill));
        raw_str(L, pt, "format", format_word(p.format));
        if (p.source != 0xFFFFu) {
            raw_num(L, pt, "source", (double)p.source + 1.0);
            if (const char *n = src_name(a, p.source)) raw_str(L, pt, "name", n);
        }
        raw_num(L, pt, "entry", p.entry);
        raw_num(L, pt, "w", p.src_w);
        raw_num(L, pt, "h", p.src_h);
        raw_num(L, pt, "held_w", p.w);
        raw_num(L, pt, "held_h", p.h);
        raw_str(L, pt, "alpha", alpha_word(p.alpha));
        raw_num(L, pt, "why", p.why);
        if (p.why) raw_str(L, pt, "why_text", why_text(p.why));
        raw_bool(L, pt, "reduced", p.reduced != 0);
        raw_bool(L, pt, "resampled", p.resampled != 0);
        L->RawSet(pa);
    }
    L->RawSet(t);
    // the sources, one per archive and group handed over (at most SA1_SKIN_SRC_INFO_MAX rows; num_srcs the true count)
    L->PushString("sources");
    L->CreateTable();
    int sa = L->Top();
    uint32_t ns = r.num_srcs < SA1_SKIN_SRC_INFO_MAX ? r.num_srcs : SA1_SKIN_SRC_INFO_MAX;
    for (uint32_t i = 0; i < ns; i++) {
        const sa1_skin_src_info &s = r.src[i];
        L->PushNumber(i + 1);
        L->CreateTable();
        int st = L->Top();
        raw_num(L, st, "source", (double)s.source + 1.0);
        if (const char *n = src_name(a, s.source)) raw_str(L, st, "name", n);
        raw_str(L, st, "kind", s.kind == SA1_SKIN_PIC_ARCHIVE ? "archive" : "group");
        raw_str(L, st, "set", s.how == 4 ? "none" : set_word(s.set));
        raw_str(L, st, "how", how_word(s.how));
        raw_str(L, st, "fault", s.fault ? why_text(s.fault) : "");
        raw_num(L, st, "entries", s.entries);
        L->PushString("score");
        L->CreateTable();
        int sc = L->Top();
        raw_num(L, sc, "base", s.score[SA1_SKIN_SET_BASE]);
        raw_num(L, sc, "super", s.score[SA1_SKIN_SET_SUPER]);
        raw_num(L, sc, "hud", s.score[SA1_SKIN_SET_HUD]);
        L->RawSet(st);
        raw_bool(L, st, "by_names", s.by_names != 0);
        if (s.colour != 0xFFFFu) raw_num(L, st, "colour", s.colour / 10.0);
        L->RawSet(sa);
    }
    L->RawSet(t);
    raw_num(L, t, "num_srcs", r.num_srcs);
    raw_num(L, t, "sources_more", r.num_srcs > ns ? (double)(r.num_srcs - ns) : 0.0);
    raw_num(L, t, "pics_bytes_held", r.pics_bytes_held);
    raw_num(L, t, "pics_ms", r.pics_ms);
    raw_num(L, t, "bytes_held", r.bytes_held);
    raw_num(L, t, "cell_points", r.cell_points);
    raw_num(L, t, "curled_parts", r.curled_parts);
    raw_num(L, t, "curled_triangles", r.curled_triangles);
    raw_bool(L, t, "head_used", r.head_used != 0);
    raw_num(L, t, "module_held", 0.0);         // (the module keeps no byte of a file after the call: SkinHeld)
}

// a file skin's description at stack index 1: false and a line (pushed) unless it is one
bool read_desc(ILuaBase *L, gsa1::skinargs::SkinArgs &a, int &ret)
{
    if (!L->IsType(1, LT::Table)) {
        ret = push_false_msg(L, "a file skin's description (a table: GSA1.Skins.DescOf of a custom skin)", "bad_argument");
        return false;
    }
    std::string err;
    if (!a.read(L, absidx(L, 1), err)) {
        ret = push_false_msg(L, scrubbed(err), "bad_argument");
        return false;
    }
    if (!a.is_file) {
        ret = push_false_msg(L, "not a file skin's description (source = \"file\")", "bad_argument");
        return false;
    }
#if defined(SA1_API_SKIN_SUPER)
    // 1.0.0-beta2 (the owner's answer 52, rounds plan 14.1bu): skin.ini super_glow, the glow's colour while the skin is Super, as super_glow_r, _g, _b, each
    // 0 to 1 (feat/cl_skinsfile.lua's desc_with sends them at the check and the first use; absent or all 0: the Super form's own glow). skin_args.hpp (no
    // lane's file this round) reads the rest of the description; these three go here into the file description's field, which libsa1 reads at the load
    // (sa1_skin_file_desc.super_glow_rgb, when struct_size covers it: SkinArgs sets struct_size to this libsa1.h's size and zeroes the struct first)
    {
        static const char *const k[3] = {"super_glow_r", "super_glow_g", "super_glow_b"};
        double sg[3] = {0.0, 0.0, 0.0};
        for (int i = 0; i < 3; i++) {
            gsa1::skinargs::get_number(L, absidx(L, 1), k[i], sg[i]);
            if (!(sg[i] >= 0.0 && sg[i] <= 1.0)) {
                ret = push_false_msg(L, "extras.skin: super_glow_r, super_glow_g, super_glow_b: 0 to 1", "bad_argument");
                return false;
            }
        }
        for (int i = 0; i < 3; i++) a.fd.super_glow_rgb[i] = (float)sg[i];
    }
#endif
    return true;
}

// one of sa1_skin_check / _preload / _pictures: ok, report
int skin_call(ILuaBase *L, sa1_status (*fn)(sa1_context *, const sa1_skin_desc *, sa1_skin_report *), bool loaded)
{
    gsa1::Session *se = session();
    gsa1::skinargs::SkinArgs a;
    int ret = 0;
    if (!read_desc(L, a, ret)) return ret;
    if (!se || !se->ready()) {
        L->PushBool(false);
        L->CreateTable();
        int t = L->Top();
        raw_str(L, t, "fault", "not_now");
        raw_str(L, t, "reason", "the disc is not loaded yet");
        return 2;
    }
    sa1_skin_report *r = new sa1_skin_report();
    std::memset(r, 0, sizeof *r);
    r->struct_size = sizeof *r;
    const std::string before = error_now(se->ctx());
    g_held = a.bytes_handed;
    sa1_status st = fn(se->ctx(), &a.d, r);
    g_held = 0;
    if (st != SA1_OK && r->fault == SA1_SKIN_FAULT_NONE) {
        // (libsa1 answered before it filled the report: its own words when this call wrote them)
        r->fault = st == SA1_ERR_NOT_LOADED ? SA1_SKIN_FAULT_NOT_NOW : st == SA1_ERR_INVALID_ARGUMENT ? SA1_SKIN_FAULT_HOST : SA1_SKIN_FAULT_FILES;
        std::snprintf(r->reason, sizeof r->reason, "%s", words_of(se->ctx(), before, st, "").c_str());
    } else if (st != SA1_OK && r->reason[0] == 0) {
        // (a fault without words: a re-make or a preload of a skin libsa1 does not hold, r1b-verify-module's fail 5)
        const char *own = fn == sa1_skin_pictures ? "no file skin with this identity is loaded: its pictures are made at its first use"
                          : fn == sa1_skin_preload && a.fd.num_files == 0 ? "no file skin with this identity is loaded, and no model file was handed"
                                                                       : "libsa1 gave no words for this answer";
        std::snprintf(r->reason, sizeof r->reason, "%s", words_of(se->ctx(), before, st, own).c_str());
    }
    L->PushBool(st == SA1_OK);
    push_report(L, *r, a, loaded && st == SA1_OK);
    if (st != SA1_OK) raw_str(L, L->Top(), "status", sa1_status_string(st));
    delete r;
    return 2;
}

GSA1_FN(gsa1_skinmodel_SkinCheck) { return skin_call(LUA, sa1_skin_check, false); }
GSA1_FN(gsa1_skinmodel_SkinPreload) { return skin_call(LUA, sa1_skin_preload, true); }
GSA1_FN(gsa1_skinmodel_SkinPictures) { return skin_call(LUA, sa1_skin_pictures, true); }

GSA1_FN(gsa1_skinmodel_SkinRelease)
{
    gsa1::Session *se = session();
    std::string id;
    if (!arg_string(LUA, 1, id, SA1_SKIN_ID_MAX) || id.empty()) {
        return push_false_msg(LUA, "SkinRelease(id): the skin's identity, 1 to 200 bytes", "bad_argument");
    }
    if (!se || !se->ready()) {
        return push_false_msg(LUA, "G-SA1 is not initialised (the disc is not loaded yet)", "not_ready");
    }
    const std::string before = error_now(se->ctx());
    sa1_status st = sa1_skin_release(se->ctx(), id.c_str());
    if (st != SA1_OK) {
        const char *own = st == SA1_ERR_NOT_FOUND ? "no file skin with this identity is loaded" : st == SA1_ERR_UNSUPPORTED ? "it is worn" : "";
        return push_false_msg(LUA, scrubbed(words_of(se->ctx(), before, st, own)),
                              st == SA1_ERR_NOT_FOUND ? "not_found" : st == SA1_ERR_UNSUPPORTED ? "worn" : "error");
    }
    LUA->PushBool(true);
    return 1;
}

GSA1_FN(gsa1_skinmodel_SkinPicSelfTest)
{
    char line[256];
    line[0] = 0;
    sa1_status st = sa1_skin_pictures_selftest(line, sizeof line);
    line[sizeof line - 1] = 0;
    LUA->PushBool(st == SA1_OK);
    LUA->PushString(line[0] ? line : sa1_status_string(st));
    return 2;
}

GSA1_FN(gsa1_skinmodel_SkinFrame)
{
    gsa1::Session *se = session();
    int32_t id = 0;
    if (!arg_int(LUA, 1, id, -2147483648.0, 2147483647.0)) {
        return push_nil_msg(LUA, "SkinFrame(id): a character's id", "bad_argument");
    }
    if (!se || !se->ready()) {
        return push_nil_msg(LUA, "G-SA1 is not initialised (the disc is not loaded yet)", "not_ready");
    }
    sa1_skin_frame_info f;
    std::memset(&f, 0, sizeof f);
    f.struct_size = sizeof f;
    const std::string before = error_now(se->ctx());
    sa1_status st = sa1_character_skin_frame(se->ctx(), (sa1_character_id)id, &f);
    if (st != SA1_OK) {
        return push_nil_msg(LUA, scrubbed(words_of(se->ctx(), before, st, st == SA1_ERR_NOT_FOUND ? "no such character" : "")),
                            st == SA1_ERR_NOT_FOUND ? "not_found" : st == SA1_ERR_UNSUPPORTED ? "unsupported" : "error");
    }
    LUA->CreateTable();
    int t = LUA->Top();
    raw_num(LUA, t, "pairs", f.pairs);
    raw_num(LUA, t, "upg_shown", f.upg_shown);
    raw_num(LUA, t, "upg_own_drawn", f.upg_own_drawn);
    raw_num(LUA, t, "upg_game_drawn", f.upg_game_drawn);
    raw_num(LUA, t, "upg_plain", f.upg_plain);
    raw_num(LUA, t, "aura_passes", f.aura_passes);
    raw_num(LUA, t, "aura_parts", f.aura_parts);
    raw_num(LUA, t, "quills_found", f.quills_found);
    raw_num(LUA, t, "quills_moved", f.quills_moved);
    raw_num(LUA, t, "quills_largest", std::isfinite(f.quills_largest) ? f.quills_largest : 0.0);
    raw_bool(LUA, t, "super_pair", f.super_pair != 0);
    raw_num(LUA, t, "stitch_sealed", f.stitch_sealed);
    raw_num(LUA, t, "parts", f.parts);
    raw_num(LUA, t, "triangles", f.triangles);
    raw_bool(LUA, t, "ball", f.ball != 0);
    raw_bool(LUA, t, "curled", f.curled != 0);
    raw_num(LUA, t, "plant_shift", std::isfinite(f.plant_shift) ? f.plant_shift : 0.0);
#if defined(SA1_API_SKIN_SMOOTH)
    // 1.0.0-beta1b2 (4.2, 4.7, 4.8): the rim points held this pair, and D9's target T that plant_shift (the smoothed S) follows; struct_size guarded
    if (f.struct_size >= offsetof(sa1_skin_frame_info, plant_target) + sizeof f.plant_target) {
        raw_num(LUA, t, "rims_held", f.rims_held);
        raw_num(LUA, t, "plant_target", std::isfinite(f.plant_target) ? f.plant_target : 0.0);
    }
#endif
    return 1;
}

GSA1_FN(gsa1_skinmodel_SkinState)
{
    gsa1::Session *se = session();
    int32_t id = 0;
    if (!arg_int(LUA, 1, id, -2147483648.0, 2147483647.0)) {
        return push_nil_msg(LUA, "SkinState(id): a character's id", "bad_argument");
    }
    if (!se || !se->ready()) {
        return push_nil_msg(LUA, "G-SA1 is not initialised (the disc is not loaded yet)", "not_ready");
    }
    gsa1::Character *c = se->get(id);
    if (!c) {
        return push_nil_msg(LUA, "no such character", "not_found");
    }
    LUA->CreateTable();
    int t = LUA->Top();
    uint32_t archive = 0;
    if (sa1_character_skin_archive(se->ctx(), (sa1_character_id)id, &archive) == SA1_OK) {
        raw_num(LUA, t, "archive", archive);
        raw_num(LUA, t, "slot", (double)archive - SA1_ARCHIVE_SKIN_FIRST);
    }
    raw_bool(LUA, t, "voiceless", c->voiceless);
    raw_num(LUA, t, "voices_muted", (double)c->voices_muted);
    return 1;
}

// gsa1.TextureNames(kind, archive) -> { name, ... }, { global index, ... } | nil, message, code: a character archive's PVM entry names (sa1_texture_get's
// `name`) and global indexes, no pixels; a skin archive (64-79) gives its positions' own names (s<set>n<number>...), never a mod's entry name
GSA1_FN(gsa1_skinmodel_TextureNames)
{
    gsa1::Session *se = session();
    int32_t kind = 0, archive = 0;
    if (!arg_int(LUA, 1, kind, 0.0, 64.0) || !arg_int(LUA, 2, archive, 0.0, (double)SA1_ARCHIVE_SKIN_LAST)) {
        return push_nil_msg(LUA, "TextureNames(kind, archive)", "bad_argument");
    }
    if (!se || !se->ready()) {
        return push_nil_msg(LUA, "G-SA1 is not initialised (the disc is not loaded yet)", "not_ready");
    }
    const char *aname = nullptr;
    uint32_t n = 0;
    const std::string before = error_now(se->ctx());
    sa1_status st = sa1_texture_archive(se->ctx(), kind, (uint32_t)archive, &aname, &n);
    if (st != SA1_OK) {
        // (sa1_texture_archive writes no message: never an older call's words, r1b-verify-module's fail 5)
        const char *own = archive >= (int32_t)SA1_ARCHIVE_SKIN_FIRST ? "no archive of this kind and number (a skin archive holds nothing until a skin is loaded there)"
                                                                     : "no archive of this kind and number";
        return push_nil_msg(LUA, scrubbed(words_of(se->ctx(), before, st, own)), st == SA1_ERR_NOT_FOUND ? "not_found" : "error");
    }
    LUA->CreateTable();
    int names = LUA->Top();
    LUA->CreateTable();
    int gbix = LUA->Top();
    for (uint32_t i = 0; i < n && i < 4096; i++) {
        sa1_texture_info ti;
        std::memset(&ti, 0, sizeof ti);
        ti.struct_size = sizeof ti;
        if (sa1_texture_get(se->ctx(), kind, (uint32_t)archive, i, &ti) != SA1_OK) continue;
        LUA->PushNumber(i + 1);
        LUA->PushString(ti.name ? ti.name : "");
        LUA->RawSet(names);
        LUA->PushNumber(i + 1);
        LUA->PushNumber(ti.global_index);
        LUA->RawSet(gbix);
    }
    return 2;
}

GSA1_FN(gsa1_skinmodel_SkinHeld)
{
    LUA->PushNumber((double)g_held);
    return 1;
}

// ---- THE CHECK ON ITS OWN THREAD (1.0.0-beta1b2; the owner's log of 2026-11-21: the game stopped for seconds while skins loaded) ----------------------
// gsa1.SkinCheckStart(desc[, sha256]) -> job | false, report     the description read and every byte it points at COPIED (the job owns them), then queued
// gsa1.SkinCheckPoll(job[, wait]) -> nil, "busy" | ok, report[, sha256s]   SkinCheck's own two answers, once (the job is forgotten); wait = true blocks until
//                              done; sha256s (when the start asked): { [model file name] = its SHA-256, 64 lower-case hex digits }
// gsa1.SkinCheckDrop(job) -> true | false                 a job nobody wants any more (its answer is thrown away)
// gsa1.SkinCheckState() -> { state, jobs, queued, checks, starts, check_ms, load_ms, running, error }
// libsa1.h: sa1_skin_check is a game-thread call of ITS context ("not thread-safe; different contexts may be used from different threads", libsa1.h:13).
// So the check runs on a context of its own: the worker's, which loads the disc of the module's config once (the same characters and the same Super
// forms as the session's load, without the world images, which a check never reads) and checks one skin after another; idle 15 s, it unloads and the
// thread ends. Its libsa1 lines reach the session's log (Session::log_line is thread-safe) while a check runs, never its own load's lines (they would
// repeat the session's). A worker that cannot load answers fault "host" with async = "failed": the caller then checks on the game thread
// (feat/cl_skinsfile.lua). The report is libsa1's own for the same bytes on the same disc: the answer of SkinCheck.
// skin_async 2 (fix-gsa1; v-gsa1's MEDIUM 3: util.SHA256 of a large model file was one step on the game thread): SkinCheckStart(desc, true) also hashes
// every model file of the job on the worker, and SkinCheckPoll's answer then has a third value, { [file name] = SHA-256 as 64 lower-case hex digits }:
// the Mod Loader branch's mod.manifest check (feat/cl_skinsmod.lua B.ShaCheck) uses those instead of util.SHA256 inside the load's job.
struct CheckJob {
    uint32_t id = 0;
    gsa1::skinargs::SkinArgs a;                 // read on the game thread, in place (its pointers point into itself and into `blobs`)
    std::vector<std::string> blobs;             // the job's copies of the model, picture and label bytes
    std::unique_ptr<sa1_skin_report> rep;
    sa1_status st = SA1_OK;
    bool failed = false;                        // the worker has no disc: the caller checks on the game thread
    std::string failed_words;
    double ms = 0.0;                            // the check's own time on the worker
    bool done = false, dropped = false;
    bool want_sha = false;                      // SkinCheckStart(desc, true): the model files' SHA-256 too
    std::vector<std::string> sha;               // (one a model file, in a.files' order, when want_sha)
};

class Checker {
public:
    std::mutex m;
    std::condition_variable cv;
    std::deque<std::shared_ptr<CheckJob>> queue;
    std::map<uint32_t, std::shared_ptr<CheckJob>> jobs;      // every job not yet answered
    std::thread t;
    bool running = false, stop = false;
    uint32_t next_id = 1;
    std::string disc;                                         // the disc of the next load (the config's, read on the game thread)
    // the worker's (read under m for SkinCheckState)
    std::string state = "idle", error, loaded_disc;
    double load_ms = 0.0, check_ms = 0.0;
    uint64_t checks = 0, starts = 0;                          // (starts: threads started, the game thread's count under m)
    sa1_context *ctx = nullptr;                               // the worker's own; touched by the worker only (and by stop_join after the join)
    bool failed_disc_set = false;                             // the worker's: a load of this disc failed in this thread's life
    std::string failed_disc;
    std::atomic<bool> forward{false};

    ~Checker() { stop_join(); }

    static void log_cb(void *user, int32_t level, const char *message)
    {
        Checker *c = static_cast<Checker *>(user);
        gsa1::Session *se = gsa1::mod::session();
        if (c && c->forward.load() && se && message) se->log_line(level, message);
    }

    bool load_ctx(const std::string &path, std::string &err, double &ms)
    {
        double t0 = gsa1::now_ms();
        sa1_host h;
        sa1_host_defaults(&h);
        h.user = this;
        h.log = log_cb;
        h.log_level = SA1_LOG_INFO;
        sa1_context *c = nullptr;
        sa1_status st = sa1_init(&h, &c);
        if (SA1_FAILED(st) || !c) {
            err = std::string("sa1_init failed: ") + sa1_status_string(SA1_FAILED(st) ? st : SA1_ERR_OUT_OF_MEMORY);
            return false;
        }
        sa1_coords co;
        gsa1::source_coords(co);
        sa1_set_coords(c, &co);
        sa1_load_options lo;
        std::memset(&lo, 0, sizeof lo);
        lo.struct_size = sizeof lo;
        lo.characters = gsa1::playable_kinds();
        lo.flags = SA1_LOAD_DEFAULT;
#if defined(SA1_API_SUPER)
        lo.flags |= SA1_LOAD_SUPER_FORMS;
#endif
        st = sa1_load_disc(c, path.c_str(), &lo);
        ms = gsa1::now_ms() - t0;
        if (SA1_FAILED(st)) {
            err = std::string("the disc could not be loaded on the check's thread (") + sa1_status_string(st) + ")";
            sa1_shutdown(c);
            return false;
        }
        ctx = c;
        return true;
    }

    // how long the worker waits for work before it unloads and ends: 15 s; GSA1_CHECK_IDLE_MS (5 .. 15000) shortens it for a test of the exit
    // (tests/feat_skinload_real.lua LD5, through feat_skinmodel_binding_test's host_setenv); read at each wait
    static std::chrono::milliseconds idle_after()
    {
        long ms = 15000;
        char buf[32] = {0};
#if defined(_WIN32)
        DWORD n = GetEnvironmentVariableA("GSA1_CHECK_IDLE_MS", buf, (DWORD)sizeof buf);
        const char *e = (n > 0 && n < sizeof buf) ? buf : nullptr;
#else
        const char *e = std::getenv("GSA1_CHECK_IDLE_MS");
#endif
        if (e && *e) {
            long v = std::strtol(e, nullptr, 10);
            if (v >= 5 && v <= 15000) ms = v;
        }
        return std::chrono::milliseconds(ms);
    }

    void run()
    {
        for (;;) {
            std::shared_ptr<CheckJob> j;
            std::string want;
            {
                std::unique_lock<std::mutex> lk(m);
                bool idle = false;
                while (!stop && queue.empty()) {
                    if (cv.wait_for(lk, idle_after()) == std::cv_status::timeout && queue.empty()) {
                        idle = true;
                        break;
                    }
                }
                if (stop || idle) {
                    // (fix-gsa1, v-gsa1's MEDIUM: the end is decided HERE, under the lock that SkinCheckStart queues under: from now on this thread takes no
                    // job, and every later start sees running == false and joins this thread before it starts the next; a job queued before this point is
                    // seen by the queue.empty() above and taken. Before, running stayed true until after the unload, so a job queued in that window
                    // waited for ever, and a start just after it could assign a thread that was still joinable: std::terminate)
                    running = false;
                    break;
                }
                j = queue.front();
                queue.pop_front();
                want = disc;
                if ((ctx == nullptr || want != loaded_disc) && !(failed_disc_set && failed_disc == want)) state = "loading";
            }
            if (ctx != nullptr && want != loaded_disc) {
                sa1_shutdown(ctx);
                ctx = nullptr;
            }
            if (ctx == nullptr && !(failed_disc_set && failed_disc == want)) {
                std::string err;
                double ms = 0.0;
                bool ok = !want.empty() && load_ctx(want, err, ms);
                if (!ok) {
                    failed_disc_set = true;          // (once a thread's life: every later job of this disc is answered at once)
                    failed_disc = want;
                }
                std::lock_guard<std::mutex> lk(m);
                load_ms = ms;
                if (ok) {
                    loaded_disc = want;
                    state = "ready";
                    error.clear();
                } else {
                    loaded_disc.clear();
                    state = "failed";
                    error = want.empty() ? std::string("no disc in the module's config") : err;
                }
            }
            if (ctx == nullptr) {
                std::lock_guard<std::mutex> lk(m);
                j->failed = true;
                j->failed_words = error;
                j->done = true;
                cv.notify_all();
                continue;
            }
            j->rep.reset(new sa1_skin_report());
            std::memset(j->rep.get(), 0, sizeof *j->rep);
            j->rep->struct_size = sizeof *j->rep;
            const std::string before = error_now(ctx);
            double t0 = gsa1::now_ms();
            forward.store(true);
            sa1_status st = sa1_skin_check(ctx, &j->a.d, j->rep.get());
            forward.store(false);
            j->ms = gsa1::now_ms() - t0;
            j->st = st;
            sa1_skin_report *r = j->rep.get();
            // (the words of skin_call's, from this context's own messages)
            if (st != SA1_OK && r->fault == SA1_SKIN_FAULT_NONE) {
                r->fault = st == SA1_ERR_NOT_LOADED ? SA1_SKIN_FAULT_NOT_NOW : st == SA1_ERR_INVALID_ARGUMENT ? SA1_SKIN_FAULT_HOST : SA1_SKIN_FAULT_FILES;
                std::snprintf(r->reason, sizeof r->reason, "%s", words_of(ctx, before, st, "").c_str());
            } else if (st != SA1_OK && r->reason[0] == 0) {
                std::snprintf(r->reason, sizeof r->reason, "%s", words_of(ctx, before, st, "libsa1 gave no words for this answer").c_str());
            }
            if (j->want_sha) {
                j->sha.reserve(j->a.files.size());
                for (const sa1_skin_file &f : j->a.files) j->sha.push_back(gsa1::sha256_hex(f.bytes, (size_t)f.size));
            }
            std::lock_guard<std::mutex> lk(m);
            checks++;
            check_ms += j->ms;
            j->done = true;
            cv.notify_all();
        }
        // idle or stopped (running is false already): the context goes, the thread ends; the next start joins this thread first, then starts both again
        if (ctx != nullptr) {
            sa1_shutdown(ctx);
            ctx = nullptr;
        }
        std::lock_guard<std::mutex> lk(m);
        loaded_disc.clear();
        if (state != "failed") state = "idle";
        cv.notify_all();
    }

    // game thread (SkinCheckStart after it queued, SkinCheckPoll while it waits): a thread that decided to end is joined (it may still be unloading:
    // a few ms), every time one is found, so a std::thread is never assigned while joinable; then a new one starts when none runs
    void ensure_running()
    {
        std::unique_lock<std::mutex> lk(m);
        while (!running && t.joinable()) {
            std::thread old = std::move(t);
            lk.unlock();
            old.join();
            lk.lock();
        }
        if (!running) {
            stop = false;
            if (state == "failed") state = "idle";     // (a new job tries the load again: the disc may be there now)
            running = true;
            starts++;
            failed_disc_set = false;
            failed_disc.clear();
            t = std::thread([this]() { run(); });
        }
    }

    // gsa1.Shutdown / the module's close: the running check finishes, every job is forgotten, the context goes
    void stop_join()
    {
        {
            std::lock_guard<std::mutex> lk(m);
            stop = true;
            queue.clear();
            jobs.clear();
            cv.notify_all();
        }
        if (t.joinable()) t.join();
        std::lock_guard<std::mutex> lk(m);
        running = false;
        stop = false;
        state = "idle";
    }
};

Checker &checker()
{
    static Checker c;
    return c;
}

// every byte the description points at, copied into the job (labels one by one: each is a slice of the data INI's text)
void own_bytes(CheckJob &j)
{
    gsa1::skinargs::SkinArgs &a = j.a;
    j.blobs.reserve(a.files.size() + a.items.size() + a.pics.size());
    for (sa1_skin_file &f : a.files) {
        j.blobs.emplace_back(reinterpret_cast<const char *>(f.bytes), (size_t)f.size);
        f.bytes = reinterpret_cast<const uint8_t *>(j.blobs.back().data());
    }
    for (sa1_skin_item &it : a.items) {
        j.blobs.emplace_back(it.label, (size_t)it.label_len);
        it.label = j.blobs.back().data();
    }
    for (sa1_skin_pic_src &ps : a.pics) {
        j.blobs.emplace_back(reinterpret_cast<const char *>(ps.bytes), (size_t)ps.size);
        ps.bytes = reinterpret_cast<const uint8_t *>(j.blobs.back().data());
    }
}

GSA1_FN(gsa1_skinmodel_SkinCheckStart)
{
    gsa1::Session *se = session();
    std::shared_ptr<CheckJob> j = std::make_shared<CheckJob>();
    int ret = 0;
    if (!read_desc(LUA, j->a, ret)) return ret;
    if (!se || !se->ready()) {
        LUA->PushBool(false);
        LUA->CreateTable();
        int t = LUA->Top();
        raw_str(LUA, t, "fault", "not_now");
        raw_str(LUA, t, "reason", "the disc is not loaded yet");
        return 2;
    }
    gsa1::Config cfg;
    std::string err;
    if (!gsa1::load_config(cfg, err) || cfg.disc.empty()) {
        // (no config: the caller checks on the game thread, as with a worker that cannot load)
        LUA->PushBool(false);
        LUA->CreateTable();
        int t = LUA->Top();
        raw_str(LUA, t, "fault", "host");
        raw_str(LUA, t, "reason", "the check's thread has no disc (the module's config names none)");
        raw_str(LUA, t, "async", "failed");
        return 2;
    }
    own_bytes(*j);
    j->want_sha = LUA->IsType(2, LT::Bool) && LUA->GetBool(2);
    Checker &c = checker();
    uint32_t id = 0;
    {
        std::lock_guard<std::mutex> lk(c.m);
        c.disc = cfg.disc;
        id = c.next_id++;
        if (c.next_id == 0 || c.next_id > 2000000000u) c.next_id = 1;
        j->id = id;
        c.jobs[id] = j;
        c.queue.push_back(j);
        c.cv.notify_all();
    }
    // (after the job is queued, fix-gsa1: a worker that decided to end before the push is joined and a new one started; one that had not decided
    // yet sees the job. Before, the check came first, and a worker that timed out between the check and the push left the job with no thread)
    c.ensure_running();
    LUA->PushNumber((double)id);
    return 1;
}

GSA1_FN(gsa1_skinmodel_SkinCheckPoll)
{
    int32_t id = 0;
    if (!arg_int(LUA, 1, id, 1.0, 2147483647.0)) {
        return push_nil_msg(LUA, "SkinCheckPoll(job[, wait]): a job of gsa1.SkinCheckStart", "bad_argument");
    }
    const bool wait = LUA->IsType(2, LT::Bool) && LUA->GetBool(2);
    Checker &c = checker();
    std::shared_ptr<CheckJob> j;
    {
        std::unique_lock<std::mutex> lk(c.m);
        auto it = c.jobs.find((uint32_t)id);
        if (it == c.jobs.end()) {
            lk.unlock();
            return push_nil_msg(LUA, "no such check (answered already, dropped, or the module was shut down)", "not_found");
        }
        j = it->second;
        // (fix-gsa1: a job never waits on no worker: one that ended is joined and replaced first, and a wait looks again every 250 ms)
        while (!j->done && c.jobs.find((uint32_t)id) != c.jobs.end()) {
            if (!c.running) {
                lk.unlock();
                c.ensure_running();
                lk.lock();
                continue;
            }
            if (!wait) break;
            c.cv.wait_for(lk, std::chrono::milliseconds(250));
        }
        if (!j->done) {
            if (c.jobs.find((uint32_t)id) == c.jobs.end()) {
                lk.unlock();
                return push_nil_msg(LUA, "no such check (the module was shut down)", "not_found");
            }
            lk.unlock();
            LUA->PushNil();
            LUA->PushString("busy");
            return 2;
        }
        c.jobs.erase((uint32_t)id);
    }
    if (j->failed) {
        LUA->PushBool(false);
        LUA->CreateTable();
        int t = LUA->Top();
        raw_str(LUA, t, "fault", "host");
        raw_str(LUA, t, "reason", scrubbed(j->failed_words));
        raw_str(LUA, t, "async", "failed");
        return 2;
    }
    LUA->PushBool(j->st == SA1_OK);
    push_report(LUA, *j->rep, j->a, false);
    if (j->st != SA1_OK) raw_str(LUA, LUA->Top(), "status", sa1_status_string(j->st));
    raw_num(LUA, LUA->Top(), "check_ms", j->ms);
    if (!j->want_sha || j->sha.size() != j->a.files.size()) return 2;
    LUA->CreateTable();
    int t = LUA->Top();
    for (size_t i = 0; i < j->a.files.size(); i++) {
        const char *nm = j->a.files[i].name;
        if (nm && nm[0]) raw_str(LUA, t, nm, j->sha[i]);
    }
    return 3;
}

GSA1_FN(gsa1_skinmodel_SkinCheckDrop)
{
    int32_t id = 0;
    if (!arg_int(LUA, 1, id, 1.0, 2147483647.0)) {
        return push_false_msg(LUA, "SkinCheckDrop(job): a job of gsa1.SkinCheckStart", "bad_argument");
    }
    Checker &c = checker();
    std::lock_guard<std::mutex> lk(c.m);
    auto it = c.jobs.find((uint32_t)id);
    if (it == c.jobs.end()) {
        LUA->PushBool(false);
        return 1;
    }
    std::shared_ptr<CheckJob> j = it->second;
    for (auto q = c.queue.begin(); q != c.queue.end(); ++q) {
        if (*q == j) {
            c.queue.erase(q);
            break;
        }
    }
    j->dropped = true;
    c.jobs.erase(it);         // (a running one finishes on the worker; its answer has no reader)
    c.cv.notify_all();
    LUA->PushBool(true);
    return 1;
}

GSA1_FN(gsa1_skinmodel_SkinCheckState)
{
    Checker &c = checker();
    std::lock_guard<std::mutex> lk(c.m);
    LUA->CreateTable();
    int t = LUA->Top();
    raw_str(LUA, t, "state", c.state);
    raw_num(LUA, t, "jobs", (double)c.jobs.size());
    raw_num(LUA, t, "queued", (double)c.queue.size());
    raw_num(LUA, t, "checks", (double)c.checks);
    raw_num(LUA, t, "starts", (double)c.starts);
    raw_num(LUA, t, "check_ms", c.check_ms);
    raw_num(LUA, t, "load_ms", c.load_ms);
    raw_bool(LUA, t, "running", c.running);
    if (!c.error.empty()) raw_str(LUA, t, "error", scrubbed(c.error));
    return 1;
}

void skinasync_close(ILuaBase *) { checker().stop_join(); }
void skinasync_shutdown() { checker().stop_join(); }

const gsa1::FeatureFn k_skinasync_fns[] = {
    {"SkinCheckStart", gsa1_skinmodel_SkinCheckStart},
    {"SkinCheckPoll", gsa1_skinmodel_SkinCheckPoll},
    {"SkinCheckDrop", gsa1_skinmodel_SkinCheckDrop},
    {"SkinCheckState", gsa1_skinmodel_SkinCheckState},
};

const gsa1::FeatureFn k_skinfile_fns[] = {
    {"SkinCheck", gsa1_skinmodel_SkinCheck},
    {"SkinPreload", gsa1_skinmodel_SkinPreload},
    {"SkinRelease", gsa1_skinmodel_SkinRelease},
    {"SkinFrame", gsa1_skinmodel_SkinFrame},
    {"SkinState", gsa1_skinmodel_SkinState},
    {"SkinHeld", gsa1_skinmodel_SkinHeld},
    {"TextureNames", gsa1_skinmodel_TextureNames},
};
const gsa1::FeatureFn k_skinpics_fns[] = {
    {"SkinPictures", gsa1_skinmodel_SkinPictures},
    {"SkinPicSelfTest", gsa1_skinmodel_SkinPicSelfTest},
};

// gsa1.SKIN_FILE: libsa1's caps (the Lua side checks the same numbers before it reads a byte)
void skinfile_open(ILuaBase *L, int g)
{
    L->PushString("SKIN_FILE");
    L->CreateTable();
    int c = L->Top();
    raw_num(L, c, "MAX_FILES", SA1_SKIN_FILE_MAX_FILES);
    raw_num(L, c, "MAX_SIZE", SA1_SKIN_FILE_MAX_SIZE);
    raw_num(L, c, "MAX_TOTAL", SA1_SKIN_FILE_MAX_TOTAL);
    raw_num(L, c, "ID_MAX", SA1_SKIN_ID_MAX);
    raw_num(L, c, "NAME_MAX", SA1_SKIN_NAME_MAX);
    raw_num(L, c, "ITEMS_MAX", SA1_SKIN_ITEMS_MAX);
    raw_num(L, c, "LABEL_MAX", SA1_SKIN_LABEL_MAX);
    raw_num(L, c, "TEX_MAX", SA1_SKIN_TEX_MAX);
    raw_num(L, c, "PIC_FILE_MAX", SA1_SKIN_PIC_FILE_MAX);
    raw_num(L, c, "PIC_ARCHIVE_MAX", SA1_SKIN_PIC_ARCHIVE_MAX);
    raw_num(L, c, "PIC_TOTAL_MAX", SA1_SKIN_PIC_TOTAL_MAX);
    raw_num(L, c, "PIC_SOURCES_MAX", SA1_SKIN_PIC_SOURCES_MAX);
    raw_num(L, c, "SRC_INFO_MAX", SA1_SKIN_SRC_INFO_MAX);
#if defined(SA1_API_SKIN_SUPER)
    // 1.0.0-beta2 (D-1c-8): the linked libsa1 draws a file skin's Super body and ball, upgrade pieces, aura file and quills, and reads super_glow
    raw_num(L, c, "SUPER", 1);
#endif
    L->RawSet(g);
}

// the feature's version: 2 when the linked libsa1 draws beta 1c's parts (SA1_API_SKIN_SUPER), else beta 1b's 1
#if defined(SA1_API_SKIN_SUPER)
constexpr int kSkinFileVersion = 2;
#else
constexpr int kSkinFileVersion = 1;
#endif

}  // namespace

// skin_file 1 (1.0.0-beta1b): SkinCheck, SkinPreload, SkinRelease, SkinFrame, SkinState, SkinHeld, TextureNames, gsa1.SKIN_FILE
// skin_file 2 (1.0.0-beta2, with libsa1's SA1_API_SKIN_SUPER): the same functions; gsa1.SKIN_FILE.SUPER = 1; the description's super_glow_r, _g, _b
GSA1_FEATURE(skin_file, kSkinFileVersion, k_skinfile_fns, skinfile_open, nullptr, gsa1::kCloseDefault);
// skin_pics 1 (1.0.0-beta1b): SkinPictures, SkinPicSelfTest
GSA1_FEATURE(skin_pics, 1, k_skinpics_fns, nullptr, nullptr, gsa1::kCloseDefault);
// skin_async 1 (1.0.0-beta1b2): SkinCheckStart, SkinCheckPoll, SkinCheckDrop, SkinCheckState (the check on its own thread and context; closed first,
// while the session still exists: its log takes the worker's lines)
// skin_async 2 (fix-gsa1): SkinCheckStart(desc, true) hashes the model files on the worker (SkinCheckPoll's third answer); a job never waits on no worker
GSA1_FEATURE(skin_async, 2, k_skinasync_fns, nullptr, skinasync_close, gsa1::kCloseFirst);
GSA1_FEATURE_ON_SHUTDOWN(skin_async, skinasync_shutdown);
#endif  // SA1_API_SKIN_FILE
