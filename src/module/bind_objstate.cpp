// G-SA1 module: the feature "objstate" (1.0.0-beta2, lane b2-o-state; sadc docs/research/gsa1_100_b2.md 4.1 and M-7,
// gsa1_100_plan.md 3.3 with its Review R100.10 / R100.12, build/research/plan100b2/r3/section.md 6.2; libsa1.h "SET host
// state", SA1_API_SET_HOST). The game keeps the checkpoint store (B_8C78C590: the place, the angles, the clock of the last
// O Save Point touched) and the switch flags (B_8C78C5B4[32]) beyond one object; a host's re-made world (every respawn makes
// a new character) would lose them, so libsa1 hands them to the host and back. The addon's side is
// feat/{sh,cl,sv}_objstate.lua; the objects themselves stay the feature "objects" (bind_objects.cpp).
//
// Lua API (feature version 1; GSA1.HasFeature("objstate", 1); only with a libsa1 that has SA1_API_SET_HOST, else the feature is
// absent). Units: Hammer units. id: a ticking character of this client (not a puppet). They never raise a Lua error.
//   gsa1.SetCheckpointGet(id [, out]) -> out | nil, message, code
//       out = {valid (1: a touch was seen in this world since it was made; 0: none), stage, minute, second, frame (the clock at
//       the store), x, y, z (player 0's place at the store, host space), ax, ay, az (its angles, the game's BAMS words), record
//       (the O Save Point record whose touch made the store), step (the world's step of that touch)}; raw sets only, out is
//       filled when it is passed.
//   gsa1.SetCheckpointPut(id, store [, keep_rings]) -> true | nil, message, code
//       store = a table with stage, minute, second, frame, x, y, z, ax, ay, az (what SetCheckpointGet gave); at the world's next
//       pair with records libsa1 writes it and runs the game's own restore 8C064EB2 (the place, the angles, the clock, the
//       rings to 0, the 120-step item bit). keep_rings true: the rings the restore takes are given back
//       (SA1_SET_CP_KEEP_RINGS, a host deviation behind gsa1_set_checkpoint_rings 0).
//   gsa1.SetSwitchGet(id) -> on, changed | nil, message, code
//       on: bit n = switch ID n on in the character's world after its last pair; changed: the IDs its own code changed since the
//       last get (the get clears them). Both 0 .. 4294967295.
//   gsa1.SetSwitchPut(on) -> true | nil, message, code
//       the host's flags for every world of this client that holds SET records, and every one made later: at each world's next
//       pair an ID whose bit differs, and that the world did not change itself since its last get, is written through the
//       game's own 8C067D64.
//   gsa1.ObjStateDraws(id, x, y, z, r) -> draws, primitives | nil, message, code
//       the SA1_DRAW_OBJECT draws of character id's last render with a triangle corner, a sprite's anchor or a line's end within
//       r HU (0 < r <= 4096) of the point, and how many such primitives: what the self-check "switch drawn" counts (a switch's
//       base and button through 8C638DEC).
//   gsa1.OBJSTATE = {CP_KEEP_RINGS, SWITCH_IDS = 32, CHECKPOINT_SIZE (sizeof sa1_set_checkpoint)}
// Codes: "bad_argument", "not_ready" (no disc), "not_found" (no such character, a puppet), "unsupported" (libsa1 says no, with
// its plain reason: no SET records yet, a world that has run no pair with records since it was made, a follower, "B did not land
// in this build"), "fault".
#include <algorithm>
#include <cmath>
#include <cstddef>
#include <cstdint>
#include <cstring>
#include <string>

#include "GarrysMod/Lua/Interface.h"

#include "../core/session.hpp"
#include "gsa1_feature.hpp"
#include "gsa1_module_internal.hpp"

#if defined(SA1_API_SET_HOST)

using namespace gsa1::mod;
namespace LT = GarrysMod::Lua::Type;

namespace {

const char *os_code(sa1_status st)
{
    switch (st) {
    case SA1_ERR_UNSUPPORTED: return "unsupported";
    case SA1_ERR_NOT_FOUND: return "not_found";
    case SA1_ERR_NOT_LOADED: return "not_ready";
    case SA1_ERR_GAME_FAULT:
    case SA1_ERR_NOT_IMPLEMENTED: return "fault";
    case SA1_ERR_INVALID_ARGUMENT: return "bad_argument";
    default: return "error";
    }
}

// libsa1's own reason (sa1_last_error), else its status text
std::string os_reason(gsa1::Session *se, sa1_status st)
{
    const char *e = se ? sa1_last_error(se->ctx()) : nullptr;
    return scrubbed(e && *e ? e : sa1_status_string(st));
}

// a ticking character of the session (not a puppet) by its Lua id, or nullptr with `nil, message, code` pushed
gsa1::Character *os_char(ILuaBase *L, int32_t id, int &ret)
{
    gsa1::Session *se = session();
    if (!se || !se->ready()) {
        ret = push_nil_msg(L, "G-SA1 is not initialised (the disc is not loaded yet)", "not_ready");
        return nullptr;
    }
    gsa1::Character *c = se->get(id);
    if (!c || c->puppet) {
        ret = push_nil_msg(L, "no such character", "not_found");
        return nullptr;
    }
    return c;
}

// t[k] as a whole number in [lo, hi]
bool field_int(ILuaBase *L, int t, const char *k, double lo, double hi, double &out)
{
    if (!raw_get_number(L, t, k, out)) {
        return false;
    }
    return std::floor(out) == out && out >= lo && out <= hi;
}

// an unsigned 32-bit argument (a whole number 0 .. 4294967295)
bool arg_u32(ILuaBase *L, int i, uint32_t &out)
{
    double v = 0.0;
    if (!arg_number(L, i, v) || std::floor(v) != v || v < 0.0 || v > 4294967295.0) {
        return false;
    }
    out = (uint32_t)v;
    return true;
}

}  // namespace

// gsa1.SetCheckpointGet(id [, out]) -> out | nil, message, code
GSA1_FN(gsa1_objstate_SetCheckpointGet)
{
    int32_t id = 0;
    if (!arg_int(LUA, 1, id, 1, 2147483647.0)) {
        return push_nil_msg(LUA, "SetCheckpointGet(id [, out])", "bad_argument");
    }
    int ret = 0;
    if (!os_char(LUA, id, ret)) {
        return ret;
    }
    gsa1::Session *se = session();
    sa1_set_checkpoint cp;
    std::memset(&cp, 0, sizeof cp);
    cp.struct_size = sizeof cp;
    sa1_status st = sa1_set_checkpoint_get(se->ctx(), id, &cp);
    if (SA1_FAILED(st)) {
        return push_nil_msg(LUA, os_reason(se, st), os_code(st));
    }
    int t = out_table(LUA, 2);
    raw_num(LUA, t, "valid", cp.valid);
    raw_num(LUA, t, "stage", cp.stage);
    raw_num(LUA, t, "minute", cp.minute);
    raw_num(LUA, t, "second", cp.second);
    raw_num(LUA, t, "frame", cp.frame);
    raw_num(LUA, t, "x", cp.position[0]);
    raw_num(LUA, t, "y", cp.position[1]);
    raw_num(LUA, t, "z", cp.position[2]);
    raw_num(LUA, t, "ax", cp.angle[0]);
    raw_num(LUA, t, "ay", cp.angle[1]);
    raw_num(LUA, t, "az", cp.angle[2]);
    raw_num(LUA, t, "flags", cp.flags);
    raw_num(LUA, t, "record", cp.record);
    raw_num(LUA, t, "step", cp.step);
    return 1;
}

// gsa1.SetCheckpointPut(id, store [, keep_rings]) -> true | nil, message, code
GSA1_FN(gsa1_objstate_SetCheckpointPut)
{
    int32_t id = 0;
    if (!arg_int(LUA, 1, id, 1, 2147483647.0) || LUA->GetType(2) != LT::Table) {
        return push_nil_msg(LUA, "SetCheckpointPut(id, store [, keep_rings])", "bad_argument");
    }
    int t3 = LUA->GetType(3);
    if (t3 != LT::Nil && t3 != LT::None && t3 != LT::Bool) {
        return push_nil_msg(LUA, "SetCheckpointPut: keep_rings is true or false", "bad_argument");
    }
    bool keep = t3 == LT::Bool && LUA->GetBool(3);
    int t = absidx(LUA, 2);
    double stage, minute, second, frame, x, y, z, ax, ay, az;
    if (!field_int(LUA, t, "stage", 0, 65535, stage) || !field_int(LUA, t, "minute", 0, 99, minute) ||
        !field_int(LUA, t, "second", 0, 59, second) || !field_int(LUA, t, "frame", 0, 59, frame)) {
        return push_nil_msg(LUA, "SetCheckpointPut: store.stage 0..65535, minute 0..99, second and frame 0..59 (whole numbers)",
                            "bad_argument");
    }
    if (!raw_get_number(LUA, t, "x", x) || !raw_get_number(LUA, t, "y", y) || !raw_get_number(LUA, t, "z", z) ||
        std::fabs(x) > 1e9 || std::fabs(y) > 1e9 || std::fabs(z) > 1e9) {
        return push_nil_msg(LUA, "SetCheckpointPut: store.x, y, z are the place (finite numbers)", "bad_argument");
    }
    if (!field_int(LUA, t, "ax", -2147483648.0, 2147483647.0, ax) ||
        !field_int(LUA, t, "ay", -2147483648.0, 2147483647.0, ay) ||
        !field_int(LUA, t, "az", -2147483648.0, 2147483647.0, az)) {
        return push_nil_msg(LUA, "SetCheckpointPut: store.ax, ay, az are the game's angle words (whole numbers)", "bad_argument");
    }
    int ret = 0;
    if (!os_char(LUA, id, ret)) {
        return ret;
    }
    gsa1::Session *se = session();
    sa1_set_checkpoint cp;
    std::memset(&cp, 0, sizeof cp);
    cp.struct_size = sizeof cp;
    cp.valid = 1;
    cp.stage = (uint32_t)stage;
    cp.minute = (uint8_t)minute;
    cp.second = (uint8_t)second;
    cp.frame = (uint8_t)frame;
    cp.position[0] = (float)x;
    cp.position[1] = (float)y;
    cp.position[2] = (float)z;
    cp.angle[0] = (int32_t)ax;
    cp.angle[1] = (int32_t)ay;
    cp.angle[2] = (int32_t)az;
    cp.flags = keep ? SA1_SET_CP_KEEP_RINGS : 0u;
    sa1_status st = sa1_set_checkpoint_put(se->ctx(), id, &cp);
    if (SA1_FAILED(st)) {
        return push_nil_msg(LUA, os_reason(se, st), os_code(st));
    }
    LUA->PushBool(true);
    return 1;
}

// gsa1.SetSwitchGet(id) -> on, changed | nil, message, code
GSA1_FN(gsa1_objstate_SetSwitchGet)
{
    int32_t id = 0;
    if (!arg_int(LUA, 1, id, 1, 2147483647.0)) {
        return push_nil_msg(LUA, "SetSwitchGet(id)", "bad_argument");
    }
    int ret = 0;
    if (!os_char(LUA, id, ret)) {
        return ret;
    }
    gsa1::Session *se = session();
    uint32_t on = 0, changed = 0;
    sa1_status st = sa1_set_switch_get(se->ctx(), id, &on, &changed);
    if (SA1_FAILED(st)) {
        return push_nil_msg(LUA, os_reason(se, st), os_code(st));
    }
    LUA->PushNumber((double)on);
    LUA->PushNumber((double)changed);
    return 2;
}

// gsa1.SetSwitchPut(on) -> true | nil, message, code
GSA1_FN(gsa1_objstate_SetSwitchPut)
{
    uint32_t on = 0;
    if (!arg_u32(LUA, 1, on)) {
        return push_nil_msg(LUA, "SetSwitchPut(on): bit n = switch ID n on (a whole number 0 .. 4294967295)", "bad_argument");
    }
    gsa1::Session *se = session();
    if (!se || !se->ready()) {
        return push_nil_msg(LUA, "G-SA1 is not initialised (the disc is not loaded yet)", "not_ready");
    }
    sa1_status st = sa1_set_switch_put(se->ctx(), on);
    if (SA1_FAILED(st)) {
        return push_nil_msg(LUA, os_reason(se, st), os_code(st));
    }
    LUA->PushBool(true);
    return 1;
}

// gsa1.ObjStateDraws(id, x, y, z, r) -> draws, primitives | nil, message, code
GSA1_FN(gsa1_objstate_ObjStateDraws)
{
    int32_t id = 0;
    double x, y, z, r;
    if (!arg_int(LUA, 1, id, 1, 2147483647.0) || !arg_number(LUA, 2, x) || !arg_number(LUA, 3, y) || !arg_number(LUA, 4, z) ||
        !arg_number(LUA, 5, r) || !(r > 0.0 && r <= 4096.0) || std::fabs(x) > 1e9 || std::fabs(y) > 1e9 || std::fabs(z) > 1e9) {
        return push_nil_msg(LUA, "ObjStateDraws(id, x, y, z, r): a point and a radius 0 < r <= 4096 HU", "bad_argument");
    }
    int ret = 0;
    gsa1::Character *c = os_char(LUA, id, ret);
    if (!c) {
        return ret;
    }
    const double r2 = r * r;
    auto near = [&](const float *p) {
        if (!std::isfinite(p[0]) || !std::isfinite(p[1]) || !std::isfinite(p[2])) {
            return false;
        }
        double dx = p[0] - x, dy = p[1] - y, dz = p[2] - z;
        return dx * dx + dy * dy + dz * dz <= r2;
    };
    uint32_t draws = 0, prims = 0;
    for (const sa1_draw &d : c->r_draws) {
        if (!(d.flags & SA1_DRAW_OBJECT) || d.count == 0) {
            continue;
        }
        uint32_t here = 0;
        if (d.prim == SA1_PRIM_TRIANGLES) {
            uint32_t end = std::min(d.first + d.count, c->r_triangles);
            for (uint32_t tri = d.first; tri < end; tri++) {
                const size_t base = (size_t)tri * 9u;
                if (base + 9u > c->r_tpos.size()) {
                    break;
                }
                if (near(&c->r_tpos[base]) || near(&c->r_tpos[base + 3u]) || near(&c->r_tpos[base + 6u])) {
                    here++;
                }
            }
        } else if (d.prim == SA1_PRIM_SPRITES) {
            uint32_t end = std::min(d.first + d.count, (uint32_t)c->r_sprites.size());
            for (uint32_t s = d.first; s < end; s++) {
                if (near(c->r_sprites[s].position)) {
                    here++;
                }
            }
        } else if (d.prim == SA1_PRIM_LINES) {
            uint32_t end = std::min(d.first + d.count, (uint32_t)(c->r_lines.size() / 2u));
            for (uint32_t s = d.first; s < end; s++) {
                if (near(c->r_lines[2u * s].position) || near(c->r_lines[2u * s + 1u].position)) {
                    here++;
                }
            }
        }
        if (here > 0) {
            draws++;
            prims += here;
        }
    }
    LUA->PushNumber(draws);
    LUA->PushNumber(prims);
    return 2;
}

namespace {

void objstate_open(ILuaBase *L, int t)
{
    L->PushString("OBJSTATE");
    L->CreateTable();
    int c = L->Top();
    raw_num(L, c, "CP_KEEP_RINGS", SA1_SET_CP_KEEP_RINGS);
    raw_num(L, c, "SWITCH_IDS", 32);
    raw_num(L, c, "CHECKPOINT_SIZE", (double)sizeof(sa1_set_checkpoint));
    L->RawSet(t);
}

const gsa1::FeatureFn k_objstate_fns[] = {
    {"SetCheckpointGet", gsa1_objstate_SetCheckpointGet},
    {"SetCheckpointPut", gsa1_objstate_SetCheckpointPut},
    {"SetSwitchGet", gsa1_objstate_SetSwitchGet},
    {"SetSwitchPut", gsa1_objstate_SetSwitchPut},
    {"ObjStateDraws", gsa1_objstate_ObjStateDraws},
};

}  // namespace

// version 1 (1.0.0-beta2): the checkpoint store, the switch flags, the object draws near a point, gsa1.OBJSTATE
GSA1_FEATURE(objstate, 1, k_objstate_fns, objstate_open, nullptr, gsa1::kCloseDefault);

#endif  // SA1_API_SET_HOST (a libsa1 without the SET host state: no feature "objstate"; GSA1.HasFeature("objstate") is false)
