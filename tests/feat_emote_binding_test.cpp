// feat_emote_binding_test: the emote feature through the module's Lua functions (round 0.9.4a: sadc
// docs/research/faces_wheel_plan.md 5.6 / 6.5) - the feature "emote" (src/module/bind_emote.cpp: EmoteList, Emote,
// EmoteStop, EmoteState, gsa1.EMOTE; the core part src/core/emote.cpp). Linked like binding_test (the module's objects,
// libsa1, the mock Lua stack of tests/mock_lua.hpp) by build.py, run with --gdi GAME.gdi.
//
//   feat_emote_binding_test [--gdi GAME.gdi] [--bsp gm_construct.bsp]
//
// Without the disc: gsa1.FEATURES.emote = 1, the functions registered, gsa1.EMOTE = libsa1's macros (LOOP is G-SA1's own),
// EmoteList before the disc -> nil, "not_ready"; Emote with an unknown key -> nil, "unknown ...", "bad_argument" (the key is
// checked before the character); with no character -> nil, message, "not_found"; EmoteState of no character -> nil; bad
// flags / how -> "bad_argument"; no Lua error and an empty stack after every call.
// With the disc: EmoteList(kind, form) for each of the 8 character entries (Sonic, Tails, Knuckles, Amy, E-102, Big, Super
// Sonic kind 8, the General form) without a world - libsa1 094a-lib-emote's list sizes (107 / 140 / 122 / 105 / 89 / 96 /
// 92 / 119), non-empty names, every key parses back to its (source, index), dup points at an earlier entry; Knuckles'
// k_panch0 is row 54 alone (round 0.9.9a: row 39 is k_kimepose0, the level clear pose); Eggman's list is step E's (G-SA1 1.0.0-beta2, emotes_ev.md
// 16.2.3-16.2.4, E1): 24 rows, 3 extras and 20 cutscene animations (Tikal's 9, 0, 36): libsa1 0.7 opened its step E gate (L7 passed, lane b2-p1), so
// both lists empty again fail with an info line saying so (the wheel would keep them off). With gm_construct (read only from the Garry's Mod
// install; skipped when it is not there): a standing Sonic plays "a3" (Emote -> true, EmoteState PLAYING with key a3 after
// two pairs), EmoteStop(STOP_NOW) ends it; an entry not offered ("a130" for a normal Sonic) -> nil, "... is not available
// for Sonic", "bad_argument".
// Round 0.9.4b (objects2_plan.md 11.2; libsa1's SA1_API_EMOTE_HOLD, 094b-lib-emote): gsa1.FEATURES.emote = 2,
// gsa1.EMOTE.HOLD / STATE_HOLDING = libsa1's macros; with gm_construct: Emote(id, "a75", HOLD) (s_kimepose0, the wheel's
// "Hold the last pose") -> EmoteState HOLDING, key a75, frame 64 (its last frame) and still so 60 pairs later; the stick
// ends it (NONE); the pose held again, Emote(a3) replaces it; held again, EmoteStop(STOP_BLEND) blends back to standing
// (PLAYING / ENDING, then NONE); without HOLD a75 ends by itself (never HOLDING).
// Round 0.9.4e (gsa1_rounds_plan.md 14.1aa, the owner: "being able to change the animation's play rate"; the wheel's per-slot
// rate x gsa1_wheel_speed reaches libsa1's sa1_emote_item.speed): gsa1.FEATURES.emote = 3, gsa1.EMOTE.SPEED_MIN / SPEED_MAX
// = 1/64 / 16 (libsa1's item check); Emote's 4th argument: 32, 1/128, -1, a string -> "bad_argument" (before the
// character), 2 / 0.5 / 0 (= 1) / nil pass to the character check. With gm_construct: the emote's frame (EmoteState) per
// pair of a3 (s_wait3) at speed 1, 2 and 0.5 over the same window of pairs - speed 2 advances twice as many frames, 0.5
// half (within 5 %), speed 0 and nil = speed 1 exactly; Emote(a75, HOLD, 2) reaches HOLDING on frame 64 in about half the
// pairs of speed 1.
// Round 100-EV (G-SA1 1.0.0-beta1, libsa1's SA1_API_EMOTE_EVENT; sadc docs/research/emotes_ev.md 7.2, 10.2): gsa1.FEATURES.emote
// = 4, EmoteEventLoad / EmoteEventReady registered, gsa1.EMOTE's cutscene constants; the key "e<n>"; EmoteEventLoad before
// the disc -> not_ready; EmoteList's lists grow by the cutscene animations (Sonic 80, Tails 65, Knuckles 35, Amy 88, E-102 31,
// Big 35) with their fields (the owner's example ev0003_2: event 3, #2, cast sonic + tails, pace 0.7, lift 1.682 - the drawn
// body's since r1-fix-ev, tools/emote_lift.tsv in libsa1 - notes
// "lifted onto the floor"); EmoteEventReady false, EmoteEventLoad true, then ready within 5 s (the loader thread); with
// gm_construct, Emote of one not loaded -> nil, "... not loaded yet", "not_loaded" (the load queued), ready, then Emote ->
// true, PLAYING; the drain: 88 loads queued, gsa1.Shutdown returns with none waiting (dropped + done = queued).
// G-SA1 1.0.0-beta2 (libsa1's SA1_API_EMOTE_LINES; sadc docs/research/emotes_ev.md 16.3.7, 16.6 H5; lane b2-wheel): gsa1.FEATURES.emote
// = 5, EmoteLinesLoad / EmoteLines / EmoteLine / EmoteLinesInfo registered, gsa1.EMOTE's LINE constants; the short form
// (bind_emote.cpp gsa1_emote_short_line) on MADE-UP strings: at most 28 characters, cut at a word end with U+2026, rows joined,
// accents one character each, a short line unchanged; without the disc -> not_ready, bad arguments -> bad_argument (Japanese,
// language 0, included). With the disc, once libsa1 reads the lines (its stub answers "unsupported": then an info line, and
// tests/feat_emotelines_binding_test.cpp is the strict real path): EmoteList's ev0003_2 is EV0003's line 0 "said next" and
// ev0003_1 its line 4 "said as it starts" (the owner's example, emotes_ev.md 16.3.3), EmoteLines before a load -> not_loaded,
// EmoteLinesLoad -> true, the count after the loader thread, EmoteLine's short form within 28 characters, EmoteLinesInfo; the
// drain: Sonic's cutscenes' lines queued, gsa1.Shutdown returns with none waiting. No line of the game's text is printed.
#ifdef _WIN32
#ifndef NOMINMAX
#define NOMINMAX
#endif
#include <windows.h>
#endif

#include <chrono>
#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <string>
#include <thread>
#include <vector>

#include "mock_lua.hpp"
#include "../src/core/config.hpp"
#include "../src/core/emote.hpp"
#include "../src/core/util.hpp"
#include "../src/module/gsa1_module_internal.hpp"
#include "gmod_paths.hpp"   // where Garry's Mod is (GARRYSMOD_DIR or Steam's library list)

#if defined(SA1_API_EMOTE_EVENT)
gsa1::EmoteEventPool &gsa1_emote_event_pool();      // src/module/bind_emote.cpp (round 100-EV)
#endif
std::string gsa1_emote_short_line(const std::string &full);     // src/module/bind_emote.cpp (1.0.0-beta2)
#if defined(SA1_API_EMOTE_LINES)
size_t gsa1_emote_lines_waiting();                               // src/module/bind_emote.cpp (1.0.0-beta2): the lines' loader
uint64_t gsa1_emote_lines_queued();
uint64_t gsa1_emote_lines_finished();
#endif

namespace {

// UTF-8 code points of a string (1.0.0-beta2: the short form's characters)
size_t cps(const std::string &s)
{
    size_t n = 0;
    for (unsigned char c : s) n += (c & 0xC0u) != 0x80u;
    return n;
}

double num_of(const std::vector<Val> &r, size_t i)
{
    return i < r.size() && r[i].type == Type::Number ? r[i].num : -1e9;
}

void pairs_of(MockLua &L, double id, int n, double sy)
{
    for (int i = 0; i < n; i++) {
        L.call("Tick", {Val::number(id), Val::number(0), Val::number(sy), Val::number(0), Val::number(0),
                        Val::number(1.0 / 30.0)});
    }
}

}  // namespace

int main(int argc, char **argv)
{
    std::string gdi;
    std::string bsp = gsa1_garrysmod_dir()[0] ? std::string(gsa1_garrysmod_dir()) + "\\maps\\gm_construct.bsp" : std::string();
    if (const char *e = std::getenv("SA1_TEST_GDI")) gdi = e;
    for (int i = 1; i + 1 < argc; i++) {
        if (std::string(argv[i]) == "--gdi") gdi = argv[++i];
        else if (std::string(argv[i]) == "--bsp") bsp = argv[++i];
    }
    std::setvbuf(stdout, nullptr, _IONBF, 0);
    std::printf("G-SA1 feat_emote_binding_test\n");
#if !defined(SA1_API_EMOTE)
    CHECK(false, "libsa1.h has no emotes (round 0.9.4a, SA1_API_EMOTE)");
    std::printf("\n%d checks, %d failed\n", g_checks, g_fail);
    return 1;
#else
    MockLua L;
    lua_State state;
    std::memset(&state, 0, sizeof state);
    state.luabase = &L;
    L.state = &state;
    std::string self = gsa1::parent_dir(argv[0]);
    std::string fake_appdata = gsa1::join_path(self.empty() ? "." : self, "feat_emote_appdata");
#ifdef _WIN32
    char full[4096];
    GetFullPathNameA(fake_appdata.c_str(), sizeof full, full, nullptr);
    fake_appdata = full;
    SetEnvironmentVariableW(L"APPDATA", gsa1::widen(fake_appdata).c_str());
#else
    setenv("XDG_CONFIG_HOME", fake_appdata.c_str(), 1);
#endif
    gmod13_open(&state);
    Val g = L.globals.tab->field("gsa1");
    if (g.type != Type::Table) {
        CHECK(false, "gsa1 table");
        return 1;
    }
    Val feats = g.tab->field("FEATURES");
    bool fns = true;
    for (const char *f : {"EmoteList", "Emote", "EmoteStop", "EmoteState"}) {
        fns = fns && g.tab->field(f).type == Type::Function;
    }
#if defined(SA1_API_EMOTE_LINES) && defined(SA1_API_EMOTE_EVENT) && defined(SA1_API_EMOTE_HOLD)
    const double want_version = 5.0;      // 1.0.0-beta2: the cutscenes' lines
    for (const char *f : {"EmoteEventLoad", "EmoteEventReady", "EmoteLinesLoad", "EmoteLines", "EmoteLine", "EmoteLinesInfo"}) {
        fns = fns && g.tab->field(f).type == Type::Function;
    }
#elif defined(SA1_API_EMOTE_EVENT) && defined(SA1_API_EMOTE_HOLD)
    const double want_version = 4.0;      // round 100-EV: the cutscene animations
    for (const char *f : {"EmoteEventLoad", "EmoteEventReady"}) {
        fns = fns && g.tab->field(f).type == Type::Function;
    }
#elif defined(SA1_API_EMOTE_HOLD)
    const double want_version = 3.0;      // 0.9.4e: the play rate (version 2: HOLD, 0.9.4b)
#else
    const double want_version = 1.0;
#endif
    CHECK(fns && feats.type == Type::Table && feats.tab->field("emote").num == want_version && L.st.empty(),
          "gsa1.FEATURES.emote = %g; EmoteList, Emote, EmoteStop, EmoteState registered",
          feats.type == Type::Table ? feats.tab->field("emote").num : -1.0);
    Val K = g.tab->field("EMOTE");
    bool k = K.type == Type::Table;
    struct { const char *name; double v; } consts[] = {
        {"LOOP", (double)gsa1::kEmoteLoop}, {"IN_AIR", SA1_EMOTE_IN_AIR}, {"KEEP_INPUT", SA1_EMOTE_KEEP_INPUT},
        {"NO_PROPS", SA1_EMOTE_NO_PROPS}, {"NO_TRAIL", SA1_EMOTE_NO_TRAIL}, {"CHAIN", SA1_EMOTE_CHAIN},
        {"STOP_NOW", SA1_EMOTE_STOP_NOW}, {"STOP_BLEND", SA1_EMOTE_STOP_BLEND}, {"STATE_NONE", SA1_EMOTE_STATE_NONE},
        {"STATE_PLAYING", SA1_EMOTE_STATE_PLAYING}, {"STATE_ENDING", SA1_EMOTE_STATE_ENDING}, {"ROW", SA1_EMOTE_ROW},
        {"EXTRA", SA1_EMOTE_EXTRA}, {"PLAY_DEFAULT", SA1_EMOTE_PLAY_DEFAULT}, {"PLAY_ONCE", SA1_EMOTE_PLAY_ONCE},
        {"PLAY_LOOP", SA1_EMOTE_PLAY_LOOP}, {"MAX_ITEMS", SA1_EMOTE_MAX_ITEMS}, {"FORM_NORMAL", SA1_EMOTE_FORM_NORMAL},
        {"FORM_SUPER", SA1_EMOTE_FORM_SUPER}, {"CLASS_STAND", SA1_EMOTE_CLASS_STAND}, {"CLASS_IDLE", SA1_EMOTE_CLASS_IDLE},
        {"CLASS_POSE", SA1_EMOTE_CLASS_POSE}, {"CLASS_MOVE", SA1_EMOTE_CLASS_MOVE}, {"CLASS_AIR", SA1_EMOTE_CLASS_AIR},
        {"CLASS_BRAKE", SA1_EMOTE_CLASS_BRAKE}, {"CLASS_BALL", SA1_EMOTE_CLASS_BALL},
        {"CLASS_ATTACK", SA1_EMOTE_CLASS_ATTACK}, {"CLASS_CARRY", SA1_EMOTE_CLASS_CARRY},
        {"CLASS_SETPIECE", SA1_EMOTE_CLASS_SETPIECE}, {"CLASS_HURT", SA1_EMOTE_CLASS_HURT},
        {"CLASS_FISH", SA1_EMOTE_CLASS_FISH}, {"CLASS_SWIM", SA1_EMOTE_CLASS_SWIM}, {"CLASS_BOARD", SA1_EMOTE_CLASS_BOARD},
        {"CLASS_SUPER", SA1_EMOTE_CLASS_SUPER}, {"F_NEEDS_PROP", SA1_EMOTE_F_NEEDS_PROP}, {"F_HOLD", SA1_EMOTE_F_HOLD},
        {"F_SUPER_ONLY", SA1_EMOTE_F_SUPER_ONLY}, {"F_BOARD", SA1_EMOTE_F_BOARD},
        {"F_OTHER_OBJECT", SA1_EMOTE_F_OTHER_OBJECT}, {"F_EXTRA", SA1_EMOTE_F_EXTRA},
#if defined(SA1_API_EMOTE_HOLD)
        {"HOLD", SA1_EMOTE_HOLD}, {"STATE_HOLDING", SA1_EMOTE_STATE_HOLDING},
        {"SPEED_MIN", 1.0 / 64.0}, {"SPEED_MAX", 16.0},       // 0.9.4e: libsa1's item check (src/sa1_emote.c)
#endif
#if defined(SA1_API_EMOTE_EVENT)
        {"SOURCE_EVENT", SA1_EMOTE_EVENT}, {"EVENT", SA1_EMOTE_EVENT}, {"CLASS_EVENT", SA1_EMOTE_CLASS_EVENT},
        {"F_EVENT", SA1_EMOTE_F_EVENT}, {"F_ROOT_MOVES", SA1_EMOTE_F_ROOT_MOVES}, {"F_LIFTED", SA1_EMOTE_F_LIFTED},
        {"F_RESTS_ON", SA1_EMOTE_F_RESTS_ON}, {"COPT_LIFT", SA1_COPT_EMOTE_LIFT},
#endif
#if defined(SA1_API_EMOTE_LINES)
        {"LINES_ENGLISH", SA1_LINES_ENGLISH}, {"LINES_FRENCH", SA1_LINES_FRENCH}, {"LINES_SPANISH", SA1_LINES_SPANISH},
        {"LINES_GERMAN", SA1_LINES_GERMAN}, {"LINE_NONE", SA1_LINE_NONE}, {"LINE_AS_STARTS", SA1_LINE_AS_STARTS},
        {"LINE_NEXT", SA1_LINE_NEXT}, {"LINE_BEFORE", SA1_LINE_BEFORE}, {"LINE_FIRST", SA1_LINE_FIRST},
        {"LINE_SHORT_MAX", 28.0},
#endif
    };
    std::string wrong;
    for (const auto &c : consts) {
        if (!k || K.tab->field(c.name).type != Type::Number || K.tab->field(c.name).num != c.v) {
            wrong += std::string(" ") + c.name;
        }
    }
#if defined(SA1_API_EMOTE_HOLD)
    CHECK((gsa1::emote_pass_flags() & SA1_EMOTE_HOLD) != 0 && (gsa1::kEmoteLoop & SA1_EMOTE_HOLD) == 0,
          "round 0.9.4b: Emote passes gsa1.EMOTE.HOLD (0x%X) through to libsa1", (unsigned)SA1_EMOTE_HOLD);
#endif
    CHECK(k && wrong.empty() && ((uint32_t)gsa1::kEmoteLoop & (SA1_EMOTE_CHAIN | gsa1::emote_pass_flags())) == 0,
          "gsa1.EMOTE: libsa1's numbers (%zu constants; LOOP 0x%X is G-SA1's own and no libsa1 flag)%s",
          sizeof consts / sizeof consts[0], (unsigned)gsa1::kEmoteLoop, wrong.empty() ? "" : (": wrong" + wrong).c_str());

    // the keys (src/core/emote.cpp)
    uint32_t src = 9, idx = 9;
    bool keys = gsa1::emote_parse_key("a75", src, idx) && src == SA1_EMOTE_ROW && idx == 75 &&
                gsa1::emote_parse_key("x3", src, idx) && src == SA1_EMOTE_EXTRA && idx == 3 &&
                gsa1::emote_parse_key("a0", src, idx) && idx == 0 && gsa1::emote_parse_key("a999", src, idx) &&
                !gsa1::emote_parse_key("a1000", src, idx) && !gsa1::emote_parse_key("a075", src, idx) &&
                !gsa1::emote_parse_key("b3", src, idx) && !gsa1::emote_parse_key("a", src, idx) &&
                !gsa1::emote_parse_key("a-1", src, idx) && !gsa1::emote_parse_key("a 3", src, idx) &&
                gsa1::emote_key(SA1_EMOTE_ROW, 75) == "a75" && gsa1::emote_key(SA1_EMOTE_EXTRA, 3) == "x3";
    // round 100-EV: "e<n>", a cutscene animation
    keys = keys && gsa1::emote_parse_key("e3", src, idx) && src == gsa1::kEmoteSourceEvent && idx == 3 &&
           gsa1::emote_key(gsa1::kEmoteSourceEvent, 3) == "e3" && !gsa1::emote_parse_key("e03", src, idx) &&
           std::string(gsa1::emote_class_name(15)) == "cutscene";
    CHECK(keys, "the keys: a<row> / x<extra> / e<n> parse and print (a0, a75, a999, x3, e3; not a1000, a075, b3, a, a-1, "
          "\"a 3\", e03); class 15 \"cutscene\"");

    // 1.0.0-beta2: the short form of a line (MADE-UP strings only: no line of the game's text in a test)
    {
        const std::string ell = "\xE2\x80\xA6";
        std::string s1 = gsa1_emote_short_line("A made up line that is far too long for the list");
        std::string s2 = gsa1_emote_short_line("Short made up line");
        std::string s3 = gsa1_emote_short_line("Two rows\nfor the test");
        std::string s4 = gsa1_emote_short_line("Abcdefghijklmnopqrstuvwxyzabcdefghij");
        std::string s5 = gsa1_emote_short_line("\xC3\xA9t\xC3\xA9 \xC3\xA0 la plage, une phrase invent\xC3\xA9" "e pour le test");
        std::string s6 = gsa1_emote_short_line("Exactly twenty-eight chars!!");
        bool word1 = s1.size() > ell.size() && s1.compare(s1.size() - ell.size(), ell.size(), ell) == 0 &&
                     s1.substr(0, s1.size() - ell.size()) == "A made up line that is far";
        bool ok = cps(s1) <= 28 && word1 && s2 == "Short made up line" && s3 == "Two rows for the test" &&
                  cps(s4) == 28 && s4 == std::string("Abcdefghijklmnopqrstuvwxyza") + ell && cps(s5) <= 28 &&
                  s5.compare(s5.size() - ell.size(), ell.size(), ell) == 0 && s5.find(' ' + ell) == std::string::npos &&
                  s6 == "Exactly twenty-eight chars!!" && gsa1_emote_short_line("") == "";
        CHECK(ok, "1.0.0-beta2: the short form (made-up lines): at most 28 characters (%zu, %zu, %zu), cut at a word end with "
              "an ellipsis, the rows joined by a space, a word longer than that cut inside it, accents one character each, a "
              "line of 28 or fewer unchanged", cps(s1), cps(s4), cps(s5));
    }

    // without the disc / a character
    std::vector<Val> l0 = L.call("EmoteList", {Val::number(0)});
    std::vector<Val> lb = L.call("EmoteList", {Val::number(9)});
    std::vector<Val> lf = L.call("EmoteList", {Val::number(0), Val::number(2)});
    std::vector<Val> u1 = L.call("Emote", {Val::number(77), Val::string("zz")});
    std::vector<Val> u2 = L.call("Emote", {Val::number(77), Val::number(3)});
    std::vector<Val> u3 = L.call("Emote", {Val::number(77), Val::string("a3")});
    std::vector<Val> u4 = L.call("Emote", {Val::number(77), Val::string("a3"), Val::number(0x8000)});
    std::vector<Val> s1 = L.call("EmoteStop", {Val::number(77)});
    std::vector<Val> s2 = L.call("EmoteStop", {Val::number(77), Val::number(5)});
    std::vector<Val> st = L.call("EmoteState", {Val::number(77)});
    CHECK(is_nil_msg(l0) && str_of(l0, 2) == "not_ready" && is_nil_msg(lb) && str_of(lb, 2) == "bad_argument" &&
              is_nil_msg(lf) && str_of(lf, 2) == "bad_argument" && is_nil_msg(u1) &&
              str_of(u1, 1).rfind("unknown", 0) == 0 && str_of(u1, 2) == "bad_argument" && is_nil_msg(u2) &&
              str_of(u2, 2) == "bad_argument" && is_nil_msg(u3) && str_of(u3, 2) == "not_found" && is_nil_msg(u4) &&
              str_of(u4, 2) == "bad_argument" && is_nil_msg(s1) && str_of(s1, 2) == "not_found" && is_nil_msg(s2) &&
              str_of(s2, 2) == "bad_argument" && st.size() == 1 && st[0].type == Type::Nil && L.st.empty(),
          "without the disc: EmoteList -> nil, \"%s\", not_ready; kind 9 / form 2 -> bad_argument; Emote(77, \"zz\") -> "
          "nil, \"%s\", bad_argument (the key first); Emote of no character -> not_found; a flag 0x8000 -> bad_argument; "
          "EmoteStop of no character -> not_found, how 5 -> bad_argument; EmoteState of no character -> nil",
          str_of(l0, 1).c_str(), str_of(u1, 1).c_str());
#if defined(SA1_API_EMOTE_EVENT)
    {
        std::vector<Val> e0 = L.call("EmoteEventLoad", {Val::number(0), Val::number(0)});
        std::vector<Val> e1 = L.call("EmoteEventReady", {Val::number(0), Val::number(0)});
        CHECK(is_nil_msg(e0) && str_of(e0, 2) == "not_ready" && is_nil_msg(e1) && str_of(e1, 2) == "not_ready" && L.st.empty(),
              "round 100-EV: without the disc EmoteEventLoad / EmoteEventReady -> nil, not_ready");
    }
#endif
#if defined(SA1_API_EMOTE_LINES)
    {
        // 1.0.0-beta2: the lines' functions without the disc, and their arguments (checked first)
        std::vector<Val> a1 = L.call("EmoteLinesLoad", {Val::number(3)});
        std::vector<Val> a2 = L.call("EmoteLines", {Val::number(3)});
        std::vector<Val> a3 = L.call("EmoteLine", {Val::number(3), Val::number(SA1_LINES_ENGLISH), Val::number(0)});
        std::vector<Val> a4 = L.call("EmoteLinesInfo", {Val::number(3)});
        std::vector<Val> b1 = L.call("EmoteLinesLoad", {Val::string("EV0003")});
        std::vector<Val> b2 = L.call("EmoteLines", {Val::number(0)});
        std::vector<Val> b3 = L.call("EmoteLine", {Val::number(3), Val::number(0), Val::number(0)});
        std::vector<Val> b4 = L.call("EmoteLine", {Val::number(3), Val::number(5), Val::number(0)});
        std::vector<Val> b5 = L.call("EmoteLine", {Val::number(3), Val::number(1), Val::number(-1)});
        bool nr = true, ba = true;
        for (const auto *r : {&a1, &a2, &a3, &a4}) nr = nr && is_nil_msg(*r) && str_of(*r, 2) == "not_ready";
        for (const auto *r : {&b1, &b2, &b3, &b4, &b5}) ba = ba && is_nil_msg(*r) && str_of(*r, 2) == "bad_argument";
        CHECK(nr && ba && L.st.empty(), "1.0.0-beta2: without the disc EmoteLinesLoad / EmoteLines / EmoteLine / EmoteLinesInfo "
              "-> nil, not_ready; event \"EV0003\" or 0, language 0 (Japanese) or 5, line -1 -> bad_argument");
    }
#endif

    // round 0.9.4e: the play rate, checked before the character (bad: "bad_argument"; good: on to "not_found")
    {
        auto em = [&](Val speed, bool nil_flags) {
            return L.call("Emote", {Val::number(77), Val::string("a3"), nil_flags ? Val() : Val::number(0), speed});
        };
        std::vector<Val> b1 = em(Val::number(32), false), b2 = em(Val::number(1.0 / 128.0), false),
                         b3 = em(Val::number(-1), false), b4 = em(Val::string("2"), false);
        std::vector<Val> g1 = em(Val::number(2), false), g2 = em(Val::number(0.5), true), g3 = em(Val::number(0), false),
                         g4 = em(Val(), false), g5 = em(Val::number(16), false), g6 = em(Val::number(1.0 / 64.0), false);
        bool bad = true, good = true;
        for (const auto *r : {&b1, &b2, &b3, &b4}) bad = bad && is_nil_msg(*r) && str_of(*r, 2) == "bad_argument";
        for (const auto *r : {&g1, &g2, &g3, &g4, &g5, &g6}) good = good && is_nil_msg(*r) && str_of(*r, 2) == "not_found";
        CHECK(bad && good && L.st.empty() && str_of(b1, 1).find("speed") != std::string::npos,
              "round 0.9.4e: Emote's speed 32, 1/128, -1, \"2\" -> bad_argument (\"%s\"); 2, 0.5 (flags nil), 0, nil, 16, "
              "1/64 pass on to the character check (not_found)", str_of(b1, 1).c_str());
    }

    if (gdi.empty()) {
        std::printf("  info  no --gdi / SA1_TEST_GDI: the catalogue checks need the disc\n");
        gmod13_close(&state);
        std::printf("\n%d checks, %d failed\n", g_checks, g_fail);
        return g_fail ? 1 : 0;
    }
    gsa1::make_dirs(fake_appdata);
    gsa1::Config cfg;
    cfg.disc = gdi;
    std::string err;
    CHECK(gsa1::save_config(cfg, err), "config written to the scratch APPDATA (%s)", err.c_str());
    L.call("Init", {});
    std::string ist = "loading";
    for (int polls = 0; ist == "loading" && polls < 30000; polls++) {
        std::this_thread::sleep_for(std::chrono::milliseconds(1));
        ist = str_of(L.call("InitPoll", {}), 0);
    }
    CHECK(ist == "ready", "the disc: %s", ist.c_str());

    // the catalogues of the 8 entries, no world
    // round 100-EV: the normal lists of the six end with their cutscene animations (+80, +65, +35, +88, +31, +35; Knuckles 35 since r1-fix-ev)
#if defined(SA1_API_EMOTE_EVENT)
    const size_t ev[6] = {80, 65, 35, 88, 31, 35};
#else
    const size_t ev[6] = {0, 0, 0, 0, 0, 0};
#endif
    struct Entry { const char *name; int kind; int form; size_t want; } entries[] = {
        {"sonic", 0, 0, 107 + ev[0]}, {"tails", 2, 0, 140 + ev[1]}, {"knuckles", 3, 0, 122 + ev[2]}, {"amy", 5, 0, 105 + ev[3]},
        {"gamma", 6, 0, 89 + ev[4]}, {"big", 7, 0, 96 + ev[5]}, {"supersonic", 8, 0, 92}, {"supersonic_general", 0, 1, 119},
    };
    std::string sizes, problems;
    for (const Entry &e : entries) {
        std::vector<Val> r = L.call("EmoteList", {Val::number(e.kind), Val::number(e.form)});
        if (r.size() != 1 || r[0].type != Type::Table) {
            problems += gsa1::format(" %s: no list (%s)", e.name, str_of(r, 1).c_str());
            continue;
        }
        Val t = r[0];
        size_t n = (size_t)t.tab->field("n").num;
        sizes += gsa1::format("%s%s %zu", sizes.empty() ? "" : ", ", e.name, n);
        if (n != e.want) problems += gsa1::format(" %s: %zu entries (libsa1 reported %zu)", e.name, n, e.want);
        for (size_t i = 1; i <= n; i++) {
            Val row = t.tab->at((double)i);
            if (row.type != Type::Table) {
                problems += gsa1::format(" %s %zu: no table", e.name, i);
                break;
            }
            std::string key = row.tab->field("key").str, name = row.tab->field("name").str;
            uint32_t s = 0, x = 0;
            bool parses = gsa1::emote_parse_key(key, s, x) && s == (uint32_t)row.tab->field("source").num &&
                          x == (uint32_t)row.tab->field("index").num;
            std::string play = row.tab->field("play").str;
            double dup = row.tab->field("dup").num;
            if (name.empty() || !parses || (play != "loop" && play != "once" && play != "hold") ||
                dup < 0 || dup >= (double)i || row.tab->field("group").str.empty()) {
                problems += gsa1::format(" %s %s (%s, %s, dup %g)", e.name, key.c_str(), name.c_str(), play.c_str(), dup);
                break;
            }
        }
    }
    CHECK(problems.empty() && L.st.empty(), "EmoteList without a world for the 8 entries (%s): names, keys that parse back to "
          "(source, index), play loop / once / hold, dup an earlier entry or 0%s", sizes.c_str(), problems.c_str());
    std::vector<Val> kn = L.call("EmoteList", {Val::number(3)});
    int panch = 0;
    std::string pk;
    if (kn.size() == 1 && kn[0].type == Type::Table) {
        for (int i = 1; i <= (int)kn[0].tab->field("n").num; i++) {
            Val row = kn[0].tab->at(i);
            if (row.tab->field("name").str == "k_panch0") {
                panch++;
                pk += " " + row.tab->field("key").str + (row.tab->field("dup").num > 0 ? "(dup)" : "");
            }
        }
    }
    std::vector<Val> eg = L.call("EmoteList", {Val::number(1)});
    std::vector<Val> tk = L.call("EmoteList", {Val::number(4)});
    // 1.0.0-beta2 (step E, emotes_ev.md 16.2.3 / 16.6 E1): Dr. Eggman's and Tikal's lists, counted by source, and libsa1's own count beside them
    int egc[3] = {0, 0, 0}, tkc[3] = {0, 0, 0};
    for (int pass = 0; pass < 2; pass++) {
        std::vector<Val> &lv = pass == 0 ? eg : tk;
        int *cc = pass == 0 ? egc : tkc;
        if (lv.size() == 1 && lv[0].type == Type::Table) {
            for (int i = 1; i <= (int)lv[0].tab->field("n").num; i++) {
                int src = (int)lv[0].tab->at(i).tab->field("source").num;
                if (src >= 0 && src <= 2) cc[src]++;
            }
        }
    }
    double egn = eg.size() == 1 && eg[0].type == Type::Table ? eg[0].tab->field("n").num : -1;
    double tkn = tk.size() == 1 && tk[0].type == Type::Table ? tk[0].tab->field("n").num : -1;
    gsa1::Session *se5 = gsa1::mod::session();
    uint32_t lib_eg = se5 ? sa1_emote_count(se5->ctx(), 1, SA1_EMOTE_FORM_NORMAL) : 9999u;
    uint32_t lib_tk = se5 ? sa1_emote_count(se5->ctx(), 4, SA1_EMOTE_FORM_NORMAL) : 9999u;
    // (libsa1 0.7 sets SA1EM_EGGTIK_BUILT 1 once L7 passed - lane b2-p1, b2-p1-lib.done: both lists empty again would be a libsa1 whose gate closed)
    bool closed = egn == 0 && tkn == 0;
    if (closed) {
        std::printf("  info  step E: libsa1 lists none of Dr. Eggman's and Tikal's animations (its gate, L7, is closed in this build): the wheel "
                    "keeps them off and its page says why - libsa1 0.7 opened it, so this fails\n");
    }
    CHECK(panch == 1 && pk == " a54" && egn >= 0 && tkn >= 0 && (double)lib_eg == egn && (double)lib_tk == tkn &&
              egc[0] == 24 && egc[1] == 3 && egc[2] == 20 && tkc[0] == 9 && tkc[1] == 0 && tkc[2] == 36,
          "Knuckles' k_panch0 is row 54 alone (%s): row 39 is his level clear pose, k_kimepose0 (round 0.9.9a); step E: Dr. Eggman %g "
          "entries (%d rows, %d extras, %d cutscene; E1: 24, 3, 20), Tikal %g (%d, %d, %d; 9, 0, 36), libsa1's own counts %u / %u%s", pk.c_str(),
          egn, egc[0], egc[1], egc[2], tkn, tkc[0], tkc[1], tkc[2], lib_eg, lib_tk, closed ? " (both empty: the gate is closed)" : "");

#if defined(SA1_API_EMOTE_EVENT)
    // round 100-EV: the cutscene animations' rows, the load on the loader thread
    double ev_idx = -1, ev_play = -1;
    {
        std::vector<Val> sl = L.call("EmoteList", {Val::number(0)});
        Val row;
        bool fields = false;
        if (sl.size() == 1 && sl[0].type == Type::Table) {
            for (int i = 1; i <= (int)sl[0].tab->field("n").num; i++) {
                Val r2 = sl[0].tab->at(i);
                if (r2.tab->field("name").str == "ev0003_2") row = r2;
                if (ev_play < 0 && r2.tab->field("name").str == "ev0001_1") ev_play = r2.tab->field("index").num;
            }
        }
        if (row.type == Type::Table) {
            Val cast = row.tab->field("cast"), evs = row.tab->field("events");
            bool sonic = false, tails = false;
            for (int i = 1; cast.type == Type::Table && i <= 9; i++) {
                sonic = sonic || cast.tab->at(i).str == "sonic";
                tails = tails || cast.tab->at(i).str == "tails";
            }
            ev_idx = row.tab->field("index").num;
            fields = row.tab->field("source").num == SA1_EMOTE_EVENT && row.tab->field("key").str == gsa1::format("e%d", (int)ev_idx) &&
                     row.tab->field("event").num == 3 && row.tab->field("event_order").num == 2 && sonic && tails &&
                     std::fabs(row.tab->field("pace").num - 0.7) < 1e-5 && std::fabs(row.tab->field("lift").num - 1.682) < 0.005 &&
                     evs.type == Type::Table && evs.tab->at(1).num == 3 && row.tab->field("group").str == "cutscene" &&
                     row.tab->field("notes").str.find("lifted onto the floor") != std::string::npos &&
                     row.tab->field("play").str == "loop";
        }
        std::vector<Val> r0 = L.call("EmoteEventReady", {Val::number(0), Val::number(ev_idx)});
        std::vector<Val> ld = L.call("EmoteEventLoad", {Val::number(0), Val::number(ev_idx)});
        bool ready = false;
        auto t0 = std::chrono::steady_clock::now();
        while (!ready && std::chrono::steady_clock::now() - t0 < std::chrono::seconds(5)) {
            std::this_thread::sleep_for(std::chrono::milliseconds(2));
            std::vector<Val> rr = L.call("EmoteEventReady", {Val::number(0), Val::number(ev_idx)});
            ready = rr.size() == 1 && rr[0].type == Type::Bool && rr[0].b;
        }
        double ms = std::chrono::duration<double, std::milli>(std::chrono::steady_clock::now() - t0).count();
        // (1.0.0-beta2, step E: Dr. Eggman's own cutscene animations load - his e0 queues; one past his last is not offered)
        std::vector<Val> egload = L.call("EmoteEventLoad", {Val::number(1), Val::number(0)});
        std::vector<Val> bad = L.call("EmoteEventLoad", {Val::number(1), Val::number(egc[2])});
        CHECK(fields && r0.size() == 1 && r0[0].type == Type::Bool && !r0[0].b && ld.size() == 1 && ld[0].b && ready &&
                  egload.size() == 1 && egload[0].type == Type::Bool && egload[0].b && is_nil_msg(bad) && str_of(bad, 2) == "bad_argument" &&
                  L.st.empty(),
              "round 100-EV: Sonic's ev0003_2 (e%g): event 3, #2, cast sonic + tails, pace 0.7, lift 1.682, notes \"lifted onto "
              "the floor\"; EmoteEventReady false, EmoteEventLoad true, ready after %.0f ms on the loader thread; Eggman's e0 -> true "
              "(step E), his e%d (one past his last) -> bad_argument", ev_idx, ms, egc[2]);
    }
#endif
#if defined(SA1_API_EMOTE_LINES)
    bool lines_real = false;
    {
        // 1.0.0-beta2: the cutscenes' lines with the disc (nothing of a line is printed: lengths and numbers only)
        std::vector<Val> inf = L.call("EmoteLinesInfo", {Val::number(3)});
        if (is_nil_msg(inf) && str_of(inf, 2) == "unsupported") {
            std::printf("  info  this libsa1's cutscene lines are its stub (\"%s\"): the lines' disc checks wait for its real code "
                        "(tests/feat_emotelines_binding_test.cpp is the strict real path)\n", str_of(inf, 1).c_str());
            CHECK(L.st.empty(), "1.0.0-beta2: the stub's answer is a plain refusal (unsupported)");
        } else {
            lines_real = true;
            int lm1 = -9, hw1 = -9, lm2 = -9, hw2 = -9;
            std::vector<Val> sl = L.call("EmoteList", {Val::number(0)});
            if (sl.size() == 1 && sl[0].type == Type::Table) {
                for (int i = 1; i <= (int)sl[0].tab->field("n").num; i++) {
                    Val r2 = sl[0].tab->at(i);
                    if (r2.tab->field("name").str == "ev0003_2") {
                        lm2 = (int)r2.tab->field("line").num;
                        hw2 = (int)r2.tab->field("line_how").num;
                    }
                    if (r2.tab->field("name").str == "ev0003_1") {
                        lm1 = (int)r2.tab->field("line").num;
                        hw1 = (int)r2.tab->field("line_how").num;
                    }
                }
            }
            std::vector<Val> before = L.call("EmoteLines", {Val::number(3)});
            std::vector<Val> ld = L.call("EmoteLinesLoad", {Val::number(3)});
            int count = -1;
            auto t0 = std::chrono::steady_clock::now();
            while (count < 0 && std::chrono::steady_clock::now() - t0 < std::chrono::seconds(5)) {
                std::this_thread::sleep_for(std::chrono::milliseconds(2));
                std::vector<Val> c = L.call("EmoteLines", {Val::number(3)});
                if (c.size() == 1 && c[0].type == Type::Number) count = (int)c[0].num;
            }
            double ms = std::chrono::duration<double, std::milli>(std::chrono::steady_clock::now() - t0).count();
            std::vector<Val> l0 = L.call("EmoteLine", {Val::number(3), Val::number(SA1_LINES_ENGLISH), Val::number(0)});
            std::vector<Val> lx = L.call("EmoteLine", {Val::number(3), Val::number(SA1_LINES_ENGLISH), Val::number(count)});
            std::vector<Val> i3 = L.call("EmoteLinesInfo", {Val::number(3)});
            bool infoOK = i3.size() == 1 && i3[0].type == Type::Table && i3[0].tab->field("status").str == "loaded" &&
                          (int)i3[0].tab->field("lines").num == count && i3[0].tab->field("bytes").num > 0;
            size_t full = l0.size() == 2 ? l0[0].str.size() : 0, shortc = l0.size() == 2 ? cps(l0[1].str) : 99;
            CHECK(lm2 == 0 && hw2 == (int)SA1_LINE_NEXT && lm1 == 4 && hw1 == (int)SA1_LINE_AS_STARTS && is_nil_msg(before) &&
                      str_of(before, 2) == "not_loaded" && ld.size() == 1 && ld[0].b && count > 0 && full > 0 && shortc <= 28 &&
                      is_nil_msg(lx) && str_of(lx, 2) == "bad_argument" && infoOK && L.st.empty(),
                  "1.0.0-beta2: EmoteList's ev0003_2 is EV0003's line %d (how %d, \"said next\") and ev0003_1 its line %d (how %d, "
                  "\"said as it starts\"); EmoteLines(3) before -> not_loaded; EmoteLinesLoad -> true; %d lines after %.0f ms on the "
                  "lines' loader; line 0: %zu bytes, its short form %zu characters; line %d -> bad_argument; EmoteLinesInfo loaded",
                  lm2, hw2, lm1, hw1, count, ms, full, shortc, count);
        }
    }
#endif
    std::string map;
    if (!gsa1::read_small_file(bsp, 512u << 20, map, err) || map.empty()) {
        std::printf("  info  no gm_construct (%s): the play checks are skipped\n", bsp.c_str());
        gmod13_close(&state);
        std::printf("\n%d checks, %d failed\n", g_checks, g_fail);
        return g_fail ? 1 : 0;
    }
    std::vector<Val> wl = L.call("WorldLoadData", {Val::string(map), Val::string("gm_construct")});
    CHECK(wl.size() == 2 && wl[0].b, "WorldLoadData(gm_construct)");
    const Val pos = Val::vector(704, 132, -139);
    std::vector<Val> r = L.call("Create", {Val::number(0), pos, Val::number(180)});
    double id = num_of(r, 0);
    pairs_of(L, id, 20, 0.0);                  // he lands and stands
    std::vector<Val> p1 = L.call("Emote", {Val::number(id), Val::string("a3")});
    pairs_of(L, id, 2, 0.0);
    std::vector<Val> st1 = L.call("EmoteState", {Val::number(id)});
    std::vector<Val> p2 = L.call("Emote", {Val::number(id), Val::string("a130")});
    std::vector<Val> sp = L.call("EmoteStop", {Val::number(id), Val::number(SA1_EMOTE_STOP_NOW)});
    pairs_of(L, id, 2, 0.0);
    std::vector<Val> st2 = L.call("EmoteState", {Val::number(id)});
    CHECK(id > 0 && p1.size() == 1 && p1[0].b && st1.size() == 4 && num_of(st1, 0) == SA1_EMOTE_STATE_PLAYING &&
              str_of(st1, 1) == "a3" && num_of(st1, 2) >= 0 && is_nil_msg(p2) && str_of(p2, 2) == "bad_argument" &&
              str_of(p2, 1).find("not available for Sonic") != std::string::npos && sp.size() == 1 && sp[0].b &&
              st2.size() == 4 && num_of(st2, 0) == SA1_EMOTE_STATE_NONE && st2[1].type == Type::Nil,
          "a standing Sonic: Emote(a3) -> true, EmoteState %g \"%s\" item %g frame %g after two pairs; Emote(a130) -> nil, "
          "\"%s\", %s; EmoteStop(STOP_NOW) -> the state none after two pairs", num_of(st1, 0), str_of(st1, 1).c_str(),
          num_of(st1, 2), num_of(st1, 3), str_of(p2, 1).c_str(), str_of(p2, 2).c_str());
#if defined(SA1_API_EMOTE_HOLD)
    // round 0.9.4b: HOLD (the wheel's "Hold the last pose", default on for once animations)
    auto state_of = [&](std::vector<Val> &out) {
        out = L.call("EmoteState", {Val::number(id)});
        return num_of(out, 0);
    };
    auto until_state = [&](double want, int max_pairs, std::vector<Val> &out) {
        for (int p = 1; p <= max_pairs; p++) {
            pairs_of(L, id, 1, 0.0);
            if (state_of(out) == want) return p;
        }
        return -1;
    };
    pairs_of(L, id, 30, 0.0);
    std::vector<Val> hs, hs2, hs3;
    std::vector<Val> h1 = L.call("Emote", {Val::number(id), Val::string("a75"), Val::number(SA1_EMOTE_HOLD)});
    int held_at = until_state(SA1_EMOTE_STATE_HOLDING, 150, hs);
    pairs_of(L, id, 60, 0.0);
    double held_state = state_of(hs2);
    CHECK(h1.size() == 1 && h1[0].b && held_at > 0 && str_of(hs, 1) == "a75" && std::fabs(num_of(hs, 3) - 64.0) < 0.01 &&
              held_state == SA1_EMOTE_STATE_HOLDING && str_of(hs2, 1) == "a75" && std::fabs(num_of(hs2, 3) - 64.0) < 0.01,
          "Emote(a75, HOLD): EmoteState HOLDING after %d pairs, key \"%s\", frame %g (s_kimepose0's last); 60 pairs later "
          "still %g \"%s\" frame %g", held_at, str_of(hs, 1).c_str(), num_of(hs, 3), held_state, str_of(hs2, 1).c_str(),
          num_of(hs2, 3));
    pairs_of(L, id, 1, 1.0);
    double moved = state_of(hs3);
    pairs_of(L, id, 60, 0.0);
    CHECK(moved == SA1_EMOTE_STATE_NONE, "the stick ends the held pose at once (state %g)", moved);
    // held again: another animation replaces the pose
    std::vector<Val> h2 = L.call("Emote", {Val::number(id), Val::string("a75"), Val::number(SA1_EMOTE_HOLD)});
    int held2 = until_state(SA1_EMOTE_STATE_HOLDING, 150, hs);
    std::vector<Val> r3 = L.call("Emote", {Val::number(id), Val::string("a3")});
    pairs_of(L, id, 2, 0.0);
    double s3 = state_of(hs3);
    std::string k3 = str_of(hs3, 1);
    L.call("EmoteStop", {Val::number(id), Val::number(SA1_EMOTE_STOP_NOW)});
    pairs_of(L, id, 4, 0.0);
    CHECK(h2.size() == 1 && h2[0].b && held2 > 0 && r3.size() == 1 && r3[0].b && s3 == SA1_EMOTE_STATE_PLAYING && k3 == "a3",
          "held again (after %d pairs), Emote(a3) replaces the pose: %g \"%s\"", held2, s3, k3.c_str());
    // held again: STOP_BLEND blends back to standing (the wheel's slot chosen again)
    std::vector<Val> h3 = L.call("Emote", {Val::number(id), Val::string("a75"), Val::number(SA1_EMOTE_HOLD)});
    int held3 = until_state(SA1_EMOTE_STATE_HOLDING, 150, hs);
    std::vector<Val> sb = L.call("EmoteStop", {Val::number(id), Val::number(SA1_EMOTE_STOP_BLEND)});
    bool left = false;
    int ended = -1;
    for (int p = 1; p <= 120 && ended < 0; p++) {
        pairs_of(L, id, 1, 0.0);
        double x = state_of(hs3);
        if (x == SA1_EMOTE_STATE_PLAYING || x == SA1_EMOTE_STATE_ENDING) left = true;
        if (x == SA1_EMOTE_STATE_NONE) ended = p;
    }
    CHECK(h3.size() == 1 && h3[0].b && held3 > 0 && sb.size() == 1 && sb[0].b && ended > 0,
          "held again (after %d pairs), EmoteStop(STOP_BLEND) blends back to standing: %s, none after %d pairs", held3,
          left ? "PLAYING / ENDING first" : "straight to none", ended);
    // without HOLD (0.9.4a): a75 ends by itself and is never HOLDING
    pairs_of(L, id, 10, 0.0);
    std::vector<Val> h4 = L.call("Emote", {Val::number(id), Val::string("a75")});
    bool holding = false;
    int done_at = -1;
    for (int p = 1; p <= 200 && done_at < 0; p++) {
        pairs_of(L, id, 1, 0.0);
        double x = state_of(hs3);
        holding = holding || x == SA1_EMOTE_STATE_HOLDING;
        if (p > 2 && x == SA1_EMOTE_STATE_NONE) done_at = p;
    }
    CHECK(h4.size() == 1 && h4[0].b && !holding && done_at > 0,
          "without HOLD a75 ends by itself after %d pairs, never HOLDING", done_at);
#endif
    // round 0.9.4e: the play rate. a3 (s_wait3, once) from standing at speed 1, 2, 0.5, 0 (= 1) and nil: the queue head's
    // frame (EmoteState) per pair over the same window of pairs (after the start; the item and its key unchanged in it)
    const int kFromPair = 4, kToPair = 10;
    struct Run {
        double speed;
        bool given;
        std::vector<double> frames;
        bool ok;
        std::string why;
        double rate;
    };
    std::vector<Run> runs = {{1.0, true, {}, true, "", 0.0}, {2.0, true, {}, true, "", 0.0}, {0.5, true, {}, true, "", 0.0},
                             {0.0, true, {}, true, "", 0.0}, {1.0, false, {}, true, "", 0.0}};
    for (Run &run : runs) {
        L.call("EmoteStop", {Val::number(id), Val::number(SA1_EMOTE_STOP_NOW)});
        pairs_of(L, id, 30, 0.0);
        std::vector<Val> a = {Val::number(id), Val::string("a3"), Val::number(0)};
        if (run.given) a.push_back(Val::number(run.speed));
        std::vector<Val> pr = L.call("Emote", a);
        if (pr.size() != 1 || !pr[0].b) {
            run.ok = false;
            run.why = "Emote: " + str_of(pr, 1);
            continue;
        }
        for (int p = 1; p <= kToPair; p++) {
            pairs_of(L, id, 1, 0.0);
            std::vector<Val> sv = L.call("EmoteState", {Val::number(id)});
            run.frames.push_back(num_of(sv, 3));
            if (p >= kFromPair && (num_of(sv, 0) != SA1_EMOTE_STATE_PLAYING || str_of(sv, 1) != "a3" || num_of(sv, 2) != 0)) {
                run.ok = false;
                run.why = gsa1::format("pair %d: state %g key %s item %g", p, num_of(sv, 0), str_of(sv, 1).c_str(),
                                       num_of(sv, 2));
            }
        }
        if (run.frames.size() == (size_t)kToPair) {
            run.rate = (run.frames[kToPair - 1] - run.frames[kFromPair - 1]) / (double)(kToPair - kFromPair);
        }
    }
    for (const Run &r : runs) {
        std::string t;
        for (double f : r.frames) t += gsa1::format("%s%g", t.empty() ? "" : " ", f);
        std::printf("  info  a3 at speed %g%s: %g frames per pair (frames %s)%s%s\n", r.speed, r.given ? "" : " (nil)",
                    r.rate, t.c_str(), r.ok ? "" : " - ", r.why.c_str());
    }
    double base = runs[0].rate;
    bool all_ok = runs[0].ok && runs[1].ok && runs[2].ok && runs[3].ok && runs[4].ok && base > 0.0;
    double r2 = base > 0.0 ? runs[1].rate / base : 0.0, r05 = base > 0.0 ? runs[2].rate / base : 0.0;
    CHECK(all_ok && std::fabs(r2 - 2.0) <= 0.10 && std::fabs(r05 - 0.5) <= 0.025 && runs[3].frames == runs[0].frames &&
              runs[4].frames == runs[0].frames,
          "round 0.9.4e: a3 at speed 2 plays its motion at %.3f x the frame rate of speed 1 (%g frames per pair), at 0.5 "
          "%.3f x; speed 0 and nil give speed 1's frames exactly", r2, base, r05);
#if defined(SA1_API_EMOTE_HOLD)
    // the play rate with HOLD: a75 (s_kimepose0) at speed 2 holds its last frame like speed 1, in about half the pairs
    auto held_after = [&](double speed, std::vector<Val> &out) {
        L.call("EmoteStop", {Val::number(id), Val::number(SA1_EMOTE_STOP_NOW)});
        pairs_of(L, id, 30, 0.0);
        std::vector<Val> hr = L.call("Emote", {Val::number(id), Val::string("a75"), Val::number(SA1_EMOTE_HOLD),
                                               Val::number(speed)});
        if (hr.size() != 1 || !hr[0].b) return -2;
        for (int p = 1; p <= 300; p++) {
            pairs_of(L, id, 1, 0.0);
            out = L.call("EmoteState", {Val::number(id)});
            if (num_of(out, 0) == SA1_EMOTE_STATE_HOLDING) return p;
        }
        return -1;
    };
    std::vector<Val> hv1, hv2;
    int hp1 = held_after(1.0, hv1), hp2 = held_after(2.0, hv2);
    double hratio = hp1 > 0 && hp2 > 0 ? (double)hp2 / (double)hp1 : 0.0;
    L.call("EmoteStop", {Val::number(id), Val::number(SA1_EMOTE_STOP_NOW)});
    CHECK(hp1 > 0 && hp2 > 0 && std::fabs(num_of(hv1, 3) - 64.0) < 0.01 && std::fabs(num_of(hv2, 3) - 64.0) < 0.01 &&
              hratio > 0.4 && hratio < 0.62,
          "round 0.9.4e: Emote(a75, HOLD, speed 2) holds frame %g after %d pairs (speed 1: frame %g after %d; x%.2f)",
          num_of(hv2, 3), hp2, num_of(hv1, 3), hp1, hratio);
#endif
#if defined(SA1_API_EMOTE_EVENT)
    {
        // round 100-EV: Emote of a cutscene animation not loaded yet -> not_loaded (the module queued it), then it plays
        L.call("EmoteStop", {Val::number(id), Val::number(SA1_EMOTE_STOP_NOW)});
        pairs_of(L, id, 20, 0.0);
        std::string key = gsa1::format("e%d", (int)ev_play);
        std::vector<Val> n1 = L.call("Emote", {Val::number(id), Val::string(key)});
        bool ready = false;
        for (int i = 0; i < 2500 && !ready; i++) {
            std::this_thread::sleep_for(std::chrono::milliseconds(2));
            std::vector<Val> rr = L.call("EmoteEventReady", {Val::number(0), Val::number(ev_play)});
            ready = rr.size() == 1 && rr[0].type == Type::Bool && rr[0].b;
        }
        std::vector<Val> n2 = L.call("Emote", {Val::number(id), Val::string(key)});
        pairs_of(L, id, 3, 0.0);
        std::vector<Val> s3 = L.call("EmoteState", {Val::number(id)});
        CHECK(ev_play >= 0 && is_nil_msg(n1) && str_of(n1, 2) == "not_loaded" &&
                  str_of(n1, 1).find("not loaded yet") != std::string::npos && ready && n2.size() == 1 && n2[0].b &&
                  num_of(s3, 0) == SA1_EMOTE_STATE_PLAYING,
              "round 100-EV: Emote(%s) before the load -> nil, \"%s\", %s; loaded by the module's loader; then true, "
              "PLAYING (%g)", key.c_str(), str_of(n1, 1).c_str(), str_of(n1, 2).c_str(), num_of(s3, 0));
        L.call("EmoteStop", {Val::number(id), Val::number(SA1_EMOTE_STOP_NOW)});
    }
#endif
    L.call("Destroy", {Val::number(id)});
    CHECK(L.st.empty(), "the mock stack is empty after every call");
#if defined(SA1_API_EMOTE_EVENT)
    {
        // round 100-EV (review RX.6): loads queued, then gsa1.Shutdown: it returns with none waiting or running
        gsa1::EmoteEventPool &pool = gsa1_emote_event_pool();
        uint64_t d0 = pool.done(), x0 = pool.dropped(), q0 = pool.queued();
        int queued = 0;
        for (int i = 0; i < 88; i++) {
            std::vector<Val> q = L.call("EmoteEventLoad", {Val::number(5), Val::number(i)});
            queued += q.size() == 1 && q[0].b;
        }
#if defined(SA1_API_EMOTE_LINES)
        // 1.0.0-beta2: the lines' loader too: every cutscene number 1 .. 0x115 asked for, then gsa1.Shutdown
        uint64_t lq0 = gsa1_emote_lines_queued(), lf0 = gsa1_emote_lines_finished();
        int lasked = 0;
        if (lines_real) {
            for (int ev = 1; ev <= 0x115; ev++) {
                std::vector<Val> q = L.call("EmoteLinesLoad", {Val::number(ev)});
                lasked += q.size() == 1 && q[0].type == Type::Bool && q[0].b;
            }
        }
#endif
        L.call("Shutdown", {});
#if defined(SA1_API_EMOTE_LINES)
        if (lines_real) {
            uint64_t lput = gsa1_emote_lines_queued() - lq0, lset = gsa1_emote_lines_finished() - lf0;
            CHECK(lasked > 0 && gsa1_emote_lines_waiting() == 0 && lset == lput,
                  "1.0.0-beta2: %d cutscenes' lines asked for (%llu taken by the lines' loader), then gsa1.Shutdown: none "
                  "waiting afterwards, every one settled (%llu)", lasked, (unsigned long long)lput, (unsigned long long)lset);
        }
#endif
        uint64_t settled = (pool.done() - d0) + (pool.dropped() - x0), put = pool.queued() - q0;
        // r1-fix-ev (the verifier's finding: "settled >= 1 && <= 88" was looser than the claim): every load the pool took is
        // done or dropped by the time gsa1.Shutdown returns, none waiting; a call for an entry already loaded (its cutscene
        // read by an earlier load) answers true without a job, so the pool takes between 1 and 88
        CHECK(queued == 88 && pool.waiting() == 0 && put >= 1 && put <= 88 && settled == put,
              "round 100-EV: 88 of Amy's loads asked for, %llu taken by the pool, then gsa1.Shutdown: none waiting afterwards, "
              "every one settled (%llu done, %llu dropped)", (unsigned long long)put,
              (unsigned long long)(pool.done() - d0), (unsigned long long)(pool.dropped() - x0));
    }
#endif
    gmod13_close(&state);
    std::printf("\n%d checks, %d failed\n", g_checks, g_fail);
    return g_fail ? 1 : 0;
#endif
}
