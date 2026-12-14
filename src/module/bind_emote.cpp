// G-SA1 module: the feature "emote" (round 0.9.4a: sadc docs/research/faces_wheel_plan.md 4.5, 4.6, 5.6 with its Review
// R.9 / R.16 / R.18; faces_wheel_ui.md 6.2; emote_wheel_lib.md 5; libsa1.h "emotes", SA1_API_EMOTE; round 0.9.4b: the end
// mode HOLD, objects2_plan.md 11.2, libsa1's SA1_API_EMOTE_HOLD; round 0.9.4e, the owner's "being able to change the
// animation's play rate": the play rate, gsa1_rounds_plan.md 14.1aa, lipsync2_plan.md 5.2's wheel row). The addon's side is
// gsa1/feat/{sh,cl}_wheel.lua (the emote wheel, its face trigger and the Q-menu page "Emote wheel"); the shared core part
// is src/core/emote.{hpp,cpp}.
//
// What libsa1 gives: any of a character's animations played the way the game's cutscenes animate a live player - the
// event action queue of the player's event work (EV_SetAction / EV_SetMotion / EV_ClrAction's bodies), drawn by the
// character's own display while the gameplay keeps running underneath; started at the character's next pair; cancelled
// by movement input and when the gameplay leaves the standing state. Only the entries of the catalogue are accepted.
//
// Lua API (feature version 3; GSA1.HasFeature("emote")). id: a ticking character of this client (not a puppet). Keys:
// "a<row>" (an action row) / "x<extra>" (an extra motion: its index among the kind's offered extras, in list order).
//   gsa1.EmoteList(kind [, form]) -> {n, [i] = {key, source, index, name, label, class, group, frames, play, flags, dup,
//        dup_key}} | nil, message, code
//       the catalogue of a character entry without a world (sa1_emote_count / sa1_emote_get on the loaded disc): kind
//       0..8, form gsa1.EMOTE.FORM_NORMAL (0) / FORM_SUPER (1: the General form while Super). name: the internal name
//       ("s_kimepose0"; names are NOT unique: the stand rows), label: the SA Tools label, class:
//       gsa1.EMOTE.CLASS_*, group: its word ("stand", "idle", "pose", ...), frames, play: "loop" / "once" / "hold", flags:
//       gsa1.EMOTE.F_*, dup: the list position (1-based) of the first entry with the same drawn object and motion (0:
//       none), dup_key its key. Eggman / Tikal: {n = 0} before libsa1 0.7's step E (G-SA1 1.0.0-beta2: their rows, extras and
//       cutscene animations, emotes_ev.md 16.2.3). code "not_ready" before the disc is loaded, "bad_argument".
//   gsa1.Emote(id, key [, flags [, speed]]) -> true | nil, reason, code
//       sa1_character_emote with one item, SA1_EMOTE_CHAIN (a once row plays the game's own follow-up chain), link -1 (8
//       blend frames); speed (version 3, round 0.9.4e: the wheel's play rate, the slot's x gsa1_wheel_speed): the item's
//       sa1_emote_item.speed, a multiplier of the game's rate (2 = twice as fast; libsa1 multiplies every entry of the
//       chain's frames per step by it), gsa1.EMOTE.SPEED_MIN (1/64) .. SPEED_MAX (16); nil or 0 = 1 (the game's rate, as
//       versions 1 and 2 played); anything else (out of range, not a number) "bad_argument". flags: gsa1.EMOTE.LOOP (the item loops until the character moves), IN_AIR (may start while not
//       standing), KEEP_INPUT, NO_PROPS, NO_TRAIL, HOLD (version 2, round 0.9.4b: an animation that ends in a pose - its
//       last entry plays once - stays on its last frame until the character moves, jumps, presses the action button, gets
//       another emote or EmoteStop; a looping one ignores it; implies NO_TRAIL). reason: libsa1's plain words ("in the
//       air", "moving", "hurt", "carrying
//       something", "on the board", "busy", "the game's memory is full", "s_kimepose0 is not available for Tails"); code
//       "bad_argument" (an unknown key: "unknown animation key ...", a flag, an entry not offered), "not_found" (no such
//       character), "unsupported" (refused now), "limit", "not_ready", "fault"
//   gsa1.EmoteStop(id [, how]) -> true | nil, message, code
//       how gsa1.EMOTE.STOP_NOW (default: the gameplay pose from the next pair) / STOP_BLEND (back to the gameplay's
//       pose at once, by a bridge, also from a loop)
//   gsa1.EmoteState(id) -> state, key, item, frame | nil
//       from the character's state after its last tick (sa1_state_ex): state gsa1.EMOTE.STATE_NONE / PLAYING / ENDING /
//       HOLDING (version 2: HOLD keeps the last frame; frame = nbFrame - 1, key / item the held entry's), key the playing
//       entry ("a75"; nil: none; a CHAIN row reports the row playing now: 75, then 76), item (-1 none; the trailing stand
//       = the item count), frame the queue head's frame. No table: multiple returns.
//   gsa1.EMOTE = {LOOP, IN_AIR, KEEP_INPUT, NO_PROPS, NO_TRAIL, CHAIN, STOP_NOW, STOP_BLEND, STATE_NONE, STATE_PLAYING,
//       STATE_ENDING, ROW, EXTRA, PLAY_DEFAULT, PLAY_ONCE, PLAY_LOOP, MAX_ITEMS, FORM_NORMAL, FORM_SUPER, CLASS_* (15),
//       F_NEEDS_PROP, F_HOLD, F_SUPER_ONLY, F_BOARD, F_OTHER_OBJECT, F_EXTRA; version 2: HOLD, STATE_HOLDING; version 3:
//       SPEED_MIN, SPEED_MAX} - libsa1's numbers (LOOP is G-SA1's own; the speed range is sa1_character_emote's check,
//       libsa1 src/sa1_emote.c). F_HOLD is a catalogue flag (the game's hold row: play "hold"); HOLD is the play flag.
// Version 4 (round 100-EV, G-SA1 1.0.0-beta1, libsa1's SA1_API_EMOTE_EVENT; sadc docs/research/emotes_ev.md 4, 7.2): the
// cutscene animations. EmoteList rows of source gsa1.EMOTE.SOURCE_EVENT (2) with key "e<n>" (n: the place among the kind's
// cutscene animations; group "cutscene"), and on them: event (the cutscene's number, 3 = EV0003), event_order (#2), cast (a
// table of the characters' names with animations in that cutscene: "sonic", "tails", ...), pace (the cutscene's speed,
// frames per 1/30 s), lift (SA1 units, flag F_LIFTED), events (a table of the cutscenes using it), notes (plain words:
// "moves away", "lifted onto the floor", "made to sit on something", "in 21 cutscenes"), ready (loaded now).
//   gsa1.EmoteEventLoad(kind, index) -> true | nil, message, code   queues the load on the module's loader thread (one file of
//       the disc of the session, about 10 ms warm) and returns at once; true also when it is loaded or queued already;
//       code "bad_argument", "not_ready" (no disc), "limit" (1024 waiting)
//   gsa1.EmoteEventReady(kind, index) -> true | false | nil, message, code   true: loaded; false: not yet; nil: the load
//       failed, message in plain words ("your disc's EV0003.PRS does not match the US 1.005 disc"), code "bad_disc" /
//       "error". G-SA1 logs it once (review RX.6: the loader never logs on its thread)
//   gsa1.Emote(id, "e<n>", ...): code "not_loaded" when the animation is not loaded yet (the load is queued then: ask again)
//   gsa1.EMOTE.SOURCE_EVENT, EVENT (= SOURCE_EVENT), CLASS_EVENT, F_EVENT, F_ROOT_MOVES, F_LIFTED, F_RESTS_ON, COPT_LIFT (the
//       character option 10 G-SA1 sets from gsa1_wheel_ev_lift with gsa1.SetCharacterOption where the module has it)
//   The loader is drained (queued loads dropped, the running one waited for) at gsa1.Shutdown and at the module's close,
//   before the session unloads the disc (libsa1.h: never beside sa1_unload_disc / sa1_shutdown).
// Version 5 (G-SA1 1.0.0-beta2, libsa1's SA1_API_EMOTE_LINES; sadc docs/research/emotes_ev.md 16.3.5-16.3.7, gsa1_100_b2.md 4.2
// b2-wheel; the owner's answer 11, a cutscene's line as a hint in the Cutscene list): the cutscenes' subtitle lines, read from
// the owner's disc while G-SA1 runs and kept in memory only (libsa1's cache, freed with the disc). The module writes no line
// anywhere (no log, no file, no message); it hands them to Lua, which shows them on the Emote wheel page and keeps them in a
// table cleared at the map's end (feat/cl_wheel.lua W.evLines).
//   gsa1.EmoteLinesLoad(event) -> true | nil, message, code   queues the load of cutscene `event` (3 = EV0003) on the
//       module's own lines loader thread and returns at once; true also when loaded or queued already; code "bad_argument",
//       "not_ready" (no disc), "not_found" (the cutscene has no lines: known from the catalogue), "bad_disc" (its file is not
//       the US 1.005 disc's: kept until the disc unloads, the reason in plain words), "limit" (1024 waiting), "unsupported"
//   gsa1.EmoteLines(event) -> count | nil, message, code   its lines a language once loaded; code "not_loaded" (not yet: ask
//       again), "not_found", "bad_disc", "not_ready", "bad_argument", "unsupported", "error"
//   gsa1.EmoteLine(event, language, i) -> full, short | nil, message, code   line i (0 = the cutscene's first) in language
//       gsa1.EMOTE.LINES_ENGLISH (1) / _FRENCH / _SPANISH / _GERMAN (4) as UTF-8: full with "\n" between the game's rows;
//       short: the rows joined by a space, at most gsa1.EMOTE.LINE_SHORT_MAX (28) characters, cut at a word end with "..."
//       (U+2026) when longer. Japanese (0) is not offered: "bad_argument"; the errors of EmoteLines
//   gsa1.EmoteLinesInfo(event) -> {status, lines, bytes, dropped = {[1] .. [4]}, why} | nil, message, code   what is known:
//       status "loaded" / "not_loaded" / "none" (no lines) / "bad_disc" / "error", lines (the catalogue's count), bytes (held),
//       dropped (bytes per language no public table maps, once loaded), why (a kept failure in plain words, never a line)
//   EmoteList rows of source SOURCE_EVENT gain line (the line beside the animation in its home cutscene, -1 none), line_how
//       (gsa1.EMOTE.LINE_NONE 0, LINE_AS_STARTS 1, LINE_NEXT 2, LINE_BEFORE 3, LINE_FIRST 4) and lines_by_event ({[event] =
//       {line, how}} for every cutscene in events): libsa1's catalogue, no disc read
//   gsa1.EMOTE.LINES_ENGLISH .. LINES_GERMAN, LINE_NONE .. LINE_FIRST, LINE_SHORT_MAX
//   The lines loader is drained with the cutscene loader (gsa1.Shutdown, the module's close).
#include <condition_variable>
#include <cstddef>
#include <cstdio>
#include <cstring>
#include <deque>
#include <mutex>
#include <string>
#include <thread>
#include <vector>

#include "GarrysMod/Lua/Interface.h"

#include "../core/emote.hpp"
#include "../core/session.hpp"
#include "../core/util.hpp"
#include "gsa1_feature.hpp"
#include "gsa1_module_internal.hpp"

using GarrysMod::Lua::ILuaBase;
namespace LT = GarrysMod::Lua::Type;
using namespace gsa1::mod;

#if defined(SA1_API_EMOTE)

namespace {

// a ticking character of the session (not a puppet) by its Lua id
gsa1::Character *emote_char_arg(ILuaBase *L, int i, int32_t &id)
{
    gsa1::Session *se = session();
    if (!se || !arg_int(L, i, id, 1, 2147483647.0)) {
        return nullptr;
    }
    gsa1::Character *c = se->get(id);
    return c && !c->puppet ? c : nullptr;
}

bool arg_absent(ILuaBase *L, int i)
{
    int t = L->GetType(i);
    return t == LT::Nil || t == LT::None;
}

// round 0.9.4e: the play rate libsa1 accepts for an item (sa1_character_emote: 0 = 1, else 1/64..16; libsa1
// src/sa1_emote.c's item check) - checked here first, so a bad rate is "bad_argument" before the character is looked up
const double kEmoteSpeedMin = 1.0 / 64.0;
const double kEmoteSpeedMax = 16.0;

bool emote_speed_ok(double v)
{
    return v == 0.0 || (v >= kEmoteSpeedMin && v <= kEmoteSpeedMax);
}

// gsa1::emote_play (src/core/emote.cpp, the core's offline path: speed 1) with the item's play rate: the same sa1_emote
// (one item, SA1_EMOTE_CHAIN, link -1, the LOOP and pass-through flags), only items[0].speed differs (0 = the game's rate)
sa1_status emote_play_speed(sa1_context *ctx, int32_t id, uint32_t source, uint32_t index, uint32_t flags, float speed)
{
    if (!ctx) {
        return SA1_ERR_NOT_LOADED;
    }
    sa1_emote e;
    std::memset(&e, 0, sizeof e);
    e.struct_size = sizeof e;
    e.count = 1;
    e.items[0].source = source;
    e.items[0].index = index;
    e.items[0].play = (flags & gsa1::kEmoteLoop) ? SA1_EMOTE_PLAY_LOOP : SA1_EMOTE_PLAY_DEFAULT;
    e.items[0].speed = speed;
    e.link = -1;
    e.flags = SA1_EMOTE_CHAIN | (flags & gsa1::emote_pass_flags());
    return sa1_character_emote(ctx, id, &e);
}

// round 100-EV: the module's cutscene loader (drained at gsa1.Shutdown and at the close: emote_shutdown)
gsa1::EmoteEventPool g_ev_pool;

// a new table at key k of the table at absolute index t, left on the stack: its absolute index
int sub_named(ILuaBase *L, int t, const char *k)
{
    L->CreateTable();
    L->PushString(k);
    L->Push(-2);
    L->RawSet(t);
    return L->Top();
}

}  // namespace

// tests (feat_emote_binding_test.cpp): the module's loader
gsa1::EmoteEventPool &gsa1_emote_event_pool()
{
    return g_ev_pool;
}

// gsa1.EmoteList(kind [, form]) -> {n, [i] = {...}} | nil, message, code
GSA1_FN(gsa1_emote_EmoteList)
{
    int32_t kind = -1, form = 0;
    if (!arg_int(LUA, 1, kind, 0, 8) || (!arg_absent(LUA, 2) && !arg_int(LUA, 2, form, 0, 1))) {
        return push_nil_msg(LUA, "EmoteList(kind 0..8 [, form gsa1.EMOTE.FORM_NORMAL | FORM_SUPER])", "bad_argument");
    }
    gsa1::Session *se = session();
    if (!se || !se->ready()) {
        return push_nil_msg(LUA, "G-SA1 is not initialised (the disc is not loaded yet)", "not_ready");
    }
    std::vector<gsa1::EmoteEntry> list;
    std::string err;
    if (!gsa1::emote_list(se->ctx(), kind, (uint32_t)form, list, err)) {
        return push_nil_msg(LUA, scrubbed(err), "error");
    }
    LUA->CreateTable();
    int t = LUA->Top();
    raw_num(LUA, t, "n", (double)list.size());
    for (size_t i = 0; i < list.size(); i++) {
        const gsa1::EmoteEntry &e = list[i];
        int r = raw_subtable_i(LUA, t, (int)i + 1);
        raw_str(LUA, r, "key", e.key);
        raw_num(LUA, r, "source", e.source);
        raw_num(LUA, r, "index", e.index);
        raw_str(LUA, r, "name", e.name);
        raw_str(LUA, r, "label", e.label);
        raw_num(LUA, r, "class", e.cls);
        raw_str(LUA, r, "group", gsa1::emote_class_name(e.cls));
        raw_num(LUA, r, "frames", e.frames);
        raw_str(LUA, r, "play", gsa1::emote_play_name(e.play, e.flags));
        raw_num(LUA, r, "flags", e.flags);
        bool dup = e.dup_of >= 0 && (size_t)e.dup_of < list.size() && (size_t)e.dup_of != i;
        raw_num(LUA, r, "dup", dup ? (double)e.dup_of + 1.0 : 0.0);
        raw_str(LUA, r, "dup_key", dup ? list[(size_t)e.dup_of].key : std::string());
        if (e.source == gsa1::kEmoteSourceEvent) {
            // round 100-EV (version 4): a cutscene animation's fields
            raw_num(LUA, r, "event", e.event);
            raw_num(LUA, r, "event_order", e.event_order);
            raw_num(LUA, r, "pace", e.pace);
            raw_num(LUA, r, "lift", e.lift);
            raw_str(LUA, r, "notes", gsa1::emote_notes(e));
#if defined(SA1_API_EMOTE_EVENT)
            LUA->PushBool(sa1_emote_event_ready(se->ctx(), kind, e.index) == 1);
#else
            LUA->PushBool(false);
#endif
            LUA->SetField(r, "ready");
            int ct = sub_named(LUA, r, "cast");
            std::vector<std::string> names = gsa1::emote_cast_names(e.cast);
            for (size_t k = 0; k < names.size(); k++) {
                LUA->PushNumber((double)k + 1.0);
                LUA->PushString(names[k].c_str());
                LUA->RawSet(ct);
            }
            LUA->Pop();
            int et = sub_named(LUA, r, "events");
            for (size_t k = 0; k < e.events.size(); k++) {
                LUA->PushNumber((double)k + 1.0);
                LUA->PushNumber((double)e.events[k]);
                LUA->RawSet(et);
            }
            LUA->Pop();
#if defined(SA1_API_EMOTE_LINES)
            // version 5 (1.0.0-beta2): the line beside it in its home cutscene and in each cutscene that plays it (the catalogue)
            {
                int32_t ln = -1;
                uint32_t how = SA1_LINE_NONE;
                if (sa1_emote_line_of(se->ctx(), kind, e.index, 0, &ln, &how) != SA1_OK) {
                    ln = -1;
                    how = SA1_LINE_NONE;
                }
                raw_num(LUA, r, "line", ln);
                raw_num(LUA, r, "line_how", how);
                int lt = sub_named(LUA, r, "lines_by_event");
                for (size_t k = 0; k < e.events.size(); k++) {
                    int32_t l2 = -1;
                    uint32_t h2 = SA1_LINE_NONE;
                    if (sa1_emote_line_of(se->ctx(), kind, e.index, (uint32_t)e.events[k], &l2, &h2) != SA1_OK) continue;
                    LUA->PushNumber((double)e.events[k]);
                    LUA->CreateTable();
                    int one = LUA->Top();
                    raw_num(LUA, one, "line", l2);
                    raw_num(LUA, one, "how", h2);
                    LUA->RawSet(lt);
                }
                LUA->Pop();
            }
#endif
        }
        LUA->Pop();
    }
    return 1;
}

// gsa1.Emote(id, key [, flags [, speed]]) -> true | nil, reason, code
GSA1_FN(gsa1_emote_Emote)
{
    std::string key;
    uint32_t source = 0, index = 0;
    if (!arg_string(LUA, 2, key, 16) || !gsa1::emote_parse_key(key, source, index)) {
        std::string shown = LUA->GetType(2) == LT::String ? key : std::string("?");
        if (shown.size() > 16) shown.resize(16);
        return push_nil_msg(LUA, "unknown animation key '" + shown + "' (a<row> or x<extra>, as gsa1.EmoteList gives)",
                            "bad_argument");
    }
    int32_t flags = 0;
    const uint32_t known = gsa1::kEmoteLoop | gsa1::emote_pass_flags();
    if (!arg_absent(LUA, 3) && (!arg_int(LUA, 3, flags, 0, 65535) || ((uint32_t)flags & ~known) != 0)) {
        return push_nil_msg(LUA, "Emote(id, key, flags): flags of gsa1.EMOTE.LOOP | IN_AIR | KEEP_INPUT | NO_PROPS | "
                            "NO_TRAIL | HOLD", "bad_argument");
    }
    // round 0.9.4e: the play rate (nil / 0 = the game's rate)
    double speed = 0.0;
    if (!arg_absent(LUA, 4) && (!arg_number(LUA, 4, speed) || !emote_speed_ok(speed))) {
        return push_nil_msg(LUA, "Emote(id, key, flags, speed): speed a multiplier of the game's rate, gsa1.EMOTE.SPEED_MIN "
                            "(1/64) .. SPEED_MAX (16); nil or 0 = 1", "bad_argument");
    }
    int32_t id = 0;
    gsa1::Character *c = emote_char_arg(LUA, 1, id);
    if (!c) {
        return push_nil_msg(LUA, "no such character (Emote(id of a character of yours, key [, flags]))", "not_found");
    }
    gsa1::Session *se = session();
    if (!se || !se->ready()) {
        return push_nil_msg(LUA, "G-SA1 is not initialised", "not_ready");
    }
    sa1_status st = emote_play_speed(se->ctx(), id, source, index, (uint32_t)flags, (float)speed);
    if (SA1_FAILED(st)) {
        if (source == gsa1::kEmoteSourceEvent && st == SA1_ERR_NOT_LOADED) {
            // round 100-EV: not loaded yet - the load is queued (the character's kind: a skin plays its base kind's), ask again
            g_ev_pool.queue(se->ctx(), c->kind, index);
            return push_nil_msg(LUA, scrubbed(gsa1::emote_error(se->ctx(), st)), "not_loaded");
        }
        return push_nil_msg(LUA, scrubbed(gsa1::emote_error(se->ctx(), st)), gsa1::emote_code(st));
    }
    LUA->PushBool(true);
    return 1;
}

#if defined(SA1_API_EMOTE_EVENT)
namespace {

// the (kind, index) of a cutscene animation: an EVENT entry of the kind's normal list
bool event_args(ILuaBase *L, int32_t &kind, uint32_t &index, uint32_t &event)
{
    int32_t k = -1, i = -1;
    if (!arg_int(L, 1, k, 0, 8) || !arg_int(L, 2, i, 0, 9999)) {
        return false;
    }
    kind = k;
    index = (uint32_t)i;
    event = 0;
    gsa1::Session *se = session();
    if (se && se->ready()) {
        // the cutscene animations end the normal list: the last entry's index says how many there are (two calls, no scan:
        // the page asks for every one of them twice a second)
        uint32_t n = sa1_emote_count(se->ctx(), kind, SA1_EMOTE_FORM_NORMAL);
        sa1_emote_info last, info;
        std::memset(&last, 0, sizeof last);
        last.struct_size = sizeof last;
        if (n == 0 || sa1_emote_get(se->ctx(), kind, SA1_EMOTE_FORM_NORMAL, n - 1, &last) != SA1_OK ||
            last.source != SA1_EMOTE_EVENT || index > last.index) {
            return false;
        }
        std::memset(&info, 0, sizeof info);
        info.struct_size = sizeof info;
        if (sa1_emote_get(se->ctx(), kind, SA1_EMOTE_FORM_NORMAL, n - 1 - (last.index - index), &info) != SA1_OK ||
            info.source != SA1_EMOTE_EVENT || info.index != index) {
            return false;
        }
        event = info.event;
        return true;
    }
    return true;
}

}  // namespace

// gsa1.EmoteEventLoad(kind, index) -> true | nil, message, code
GSA1_FN(gsa1_emote_EmoteEventLoad)
{
    int32_t kind = 0;
    uint32_t index = 0, event = 0;
    gsa1::Session *se = session();
    if (!se || !se->ready()) {
        return push_nil_msg(LUA, "G-SA1 is not initialised (the disc is not loaded yet)", "not_ready");
    }
    if (!event_args(LUA, kind, index, event)) {
        return push_nil_msg(LUA, "EmoteEventLoad(kind 0..8, index of a cutscene animation of that kind)", "bad_argument");
    }
    if (sa1_emote_event_ready(se->ctx(), kind, index) == 1) {
        LUA->PushBool(true);
        return 1;
    }
    if (!g_ev_pool.queue(se->ctx(), kind, index)) {
        return push_nil_msg(LUA, "too many cutscene animations are waiting to load", "limit");
    }
    LUA->PushBool(true);
    return 1;
}

// gsa1.EmoteEventReady(kind, index) -> true | false | nil, message, code
GSA1_FN(gsa1_emote_EmoteEventReady)
{
    int32_t kind = 0;
    uint32_t index = 0, event = 0;
    gsa1::Session *se = session();
    if (!se || !se->ready()) {
        return push_nil_msg(LUA, "G-SA1 is not initialised (the disc is not loaded yet)", "not_ready");
    }
    if (!event_args(LUA, kind, index, event)) {
        return push_nil_msg(LUA, "EmoteEventReady(kind 0..8, index of a cutscene animation of that kind)", "bad_argument");
    }
    int32_t r = sa1_emote_event_ready(se->ctx(), kind, index);
    if (r < 0) {
        return push_nil_msg(LUA, gsa1::emote_event_error(r, event), r == SA1_ERR_BAD_HASH || r == SA1_ERR_BAD_FORMAT ? "bad_disc" : "error");
    }
    LUA->PushBool(r == 1);
    return 1;
}
#endif

// ---- version 5 (G-SA1 1.0.0-beta2): the cutscenes' lines (libsa1's SA1_API_EMOTE_LINES) ---------------------------------------
// gsa1_100_b2.md 7.0 (c): every call into libsa1's "cutscene lines" stays behind its section's macro, so the module builds
// before and after the keeper puts the section into libsa1.h; without it the feature stays version 4.
const size_t kLineShortMax = 28;     // the short form's characters (emotes_ev.md 16.3.6), "..." included

// the short form of a line (UTF-8): its rows joined by a space; at most kLineShortMax characters (code points), cut at the
// end of a word with U+2026 when longer (a single word longer than that: cut inside it). Never reads past the string.
std::string gsa1_emote_short_line(const std::string &full)
{
    std::string one = full;
    for (char &ch : one) {
        if (ch == '\n' || ch == '\r' || ch == '\t') ch = ' ';
    }
    // the code points' byte offsets
    std::vector<size_t> at;
    for (size_t i = 0; i < one.size(); i++) {
        if (((unsigned char)one[i] & 0xC0u) != 0x80u) at.push_back(i);
    }
    if (at.size() <= kLineShortMax) return one;
    // room for the ellipsis: the first kLineShortMax - 1 characters, then back to the last space in them
    size_t limit = at[kLineShortMax - 1];          // the byte where character kLineShortMax starts
    size_t cut = limit;
    for (size_t i = limit; i > 0; i--) {
        if (one[i] == ' ' && i <= limit) {
            cut = i;
            break;
        }
    }
    while (cut > 0 && one[cut - 1] == ' ') cut--;
    if (cut == 0) cut = limit;
    return one.substr(0, cut) + "\xE2\x80\xA6";
}

#if defined(SA1_API_EMOTE_LINES)
namespace {

// the lines' own loader: sa1_emote_lines_load on one thread of the module (libsa1.h: any thread, never beside
// sa1_load_disc / sa1_unload_disc / sa1_shutdown, so it is drained first); a cutscene queued or loading is not queued again
class LinesPool {
public:
    LinesPool() = default;
    ~LinesPool() { drain(); }
    LinesPool(const LinesPool &) = delete;
    LinesPool &operator=(const LinesPool &) = delete;
    bool queue(sa1_context *ctx, uint32_t event)
    {
        if (!ctx) return false;
        std::lock_guard<std::mutex> lk(m_);
        if (busy_ && cur_ctx_ == ctx && cur_ == event) return true;
        for (const Job &j : q_) {
            if (j.ctx == ctx && j.event == event) return true;
        }
        if (q_.size() >= 1024u) return false;
        q_.push_back(Job{ctx, event});
        queued_ = queued_ + 1;
        stop_ = false;
        if (!t_.joinable()) t_ = std::thread([this] { run(); });
        cv_.notify_one();
        return true;
    }
    void drain()
    {
        {
            std::unique_lock<std::mutex> lk(m_);
            dropped_ = dropped_ + q_.size();
            q_.clear();
            stop_ = true;
            cv_.notify_all();
        }
        if (t_.joinable()) t_.join();      // the load that runs ends first (one file: milliseconds)
        std::lock_guard<std::mutex> lk(m_);
        stop_ = false;
    }
    size_t waiting()
    {
        std::lock_guard<std::mutex> lk(m_);
        return q_.size() + (busy_ ? 1u : 0u);
    }
    uint64_t queued() const { return queued_; }
    uint64_t done() const { return done_; }
    uint64_t dropped() const { return dropped_; }

private:
    struct Job {
        sa1_context *ctx;
        uint32_t event;
    };
    void run()
    {
        std::unique_lock<std::mutex> lk(m_);
        for (;;) {
            cv_.wait(lk, [this] { return stop_ || !q_.empty(); });
            if (stop_) break;
            Job j = q_.front();
            q_.pop_front();
            busy_ = true;
            cur_ctx_ = j.ctx;
            cur_ = j.event;
            lk.unlock();
            (void)sa1_emote_lines_load(j.ctx, j.event);    // its answer is kept by libsa1 (sa1_emote_lines_info_get)
            lk.lock();
            done_ = done_ + 1;
            busy_ = false;
            cv_.notify_all();
        }
    }
    std::mutex m_;
    std::condition_variable cv_;
    std::deque<Job> q_;
    std::thread t_;
    bool busy_ = false, stop_ = false;
    sa1_context *cur_ctx_ = nullptr;
    uint32_t cur_ = 0;
    volatile uint64_t queued_ = 0, done_ = 0, dropped_ = 0;
};

LinesPool g_lines_pool;

// a cutscene's number (1 .. 0xFFFF; 3 = EV0003)
bool lines_event_arg(ILuaBase *L, int i, uint32_t &event)
{
    int32_t v = 0;
    if (!arg_int(L, i, v, 1, 65535)) return false;
    event = (uint32_t)v;
    return true;
}

std::string ev_name(uint32_t event)
{
    char b[16];
    std::snprintf(b, sizeof b, "EV%04X", (unsigned)event);
    return b;
}

// a failed status as the module's code word and plain words (never a line of the game's text: libsa1's why is about files)
int lines_fail(ILuaBase *L, const sa1_context *ctx, uint32_t event, sa1_status st)
{
    switch (st) {
    case SA1_ERR_NOT_LOADED:
        return push_nil_msg(L, ev_name(event) + "'s lines are not loaded yet (EmoteLinesLoad)", "not_loaded");
    case SA1_ERR_NOT_FOUND:
        return push_nil_msg(L, ev_name(event) + " has no lines", "not_found");
    case SA1_ERR_BAD_HASH:
    case SA1_ERR_BAD_FORMAT: {
        sa1_emote_lines_info info;
        std::memset(&info, 0, sizeof info);
        info.struct_size = sizeof info;
        std::string why;
        if (ctx && sa1_emote_lines_info_get(ctx, event, &info) == SA1_OK) {
            info.why[sizeof info.why - 1] = 0;
            why = info.why;
        }
        if (why.empty()) {
            why = st == SA1_ERR_BAD_HASH ? "your disc's " + ev_name(event) + ".PRS does not match the US 1.005 disc"
                                         : ev_name(event) + ".PRS's line table is not as expected";
        }
        return push_nil_msg(L, scrubbed(why), "bad_disc");
    }
    case SA1_ERR_INVALID_ARGUMENT:
        return push_nil_msg(L, "no such line or language", "bad_argument");
    case SA1_ERR_NOT_IMPLEMENTED:
    case SA1_ERR_UNSUPPORTED:
        return push_nil_msg(L, "this libsa1 does not read the cutscenes' lines yet", "unsupported");
    case SA1_ERR_LIMIT:
        return push_nil_msg(L, "a line too long for its buffer", "limit");
    default: {
        const char *t = sa1_status_string(st);
        return push_nil_msg(L, std::string("the lines could not be read: ") + (t ? t : "error"), "error");
    }
    }
}

const char *lines_status_word(sa1_status st)
{
    switch (st) {
    case SA1_OK: return "loaded";
    case SA1_ERR_NOT_LOADED: return "not_loaded";
    case SA1_ERR_NOT_FOUND: return "none";
    case SA1_ERR_BAD_HASH:
    case SA1_ERR_BAD_FORMAT: return "bad_disc";
    default: return "error";
    }
}

}  // namespace

// tests (feat_emote_binding_test.cpp): the lines' loader
size_t gsa1_emote_lines_waiting() { return g_lines_pool.waiting(); }
uint64_t gsa1_emote_lines_queued() { return g_lines_pool.queued(); }
uint64_t gsa1_emote_lines_finished() { return g_lines_pool.done() + g_lines_pool.dropped(); }

// gsa1.EmoteLinesLoad(event) -> true | nil, message, code
GSA1_FN(gsa1_emote_EmoteLinesLoad)
{
    uint32_t event = 0;
    if (!lines_event_arg(LUA, 1, event)) {
        return push_nil_msg(LUA, "EmoteLinesLoad(event: a cutscene's number, 3 = EV0003)", "bad_argument");
    }
    gsa1::Session *se = session();
    if (!se || !se->ready()) {
        return push_nil_msg(LUA, "G-SA1 is not initialised (the disc is not loaded yet)", "not_ready");
    }
    sa1_emote_lines_info info;
    std::memset(&info, 0, sizeof info);
    info.struct_size = sizeof info;
    sa1_status st = sa1_emote_lines_info_get(se->ctx(), event, &info);
    if (SA1_FAILED(st)) return lines_fail(LUA, se->ctx(), event, st);
    if (info.status == SA1_OK) {
        LUA->PushBool(true);
        return 1;
    }
    if (info.status != SA1_ERR_NOT_LOADED) return lines_fail(LUA, se->ctx(), event, info.status);
    if (!g_lines_pool.queue(se->ctx(), event)) {
        return push_nil_msg(LUA, "too many cutscenes' lines are waiting to load", "limit");
    }
    LUA->PushBool(true);
    return 1;
}

// gsa1.EmoteLines(event) -> count | nil, message, code
GSA1_FN(gsa1_emote_EmoteLines)
{
    uint32_t event = 0;
    if (!lines_event_arg(LUA, 1, event)) {
        return push_nil_msg(LUA, "EmoteLines(event: a cutscene's number, 3 = EV0003)", "bad_argument");
    }
    gsa1::Session *se = session();
    if (!se || !se->ready()) {
        return push_nil_msg(LUA, "G-SA1 is not initialised (the disc is not loaded yet)", "not_ready");
    }
    int32_t n = sa1_emote_lines_count(se->ctx(), event);
    if (n < 0) return lines_fail(LUA, se->ctx(), event, (sa1_status)n);
    LUA->PushNumber((double)n);
    return 1;
}

// gsa1.EmoteLine(event, language, i) -> full, short | nil, message, code
GSA1_FN(gsa1_emote_EmoteLine)
{
    uint32_t event = 0;
    int32_t language = 0, line = -1;
    if (!lines_event_arg(LUA, 1, event) || !arg_int(LUA, 2, language, SA1_LINES_ENGLISH, SA1_LINES_GERMAN) ||
        !arg_int(LUA, 3, line, 0, 65535)) {
        return push_nil_msg(LUA, "EmoteLine(event, language gsa1.EMOTE.LINES_ENGLISH .. LINES_GERMAN, line 0 ..)",
                            "bad_argument");
    }
    gsa1::Session *se = session();
    if (!se || !se->ready()) {
        return push_nil_msg(LUA, "G-SA1 is not initialised (the disc is not loaded yet)", "not_ready");
    }
    char buf[SA1_LINE_MAX_BYTES];
    size_t len = 0;
    buf[0] = 0;
    sa1_status st = sa1_emote_line(se->ctx(), event, language, (uint32_t)line, buf, sizeof buf, &len);
    if (SA1_FAILED(st)) return lines_fail(LUA, se->ctx(), event, st);
    if (len >= sizeof buf) len = sizeof buf - 1;
    std::string full(buf, len);
    std::string shortf = gsa1_emote_short_line(full);
    LUA->PushString(full.c_str(), (unsigned int)full.size());
    LUA->PushString(shortf.c_str(), (unsigned int)shortf.size());
    return 2;
}

// gsa1.EmoteLinesInfo(event) -> {status, lines, bytes, dropped = {[1] .. [4]}, why} | nil, message, code
GSA1_FN(gsa1_emote_EmoteLinesInfo)
{
    uint32_t event = 0;
    if (!lines_event_arg(LUA, 1, event)) {
        return push_nil_msg(LUA, "EmoteLinesInfo(event: a cutscene's number, 3 = EV0003)", "bad_argument");
    }
    gsa1::Session *se = session();
    if (!se || !se->ready()) {
        return push_nil_msg(LUA, "G-SA1 is not initialised (the disc is not loaded yet)", "not_ready");
    }
    sa1_emote_lines_info info;
    std::memset(&info, 0, sizeof info);
    info.struct_size = sizeof info;
    sa1_status st = sa1_emote_lines_info_get(se->ctx(), event, &info);
    if (SA1_FAILED(st)) return lines_fail(LUA, se->ctx(), event, st);
    info.why[sizeof info.why - 1] = 0;
    LUA->CreateTable();
    int t = LUA->Top();
    raw_str(LUA, t, "status", lines_status_word(info.status));
    raw_num(LUA, t, "lines", info.lines);
    raw_num(LUA, t, "bytes", info.bytes);
    raw_str(LUA, t, "why", scrubbed(info.why));
    int d = sub_named(LUA, t, "dropped");
    for (int k = SA1_LINES_ENGLISH; k <= SA1_LINES_GERMAN; k++) {
        LUA->PushNumber((double)k);
        LUA->PushNumber((double)info.dropped[k]);
        LUA->RawSet(d);
    }
    LUA->Pop();
    return 1;
}
#endif

// gsa1.EmoteStop(id [, how]) -> true | nil, message, code
GSA1_FN(gsa1_emote_EmoteStop)
{
    int32_t id = 0, how = (int32_t)SA1_EMOTE_STOP_NOW;
    if (!arg_absent(LUA, 2) && !arg_int(LUA, 2, how, 0, 1)) {
        return push_nil_msg(LUA, "EmoteStop(id [, gsa1.EMOTE.STOP_NOW | STOP_BLEND])", "bad_argument");
    }
    gsa1::Character *c = emote_char_arg(LUA, 1, id);
    if (!c) {
        return push_nil_msg(LUA, "no such character (EmoteStop(id of a character of yours [, how]))", "not_found");
    }
    gsa1::Session *se = session();
    if (!se || !se->ready()) {
        return push_nil_msg(LUA, "G-SA1 is not initialised", "not_ready");
    }
    sa1_status st = gsa1::emote_stop(se->ctx(), id, (uint32_t)how);
    if (SA1_FAILED(st)) {
        return push_nil_msg(LUA, scrubbed(gsa1::emote_error(se->ctx(), st)), gsa1::emote_code(st));
    }
    LUA->PushBool(true);
    return 1;
}

// gsa1.EmoteState(id) -> state, key, item, frame | nil
GSA1_FN(gsa1_emote_EmoteState)
{
    int32_t id = 0;
    gsa1::Character *c = emote_char_arg(LUA, 1, id);
    if (!c) {
        LUA->PushNil();
        return 1;
    }
    const sa1_state_ex &s = c->st;
    // a state libsa1 never filled (struct_size short of the emote fields): nothing plays
    bool has = s.struct_size >= offsetof(sa1_state_ex, emote_frame) + sizeof(float);
    uint32_t state = has ? s.emote_state : 0u;
    LUA->PushNumber(state);
    if (has && state != 0u && s.emote_row >= 0) {
        LUA->PushString(gsa1::emote_key(SA1_EMOTE_ROW, (uint32_t)s.emote_row).c_str());
    } else if (has && state != 0u && s.emote_extra >= 0) {
        LUA->PushString(gsa1::emote_key(SA1_EMOTE_EXTRA, (uint32_t)s.emote_extra).c_str());
    } else {
        LUA->PushNil();
    }
    LUA->PushNumber(has && state != 0u ? (double)s.emote_item : -1.0);
    LUA->PushNumber(has && state != 0u ? (double)s.emote_frame : 0.0);
    return 4;
}

namespace {

void emote_open(ILuaBase *L, int t)
{
    L->PushString("EMOTE");
    L->CreateTable();
    int c = L->Top();
    raw_num(L, c, "LOOP", gsa1::kEmoteLoop);
    raw_num(L, c, "IN_AIR", SA1_EMOTE_IN_AIR);
    raw_num(L, c, "KEEP_INPUT", SA1_EMOTE_KEEP_INPUT);
    raw_num(L, c, "NO_PROPS", SA1_EMOTE_NO_PROPS);
    raw_num(L, c, "NO_TRAIL", SA1_EMOTE_NO_TRAIL);
    raw_num(L, c, "CHAIN", SA1_EMOTE_CHAIN);
    raw_num(L, c, "STOP_NOW", SA1_EMOTE_STOP_NOW);
    raw_num(L, c, "STOP_BLEND", SA1_EMOTE_STOP_BLEND);
    raw_num(L, c, "STATE_NONE", SA1_EMOTE_STATE_NONE);
    raw_num(L, c, "STATE_PLAYING", SA1_EMOTE_STATE_PLAYING);
    raw_num(L, c, "STATE_ENDING", SA1_EMOTE_STATE_ENDING);
    raw_num(L, c, "ROW", SA1_EMOTE_ROW);
    raw_num(L, c, "EXTRA", SA1_EMOTE_EXTRA);
    raw_num(L, c, "PLAY_DEFAULT", SA1_EMOTE_PLAY_DEFAULT);
    raw_num(L, c, "PLAY_ONCE", SA1_EMOTE_PLAY_ONCE);
    raw_num(L, c, "PLAY_LOOP", SA1_EMOTE_PLAY_LOOP);
    raw_num(L, c, "MAX_ITEMS", SA1_EMOTE_MAX_ITEMS);
    raw_num(L, c, "FORM_NORMAL", SA1_EMOTE_FORM_NORMAL);
    raw_num(L, c, "FORM_SUPER", SA1_EMOTE_FORM_SUPER);
    raw_num(L, c, "CLASS_STAND", SA1_EMOTE_CLASS_STAND);
    raw_num(L, c, "CLASS_IDLE", SA1_EMOTE_CLASS_IDLE);
    raw_num(L, c, "CLASS_POSE", SA1_EMOTE_CLASS_POSE);
    raw_num(L, c, "CLASS_MOVE", SA1_EMOTE_CLASS_MOVE);
    raw_num(L, c, "CLASS_AIR", SA1_EMOTE_CLASS_AIR);
    raw_num(L, c, "CLASS_BRAKE", SA1_EMOTE_CLASS_BRAKE);
    raw_num(L, c, "CLASS_BALL", SA1_EMOTE_CLASS_BALL);
    raw_num(L, c, "CLASS_ATTACK", SA1_EMOTE_CLASS_ATTACK);
    raw_num(L, c, "CLASS_CARRY", SA1_EMOTE_CLASS_CARRY);
    raw_num(L, c, "CLASS_SETPIECE", SA1_EMOTE_CLASS_SETPIECE);
    raw_num(L, c, "CLASS_HURT", SA1_EMOTE_CLASS_HURT);
    raw_num(L, c, "CLASS_FISH", SA1_EMOTE_CLASS_FISH);
    raw_num(L, c, "CLASS_SWIM", SA1_EMOTE_CLASS_SWIM);
    raw_num(L, c, "CLASS_BOARD", SA1_EMOTE_CLASS_BOARD);
    raw_num(L, c, "CLASS_SUPER", SA1_EMOTE_CLASS_SUPER);
    raw_num(L, c, "F_NEEDS_PROP", SA1_EMOTE_F_NEEDS_PROP);
    raw_num(L, c, "F_HOLD", SA1_EMOTE_F_HOLD);
    raw_num(L, c, "F_SUPER_ONLY", SA1_EMOTE_F_SUPER_ONLY);
    raw_num(L, c, "F_BOARD", SA1_EMOTE_F_BOARD);
    raw_num(L, c, "F_OTHER_OBJECT", SA1_EMOTE_F_OTHER_OBJECT);
    raw_num(L, c, "F_EXTRA", SA1_EMOTE_F_EXTRA);
#if defined(SA1_API_EMOTE_HOLD)
    // version 2 (round 0.9.4b, objects2_plan.md 11.2): the end mode HOLD and its state
    raw_num(L, c, "HOLD", SA1_EMOTE_HOLD);
    raw_num(L, c, "STATE_HOLDING", SA1_EMOTE_STATE_HOLDING);
    // version 3 (round 0.9.4e): Emote's play rate, the range libsa1 accepts
    raw_num(L, c, "SPEED_MIN", kEmoteSpeedMin);
    raw_num(L, c, "SPEED_MAX", kEmoteSpeedMax);
#endif
#if defined(SA1_API_EMOTE_EVENT)
    // version 4 (round 100-EV): the cutscene animations
    raw_num(L, c, "SOURCE_EVENT", SA1_EMOTE_EVENT);
    raw_num(L, c, "EVENT", SA1_EMOTE_EVENT);
    raw_num(L, c, "CLASS_EVENT", SA1_EMOTE_CLASS_EVENT);
    raw_num(L, c, "F_EVENT", SA1_EMOTE_F_EVENT);
    raw_num(L, c, "F_ROOT_MOVES", SA1_EMOTE_F_ROOT_MOVES);
    raw_num(L, c, "F_LIFTED", SA1_EMOTE_F_LIFTED);
    raw_num(L, c, "F_RESTS_ON", SA1_EMOTE_F_RESTS_ON);
    raw_num(L, c, "COPT_LIFT", SA1_COPT_EMOTE_LIFT);
#endif
#if defined(SA1_API_EMOTE_LINES)
    // version 5 (1.0.0-beta2): the cutscenes' lines
    raw_num(L, c, "LINES_ENGLISH", SA1_LINES_ENGLISH);
    raw_num(L, c, "LINES_FRENCH", SA1_LINES_FRENCH);
    raw_num(L, c, "LINES_SPANISH", SA1_LINES_SPANISH);
    raw_num(L, c, "LINES_GERMAN", SA1_LINES_GERMAN);
    raw_num(L, c, "LINE_NONE", SA1_LINE_NONE);
    raw_num(L, c, "LINE_AS_STARTS", SA1_LINE_AS_STARTS);
    raw_num(L, c, "LINE_NEXT", SA1_LINE_NEXT);
    raw_num(L, c, "LINE_BEFORE", SA1_LINE_BEFORE);
    raw_num(L, c, "LINE_FIRST", SA1_LINE_FIRST);
    raw_num(L, c, "LINE_SHORT_MAX", (double)kLineShortMax);
#endif
    L->RawSet(t);
}

// round 100-EV: the loader is drained before the session unloads the disc (gsa1.Shutdown) and at the module's close
void emote_shutdown()
{
    g_ev_pool.drain();
#if defined(SA1_API_EMOTE_LINES)
    g_lines_pool.drain();
#endif
}

void emote_close(ILuaBase *L)
{
    (void)L;
    g_ev_pool.drain();
#if defined(SA1_API_EMOTE_LINES)
    g_lines_pool.drain();
#endif
}

const gsa1::FeatureFn k_emote_fns[] = {
    {"EmoteList", gsa1_emote_EmoteList},
    {"Emote", gsa1_emote_Emote},
    {"EmoteStop", gsa1_emote_EmoteStop},
    {"EmoteState", gsa1_emote_EmoteState},
#if defined(SA1_API_EMOTE_EVENT)
    {"EmoteEventLoad", gsa1_emote_EmoteEventLoad},
    {"EmoteEventReady", gsa1_emote_EmoteEventReady},
#endif
#if defined(SA1_API_EMOTE_LINES)
    {"EmoteLinesLoad", gsa1_emote_EmoteLinesLoad},
    {"EmoteLines", gsa1_emote_EmoteLines},
    {"EmoteLine", gsa1_emote_EmoteLine},
    {"EmoteLinesInfo", gsa1_emote_EmoteLinesInfo},
#endif
};

}  // namespace

// version 1 (0.9.4a): EmoteList, Emote, EmoteStop, EmoteState, gsa1.EMOTE; version 2 (0.9.4b, with libsa1's
// SA1_API_EMOTE_HOLD): Emote's flag gsa1.EMOTE.HOLD, EmoteState's STATE_HOLDING; version 3 (0.9.4e): Emote's play rate
// (its 4th argument; sa1_emote_item.speed is libsa1's since SA1_API_EMOTE), gsa1.EMOTE.SPEED_MIN / SPEED_MAX. A libsa1
// without HOLD stays version 1 (the versions are cumulative); its Emote takes the speed all the same
// version 4 (round 100-EV, with libsa1's SA1_API_EMOTE_EVENT): the cutscene animations (EmoteList's "e<n>" rows,
// EmoteEventLoad, EmoteEventReady, Emote's "not_loaded", the EMOTE constants of the header comment)
// version 5 (G-SA1 1.0.0-beta2, with libsa1's SA1_API_EMOTE_LINES): the cutscenes' lines (EmoteLinesLoad, EmoteLines,
// EmoteLine, EmoteLinesInfo, EmoteList's line / line_how / lines_by_event, the LINE constants)
#if defined(SA1_API_EMOTE_LINES) && defined(SA1_API_EMOTE_EVENT) && defined(SA1_API_EMOTE_HOLD)
GSA1_FEATURE(emote, 5, k_emote_fns, emote_open, emote_close, gsa1::kCloseDefault);
#elif defined(SA1_API_EMOTE_EVENT) && defined(SA1_API_EMOTE_HOLD)
GSA1_FEATURE(emote, 4, k_emote_fns, emote_open, emote_close, gsa1::kCloseDefault);
#elif defined(SA1_API_EMOTE_HOLD)
GSA1_FEATURE(emote, 3, k_emote_fns, emote_open, emote_close, gsa1::kCloseDefault);
#else
GSA1_FEATURE(emote, 1, k_emote_fns, emote_open, emote_close, gsa1::kCloseDefault);
#endif
GSA1_FEATURE_ON_SHUTDOWN(emote, emote_shutdown);

#endif
