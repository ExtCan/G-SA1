// G-SA1 module: the feature "cast" (1.0.0-beta2, lane b2-p2-module: sadc docs/research/gsa1_100_photo.md 4.5, 4.7, 4.12, 6, 8.2; master
// D7: gsa1.EmoteQueue lives here, not in bind_emote.cpp). Photo mode's cast: animation files (.saanim, read by libsa1's bounded parser
// from the bytes Lua hands over: the module never opens a file), the longer animation queue (up to 32 steps of four sources), Free
// Move's drawing transform and the silent switch of stepped frames. The addon's side is gsa1/feat/{sh,cl}_cast.lua, cl_cast_panel.lua,
// cl_anims.lua (lane b2-cast) and the photo menu (lane b2-menu).
//
// Lua API (feature version 1; GSA1.HasFeature("cast", 1)). Every function answers nil (or false), message, code on a refusal and never
// raises a Lua error. Codes: "bad_argument", "not_found" (no such character or animation), "unsupported" (refused now, or this libsa1
// has no animation files: SA1_API_MOTION / SA1_API_EMOTE_EX), "limit", "not_ready" (the disc is not loaded), "busy", "not_loaded" (a
// cutscene step whose animation is not loaded yet: gsa1.EmoteEventLoad(kind, index), then ask again), "fault", "error".
//   gsa1.MotionLoad(bytes [, name [, fps]]) -> id, info | nil, reason, code
//       sa1_motion_load on the bytes of an SA Tools .saanim (or a G-SA1 pose's .saanim.dat): 32 bytes .. SA1_MOTION_MAX_FILE (16 MiB),
//       a Lua string. reason: libsa1's sentence (gsa1_100_photo.md 6.4: "made by an older or newer SA Tools (version 3)", "damaged
//       (part 4: keys outside the file)", ...). name (at most 96 bytes; control characters become "?"): kept for MotionInfo and the
//       log only, never a path. fps (60 or 30; default 60): the rate `seconds` is given at. info = { id, parts, frames, seconds, type,
//       curves, copy_bytes, desc, name } (desc: the file's description, printable ASCII, "" when none)
//   gsa1.MotionInfo(id [, fps]) -> info | nil, reason, code         the info of a loaded animation (sa1_motion_info_get; the name MotionLoad got)
//   gsa1.MotionFits(id, kind) -> true, warn | nil, reason, code      sa1_motion_fits: its parts equal kind's body (0..8; 8: the Super
//       body); warn: libsa1's *warn (true would mean the fit check doubts the skeleton); libsa1 0.7's check never warns (lane b2-p1's
//       test L8 found no threshold that never warns on Sonic's own motions), so warn is false for every file whose part count fits
//   gsa1.MotionFree(id) -> true [, "busy"] | nil, reason, code       sa1_motion_free: the id is gone at once for every call; "busy" (a
//       second value) when a world's emote still plays its copy: its memory goes when the last holder lets go (libsa1's SA1_PARTIAL)
//   gsa1.EmoteQueue(id, steps [, flags [, link [, fps]]]) -> true | nil, reason, code
//       sa1_character_emote_ex. steps: an array of 1..gsa1.CAST.MAX_STEPS (32) tables { src = "row" / "extra" / "event" / "file",
//       index, play, speed, link }: index the row, the extra's index, the cutscene animation's index (EmoteList's "e<n>": n) or, for
//       "file", a MotionLoad id; play nil / gsa1.EMOTE.PLAY_DEFAULT / PLAY_ONCE / PLAY_LOOP or "default" / "once" / "loop" / "hold"
//       (only the last step may loop or hold: "hold" is PLAY_ONCE with gsa1.EMOTE.HOLD, its last frame kept); speed nil / 0 (its own
//       rate) or gsa1.EMOTE.SPEED_MIN .. SPEED_MAX (a file's own rate: fps file frames a second); link nil / -1 (the list's), 0 (none:
//       the step starts after a clear) or 1..120 pairs of blend (libsa1's unit). flags: gsa1.EMOTE.IN_AIR | KEEP_INPUT | NO_PROPS | NO_TRAIL | HOLD | CHAIN
//       and gsa1.CAST.APPEND (0x40, SA1_EMOTE_APPEND: behind the running queue, without a clear; "unsupported" when nothing plays; NOT in
//       gsa1.EMOTE, which is bind_emote.cpp's table). link: the list's blend
//       (nil / -1 = 8 pairs, 0..120, also the way back). fps: file frames a second at speed 1 for the "file" steps (60 or 30; nil = 60)
//   gsa1.CastDrawTransform(id, x, y, z [, yaw [, scale]]) -> true, gen | nil, reason, code
//       Free Move: the character's drawing moved by (x, y, z) host units (each within +-gsa1.CAST.OFFSET_MAX), turned by yaw degrees
//       about its drawn root and scaled by scale (gsa1.CAST.SCALE_MIN 0.25 .. SCALE_MAX 4, default 1) about it; applied by
//       gsa1.PrepareView to every vertex, normal, sprite and line it writes, so gsa1.EmitBatch and gsa1.DrawBatchNative draw it (the
//       sun shadow does not follow it: its picture and ground stay at the game's place). Any character id. Presentation only:
//       nothing of the game changes. gsa1.CastDrawTransform(id) (or an exact identity) clears it: the drawing is byte for byte the
//       untransformed one again. gen: the character's transform generation (+1 at each set or clear: a cached mesh is stale)
//   gsa1.CastDrawBounds(id) -> vertices, minx, miny, minz, maxx, maxy, maxz, gen | nil
//       what the last PrepareView wrote with the transform: the vertices and their box (host space, absolute); nil while no transform
//       is set or no view was prepared with it (the render bounds of a moved member; the cast's "transform on <k> vertices" line)
//   gsa1.SetSilent(id, on) -> true, dropped, kept | nil, reason, code
//       the silent switch of photo mode's stepped frames (gsa1_photo_step_sounds 0): while on, the character's one-shot sounds and
//       voices stay out of the mixer; a sound that lasts (a KEEP cue or a looping tone, told apart by the open sound banks:
//       gsa1.CAST.SILENT_KEEPS_LOOPS), a stop and a jingle pass. The events still reach Lua. dropped / kept: counts since the
//       character was made (one-shots held, lasting sounds kept)
//   gsa1.CAST = { MAX_STEPS, APPEND, SCALE_MIN, SCALE_MAX, OFFSET_MAX, MOTION_MAX_FILE, MOTION (true: this libsa1 reads animation files),
//       SILENT_KEEPS_LOOPS (true: the module tells loops from one-shots; else a silent character's sounds would all be kept) }
// The module's self-check lines (the session log, through gsa1.PollLog): "cast: module self-check: the drawing transform moved <k>
// vertices ..." (session.cpp, the first view prepared with a transform) and "cast: module self-check: silent switch on character <id>:
// <d> one-shot sounds held, <k> lasting sounds kept ..." (here, the first SetSilent(id, false) after a drop).
#include <cmath>
#include <cstdint>
#include <cstring>
#include <string>
#include <unordered_map>

#include "GarrysMod/Lua/Interface.h"

#include "../core/emote.hpp"
#include "../core/session.hpp"
#include "../core/util.hpp"
#include "gsa1_feature.hpp"
#include "gsa1_module_internal.hpp"

using GarrysMod::Lua::ILuaBase;
namespace LT = GarrysMod::Lua::Type;
using namespace gsa1::mod;

// this module reads animation files when libsa1 has both sections of lane b2-p1 (sadc docs/research/gsa1_100_b2.md 7.0 (c): every
// call into them stays behind their macros)
#if defined(SA1_API_MOTION) && defined(SA1_API_EMOTE_EX)
#define GSA1_CAST_MOTION 1
#endif

namespace {

#if defined(GSA1_CAST_MOTION)
const uint32_t kStepsMax = SA1_EMOTE_EX_MAX;
const uint32_t kAppend = SA1_EMOTE_APPEND;
const double kMaxFile = (double)SA1_MOTION_MAX_FILE;
#else
const uint32_t kStepsMax = 32u;         // (photo 8.1's numbers: the API this module offers, refused as "unsupported" without libsa1's)
const uint32_t kAppend = 0x40u;
const double kMaxFile = (double)(16u << 20);
#endif
const uint32_t kMinFile = 32u;
const size_t kNameMax = 96;
// the play rates of Emote (bind_emote.cpp's range: libsa1 src/sa1_emote.c's item check)
[[maybe_unused]] const double kSpeedMin = 1.0 / 64.0, kSpeedMax = 16.0;

bool arg_absent(ILuaBase *L, int i)
{
    int t = L->GetType(i);
    return t == LT::Nil || t == LT::None;
}

// a printable name for the info and the log (never a path: the module opens nothing)
std::string clean_name(const char *s, size_t n)
{
    std::string out;
    for (size_t i = 0; i < n && out.size() < kNameMax; i++) {
        unsigned char ch = (unsigned char)s[i];
        out.push_back(ch < 0x20 || ch == 0x7F ? '?' : (char)ch);
    }
    return out;
}

// the fps argument at i: nil = 60, else 60 or 30
bool arg_fps(ILuaBase *L, int i, double &fps)
{
    fps = 60.0;
    if (arg_absent(L, i)) {
        return true;
    }
    double v = 0.0;
    if (!arg_number(L, i, v) || (v != 60.0 && v != 30.0)) {
        return false;
    }
    fps = v;
    return true;
}

// an animation id (libsa1's sa1_motion_id: 1 .. 2^32 - 1)
bool arg_motion(ILuaBase *L, int i, uint32_t &out)
{
    double v = 0.0;
    if (!arg_number(L, i, v) || v < 1.0 || v > 4294967295.0 || v != std::floor(v)) {
        return false;
    }
    out = (uint32_t)v;
    return true;
}

gsa1::Character *char_arg(ILuaBase *L, int i, int32_t &id)
{
    gsa1::Session *se = session();
    if (!se || !arg_int(L, i, id, 1, 2147483647.0)) {
        return nullptr;
    }
    return se->get(id);
}

#if defined(GSA1_CAST_MOTION)
// what MotionLoad gave, kept for MotionInfo (forgotten by MotionFree and with the disc: cast_shutdown / cast_close)
struct Loaded {
    uint32_t parts = 0, frames = 0, type = 0, copy_bytes = 0, flags = 0;
    std::string desc, name;
};
std::unordered_map<uint32_t, Loaded> g_loaded;

const char *motion_code(sa1_status st)
{
#if defined(SA1_ERR_BUSY)
    if (st == SA1_ERR_BUSY) {
        return "busy";
    }
#endif
    return gsa1::emote_code(st);
}

std::string lib_error(sa1_context *ctx, sa1_status st)
{
    return scrubbed(gsa1::emote_error(ctx, st));
}

void push_info(ILuaBase *L, uint32_t id, const Loaded &m, double fps)
{
    L->CreateTable();
    int t = L->Top();
    raw_num(L, t, "id", id);
    raw_num(L, t, "parts", m.parts);
    raw_num(L, t, "frames", m.frames);
    raw_num(L, t, "seconds", (double)m.frames / fps);
    raw_num(L, t, "type", m.type);
    raw_bool(L, t, "curves", (m.flags & SA1_MOTIONF_CURVES) != 0);
    raw_num(L, t, "copy_bytes", m.copy_bytes);
    raw_str(L, t, "desc", m.desc);
    raw_str(L, t, "name", m.name);
}

// a field of the step table at absolute index t: a string (src, play)
bool step_string(ILuaBase *L, int t, const char *k, std::string &out, bool &present)
{
    L->PushString(k);
    L->RawGet(t);
    int ty = L->GetType(-1);
    present = ty != LT::Nil && ty != LT::None;
    bool ok = !present;
    if (ty == LT::String) {
        unsigned int n = 0;
        const char *s = L->GetString(-1, &n);
        if (s && n <= 16) {
            out.assign(s, n);
            ok = true;
        }
    }
    L->Pop();
    return ok;
}

// a numeric field (nil: absent): false when present and not a finite number
bool step_number(ILuaBase *L, int t, const char *k, double &out, bool &present)
{
    L->PushString(k);
    L->RawGet(t);
    int ty = L->GetType(-1);
    present = ty != LT::Nil && ty != LT::None;
    bool ok = !present;
    if (ty == LT::Number) {
        double v = L->GetNumber(-1);
        if (std::isfinite(v)) {
            out = v;
            ok = true;
        }
    }
    L->Pop();
    return ok;
}

// one step table -> a sa1_emote_step (false + what is wrong)
bool parse_step(ILuaBase *L, int t, bool last, sa1_emote_step &s, bool &hold, std::string &why)
{
    std::memset(&s, 0, sizeof s);
    std::string src, play_s;
    bool has = false, has_play_s = false;
    if (!step_string(L, t, "src", src, has) || !has) {
        why = "src \"row\", \"extra\", \"event\" or \"file\"";
        return false;
    }
    if (src == "row") s.source = SA1_EMOTE_ROW;
    else if (src == "extra") s.source = SA1_EMOTE_EXTRA;
    else if (src == "event") s.source = SA1_EMOTE_EVENT;
    else if (src == "file") s.source = SA1_EMOTE_MOTION;
    else {
        why = "src \"row\", \"extra\", \"event\" or \"file\"";
        return false;
    }
    double index = -1.0;
    if (!step_number(L, t, "index", index, has) || !has || index < 0.0 || index > 4294967295.0 || index != std::floor(index)) {
        why = "index a whole number (the row, the extra, the cutscene animation or a MotionLoad id)";
        return false;
    }
    s.index = (uint32_t)index;
    // play: a number of gsa1.EMOTE.PLAY_* or a word
    s.play = SA1_EMOTE_PLAY_DEFAULT;
    hold = false;
    double play_n = 0.0;
    bool has_play_n = false;
    L->PushString("play");
    L->RawGet(t);
    int pty = L->GetType(-1);
    L->Pop();
    if (pty == LT::String) {
        if (!step_string(L, t, "play", play_s, has_play_s)) {
            why = "play \"default\", \"once\", \"loop\" or \"hold\"";
            return false;
        }
        if (play_s == "default") s.play = SA1_EMOTE_PLAY_DEFAULT;
        else if (play_s == "once") s.play = SA1_EMOTE_PLAY_ONCE;
        else if (play_s == "loop") s.play = SA1_EMOTE_PLAY_LOOP;
        else if (play_s == "hold") {
            s.play = SA1_EMOTE_PLAY_ONCE;
            hold = true;
        } else {
            why = "play \"default\", \"once\", \"loop\" or \"hold\"";
            return false;
        }
    } else if (!step_number(L, t, "play", play_n, has_play_n)) {
        why = "play gsa1.EMOTE.PLAY_DEFAULT, PLAY_ONCE or PLAY_LOOP";
        return false;
    } else if (has_play_n) {
        if (play_n != (double)SA1_EMOTE_PLAY_DEFAULT && play_n != (double)SA1_EMOTE_PLAY_ONCE && play_n != (double)SA1_EMOTE_PLAY_LOOP) {
            why = "play gsa1.EMOTE.PLAY_DEFAULT, PLAY_ONCE or PLAY_LOOP";
            return false;
        }
        s.play = (int32_t)play_n;
    }
    if ((s.play == SA1_EMOTE_PLAY_LOOP || hold) && !last) {
        why = "only the last step may loop or hold";
        return false;
    }
    double speed = 0.0;
    if (!step_number(L, t, "speed", speed, has) || (has && speed != 0.0 && (speed < kSpeedMin || speed > kSpeedMax))) {
        why = "speed 0 (its own rate) or gsa1.EMOTE.SPEED_MIN .. SPEED_MAX";
        return false;
    }
    s.speed = (float)speed;
    double link = -1.0;
    if (!step_number(L, t, "link", link, has) || (has && (link != std::floor(link) || link < -1.0 || link > 120.0))) {
        why = "link -1 (the list's), 0 (none) or 1..120 pairs of blend";
        return false;
    }
    s.link = has ? (int32_t)link : -1;
    return true;
}
#endif

// ---- the silent switch's self-check line (once a session: the first switch-off after a drop) ----
bool g_silent_logged = false;

}  // namespace

// gsa1.MotionLoad(bytes [, name [, fps]]) -> id, info | nil, reason, code
GSA1_FN(gsa1_cast_MotionLoad)
{
    if (LUA->GetType(1) != LT::String) {
        return push_nil_msg(LUA, "MotionLoad(bytes of an animation file [, name [, fps 60 | 30]])", "bad_argument");
    }
    unsigned int n = 0;
    const char *bytes = LUA->GetString(1, &n);
    std::string name;
    if (!arg_absent(LUA, 2)) {
        if (LUA->GetType(2) != LT::String) {
            return push_nil_msg(LUA, "MotionLoad(bytes, name a string [, fps])", "bad_argument");
        }
        unsigned int nn = 0;
        const char *ns = LUA->GetString(2, &nn);
        name = clean_name(ns ? ns : "", ns ? nn : 0u);
    }
    double fps = 60.0;
    if (!arg_fps(LUA, 3, fps)) {
        return push_nil_msg(LUA, "MotionLoad(bytes, name, fps 60 or 30)", "bad_argument");
    }
    if (!bytes || n < kMinFile) {
        return push_nil_msg(LUA, "too short to be an animation file", "bad_argument");
    }
    if ((double)n > kMaxFile) {
        return push_nil_msg(LUA, "too big (over 16 MB)", "bad_argument");
    }
    gsa1::Session *se = session();
    if (!se || !se->ready()) {
        return push_nil_msg(LUA, "G-SA1 is not initialised (the disc is not loaded yet)", "not_ready");
    }
#if defined(GSA1_CAST_MOTION)
    sa1_motion_id mid = 0;
    sa1_motion_info info;
    std::memset(&info, 0, sizeof info);
    info.struct_size = sizeof info;
    sa1_status st = sa1_motion_load(se->ctx(), bytes, (size_t)n, &mid, &info);
    if (SA1_FAILED(st) || mid == 0) {
        return push_nil_msg(LUA, lib_error(se->ctx(), SA1_FAILED(st) ? st : SA1_ERR_NOT_IMPLEMENTED), motion_code(st));
    }
    Loaded m;
    m.parts = info.parts;
    m.frames = info.frames;
    m.type = info.type;
    m.copy_bytes = info.copy_bytes;
    m.flags = info.flags;
    info.description[sizeof info.description - 1] = '\0';
    m.desc = clean_name(info.description, std::strlen(info.description));
    m.name = name;
    g_loaded[(uint32_t)mid] = m;
    LUA->PushNumber((double)mid);
    push_info(LUA, (uint32_t)mid, m, fps);
    return 2;
#else
    (void)fps;
    return push_nil_msg(LUA, "this libsa1 reads no animation files (SA1_API_MOTION)", "unsupported");
#endif
}

// gsa1.MotionInfo(id [, fps]) -> info | nil, reason, code
GSA1_FN(gsa1_cast_MotionInfo)
{
    uint32_t id = 0;
    double fps = 60.0;
    if (!arg_motion(LUA, 1, id) || !arg_fps(LUA, 2, fps)) {
        return push_nil_msg(LUA, "MotionInfo(id [, fps 60 | 30])", "bad_argument");
    }
#if defined(GSA1_CAST_MOTION)
    gsa1::Session *se = session();
    if (!se || !se->ready()) {
        return push_nil_msg(LUA, "G-SA1 is not initialised (the disc is not loaded yet)", "not_ready");
    }
    sa1_motion_info info;
    std::memset(&info, 0, sizeof info);
    info.struct_size = sizeof info;
    sa1_status st = sa1_motion_info_get(se->ctx(), (sa1_motion_id)id, &info);
    auto it = g_loaded.find(id);
    if (SA1_FAILED(st)) {
        if (it != g_loaded.end()) {
            g_loaded.erase(it);
        }
        return push_nil_msg(LUA, st == SA1_ERR_NOT_FOUND ? std::string("no such animation (not loaded, or freed)") : lib_error(se->ctx(), st),
                            motion_code(st));
    }
    Loaded m;
    m.parts = info.parts;
    m.frames = info.frames;
    m.type = info.type;
    m.copy_bytes = info.copy_bytes;
    m.flags = info.flags;
    info.description[sizeof info.description - 1] = '\0';
    m.desc = clean_name(info.description, std::strlen(info.description));
    m.name = it != g_loaded.end() ? it->second.name : std::string();
    push_info(LUA, id, m, fps);
    return 1;
#else
    return push_nil_msg(LUA, "this libsa1 reads no animation files (SA1_API_MOTION)", "unsupported");
#endif
}

// gsa1.MotionFits(id, kind) -> true, warn | nil, reason, code
GSA1_FN(gsa1_cast_MotionFits)
{
    uint32_t id = 0;
    int32_t kind = -1;
    if (!arg_motion(LUA, 1, id) || !arg_int(LUA, 2, kind, 0, SA1_CHAR_COUNT - 1)) {
        return push_nil_msg(LUA, "MotionFits(id, kind 0..8)", "bad_argument");
    }
    gsa1::Session *se = session();
    if (!se || !se->ready()) {
        return push_nil_msg(LUA, "G-SA1 is not initialised (the disc is not loaded yet)", "not_ready");
    }
#if defined(GSA1_CAST_MOTION)
    uint32_t warn = 0;
    sa1_status st = sa1_motion_fits(se->ctx(), (sa1_motion_id)id, kind, &warn);
    if (SA1_FAILED(st)) {
        return push_nil_msg(LUA, lib_error(se->ctx(), st), motion_code(st));
    }
    LUA->PushBool(true);
    LUA->PushBool(warn != 0);
    return 2;
#else
    return push_nil_msg(LUA, "this libsa1 reads no animation files (SA1_API_MOTION)", "unsupported");
#endif
}

// gsa1.MotionFree(id) -> true | nil, reason, code
GSA1_FN(gsa1_cast_MotionFree)
{
    uint32_t id = 0;
    if (!arg_motion(LUA, 1, id)) {
        return push_nil_msg(LUA, "MotionFree(id)", "bad_argument");
    }
    gsa1::Session *se = session();
    if (!se || !se->ready()) {
        return push_nil_msg(LUA, "G-SA1 is not initialised (the disc is not loaded yet)", "not_ready");
    }
#if defined(GSA1_CAST_MOTION)
    sa1_status st = sa1_motion_free(se->ctx(), (sa1_motion_id)id);
    if (SA1_FAILED(st)) {
        return push_nil_msg(LUA, lib_error(se->ctx(), st), motion_code(st));
    }
    g_loaded.erase(id);
    LUA->PushBool(true);
    if (st == SA1_PARTIAL) {
        // (the id is gone for every call; a world's emote still plays its copy, whose memory goes when the last holder lets go)
        LUA->PushString("busy");
        return 2;
    }
    return 1;
#else
    return push_nil_msg(LUA, "this libsa1 reads no animation files (SA1_API_MOTION)", "unsupported");
#endif
}

// gsa1.EmoteQueue(id, steps [, flags [, link [, fps]]]) -> true | nil, reason, code
GSA1_FN(gsa1_cast_EmoteQueue)
{
    if (!LUA->IsType(2, LT::Table)) {
        return push_nil_msg(LUA, "EmoteQueue(id, steps {{src, index, play, speed, link}, ...} [, flags [, link [, fps]]])",
                            "bad_argument");
    }
    int32_t flags = 0;
    const uint32_t known = SA1_EMOTE_CHAIN | gsa1::emote_pass_flags() | kAppend;
    if (!arg_absent(LUA, 3) && (!arg_int(LUA, 3, flags, 0, 65535) || ((uint32_t)flags & ~known) != 0)) {
        return push_nil_msg(LUA, "EmoteQueue(id, steps, flags): flags of gsa1.EMOTE.IN_AIR | KEEP_INPUT | NO_PROPS | NO_TRAIL | HOLD | "
                            "CHAIN and gsa1.CAST.APPEND", "bad_argument");
    }
    int32_t link = -1;
    if (!arg_absent(LUA, 4) && !arg_int(LUA, 4, link, -1, 120)) {
        return push_nil_msg(LUA, "EmoteQueue(id, steps, flags, link -1 (8 pairs), 0 or 1..120)", "bad_argument");
    }
    double fps = 60.0;
    if (!arg_fps(LUA, 5, fps)) {
        return push_nil_msg(LUA, "EmoteQueue(id, steps, flags, link, fps 60 or 30)", "bad_argument");
    }
    int t = absidx(LUA, 2);
    uint32_t count = 0;
    for (;;) {
        LUA->PushNumber((double)count + 1.0);
        LUA->RawGet(t);
        bool more = LUA->IsType(-1, LT::Table);
        LUA->Pop();
        if (!more) {
            break;
        }
        if (++count > kStepsMax) {
            return push_nil_msg(LUA, "at most " + std::to_string(kStepsMax) + " steps", "bad_argument");
        }
    }
    if (count == 0) {
        return push_nil_msg(LUA, "EmoteQueue(id, steps): at least one step", "bad_argument");
    }
    int32_t id = 0;
    gsa1::Character *c = char_arg(LUA, 1, id);
    if (!c || c->puppet) {
        return push_nil_msg(LUA, "no such character (EmoteQueue(id of a character of yours, steps))", "not_found");
    }
    gsa1::Session *se = session();
    if (!se || !se->ready()) {
        return push_nil_msg(LUA, "G-SA1 is not initialised", "not_ready");
    }
#if defined(GSA1_CAST_MOTION)
    sa1_emote_step steps[SA1_EMOTE_EX_MAX];
    bool hold_any = false;
    for (uint32_t i = 0; i < count; i++) {
        LUA->PushNumber((double)i + 1.0);
        LUA->RawGet(t);
        int st_t = LUA->Top();
        bool hold = false;
        std::string why;
        bool ok = parse_step(LUA, st_t, i + 1 == count, steps[i], hold, why);
        LUA->Pop();
        if (!ok) {
            return push_nil_msg(LUA, "step " + std::to_string(i + 1) + ": " + why, "bad_argument");
        }
        hold_any = hold_any || hold;
    }
    sa1_emote_ex e;
    std::memset(&e, 0, sizeof e);
    e.struct_size = sizeof e;
    e.count = count;
    e.steps = steps;
    e.link = link;
    e.flags = (uint32_t)flags;
#if defined(SA1_API_EMOTE_HOLD)
    if (hold_any) {
        e.flags |= SA1_EMOTE_HOLD;
    }
#endif
    e.motion_fps = (float)fps;
    sa1_status st = sa1_character_emote_ex(se->ctx(), id, &e);
    if (SA1_FAILED(st)) {
        if (st == SA1_ERR_NOT_LOADED) {
            // (a cutscene step not loaded yet: gsa1.EmoteEventLoad(kind, index), then ask again; a file step: MotionLoad first)
            return push_nil_msg(LUA, lib_error(se->ctx(), st), "not_loaded");
        }
        return push_nil_msg(LUA, lib_error(se->ctx(), st), motion_code(st));
    }
    LUA->PushBool(true);
    return 1;
#else
    (void)c;
    (void)fps;
    return push_nil_msg(LUA, "this libsa1 has no longer animation queue (SA1_API_EMOTE_EX)", "unsupported");
#endif
}

// gsa1.CastDrawTransform(id, x, y, z [, yaw [, scale]]) -> true, gen | nil, reason, code
GSA1_FN(gsa1_cast_CastDrawTransform)
{
    int32_t id = 0;
    gsa1::Character *c = char_arg(LUA, 1, id);
    gsa1::Session *se = session();
    if (!arg_int(LUA, 1, id, 1, 2147483647.0)) {
        return push_nil_msg(LUA, "CastDrawTransform(id [, x, y, z [, yaw [, scale]]])", "bad_argument");
    }
    if (arg_absent(LUA, 2) && arg_absent(LUA, 3) && arg_absent(LUA, 4) && arg_absent(LUA, 5) && arg_absent(LUA, 6)) {
        if (!c || !se || !se->clear_draw_transform(id)) {
            return push_nil_msg(LUA, "no such character", "not_found");
        }
        LUA->PushBool(true);
        LUA->PushNumber(c->xform_gen);
        return 2;
    }
    double x = 0.0, y = 0.0, z = 0.0, yaw = 0.0, scale = 1.0;
    if (!arg_number(LUA, 2, x) || !arg_number(LUA, 3, y) || !arg_number(LUA, 4, z) ||
        std::fabs(x) > gsa1::kDrawOffsetMax || std::fabs(y) > gsa1::kDrawOffsetMax || std::fabs(z) > gsa1::kDrawOffsetMax) {
        return push_nil_msg(LUA, "CastDrawTransform(id, x, y, z host units, each within +-65536 [, yaw [, scale]])", "bad_argument");
    }
    if (!arg_absent(LUA, 5) && !arg_number(LUA, 5, yaw)) {
        return push_nil_msg(LUA, "CastDrawTransform(id, x, y, z, yaw degrees [, scale])", "bad_argument");
    }
    if (!arg_absent(LUA, 6) && (!arg_number(LUA, 6, scale) || scale < gsa1::kDrawScaleMin || scale > gsa1::kDrawScaleMax)) {
        return push_nil_msg(LUA, "CastDrawTransform(id, x, y, z, yaw, scale 0.25 .. 4)", "bad_argument");
    }
    if (!c || !se) {
        return push_nil_msg(LUA, "no such character", "not_found");
    }
    // degrees -> radians within one turn (a large yaw stays exact enough)
    double turn = std::fmod(yaw, 360.0);
    const float off[3] = {(float)x, (float)y, (float)z};
    if (!se->set_draw_transform(id, off, (float)(turn * 3.14159265358979323846 / 180.0), (float)scale)) {
        return push_nil_msg(LUA, "CastDrawTransform: a value out of range", "bad_argument");
    }
    LUA->PushBool(true);
    LUA->PushNumber(c->xform_gen);
    return 2;
}

// gsa1.CastDrawBounds(id) -> vertices, minx, miny, minz, maxx, maxy, maxz, gen | nil
GSA1_FN(gsa1_cast_CastDrawBounds)
{
    int32_t id = 0;
    gsa1::Character *c = char_arg(LUA, 1, id);
    if (!c || !c->xform_on || !c->xform_bounds) {
        LUA->PushNil();
        return 1;
    }
    LUA->PushNumber(c->xform_vertices);
    for (int k = 0; k < 3; k++) LUA->PushNumber(c->xform_lo[k]);
    for (int k = 0; k < 3; k++) LUA->PushNumber(c->xform_hi[k]);
    LUA->PushNumber(c->xform_gen);
    return 8;
}

// gsa1.SetSilent(id, on) -> true, dropped, kept | nil, reason, code
GSA1_FN(gsa1_cast_SetSilent)
{
    if (!LUA->IsType(2, LT::Bool)) {
        return push_nil_msg(LUA, "SetSilent(id, on true | false)", "bad_argument");
    }
    bool on = LUA->GetBool(2);
    int32_t id = 0;
    gsa1::Character *c = char_arg(LUA, 1, id);
    gsa1::Session *se = session();
    if (!c || !se || !se->set_silent(id, on)) {
        return push_nil_msg(LUA, "no such character", "not_found");
    }
    if (!on && !g_silent_logged && c->silent_dropped > 0) {
        g_silent_logged = true;
        se->log_line(SA1_LOG_INFO, gsa1::format("cast: module self-check: silent switch on character %d (kind %d): %llu one-shot sounds "
                                                "held, %llu lasting sounds kept (the sound banks tell loops apart: %s)", (int)id,
                                                (int)c->kind, (unsigned long long)c->silent_dropped,
                                                (unsigned long long)c->silent_kept, se->audio().can_tell_loops() ? "yes" : "no")
                                       .c_str());
    }
    LUA->PushBool(true);
    LUA->PushNumber((double)c->silent_dropped);
    LUA->PushNumber((double)c->silent_kept);
    return 3;
}

namespace {

void cast_open(ILuaBase *L, int t)
{
    L->PushString("CAST");
    L->CreateTable();
    int c = L->Top();
    raw_num(L, c, "MAX_STEPS", kStepsMax);
    raw_num(L, c, "APPEND", kAppend);
    raw_num(L, c, "SCALE_MIN", gsa1::kDrawScaleMin);
    raw_num(L, c, "SCALE_MAX", gsa1::kDrawScaleMax);
    raw_num(L, c, "OFFSET_MAX", gsa1::kDrawOffsetMax);
    raw_num(L, c, "MOTION_MAX_FILE", kMaxFile);
#if defined(GSA1_CAST_MOTION)
    raw_bool(L, c, "MOTION", true);
#else
    raw_bool(L, c, "MOTION", false);
#endif
    // (Audio::sound_lasts: libsa1's own cue and tone answers, whenever the sound banks are open; without them nothing plays)
    raw_bool(L, c, "SILENT_KEEPS_LOOPS", true);
    L->RawSet(t);
}

// the disc goes (gsa1.Shutdown) and the module closes: every animation id goes with libsa1's context
void cast_shutdown()
{
#if defined(GSA1_CAST_MOTION)
    g_loaded.clear();
#endif
    g_silent_logged = false;
}

void cast_close(ILuaBase *L)
{
    (void)L;
    cast_shutdown();
}

const gsa1::FeatureFn k_cast_fns[] = {
    {"MotionLoad", gsa1_cast_MotionLoad},
    {"MotionInfo", gsa1_cast_MotionInfo},
    {"MotionFits", gsa1_cast_MotionFits},
    {"MotionFree", gsa1_cast_MotionFree},
    {"EmoteQueue", gsa1_cast_EmoteQueue},
    {"CastDrawTransform", gsa1_cast_CastDrawTransform},
    {"CastDrawBounds", gsa1_cast_CastDrawBounds},
    {"SetSilent", gsa1_cast_SetSilent},
};

}  // namespace

// version 1 (1.0.0-beta2): the functions above and gsa1.CAST
GSA1_FEATURE(cast, 1, k_cast_fns, cast_open, cast_close, gsa1::kCloseDefault);
GSA1_FEATURE_ON_SHUTDOWN(cast, cast_shutdown);
