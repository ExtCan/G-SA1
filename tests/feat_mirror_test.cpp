// feat_mirror_test: the mirror fix's core test (1.0.0-beta1b, sadc/build/research/mirror; the owner, beta 1a2: Mecha Sonic's chest "looks like it
// should be mirrored instead of repeated"). Linked like core_test (the core objects and libsa1, no module, no Lua, no disc needed).
//
//   feat_mirror_test [--gdi GAME.gdi]
//
// THE ROOT CAUSE (READ): libsa1 passes the Ninja attribute word through (libsa1.h SA1_MAT_CLAMP_U / _V clamp, SA1_MAT_FLIP_U / _V mirrored repeat,
// neither repeat), and draw_wrap read only the clamp bits: every FLIP material was drawn as a plain repeat. THE FIX: an axis with FLIP and no CLAMP gets
// WRAP_FLIP_U 0x20 / WRAP_FLIP_V 0x40 (CLAMP wins on one axis, flycast's rule); cl_textures.lua paints such a render target twice the texture's size
// along that axis (the texture, then its mirror image) and prepare_view halves the batch's UVs on that axis. This test builds characters' render state
// by hand (Character::r_draws / r_t*) and runs the module core's own Session::rebatch and Session::prepare_view on it:
//   T1 every combination of CLAMP_U / CLAMP_V / FLIP_U / FLIP_V (and point filtering) gives the per-axis wrap; every combination without an
//      uncovered FLIP gives the wrap (and the key) the module gave before the fix, byte for byte;
//   T2 a FLIP material and a plain one of the same texture land in separate batches (opaque and blended), keys "...34.0" and "...2.0";
//   T3 sprites, material-0 polygons and untextured draws never flip;
//   T4 prepare_view halves the UVs of a mirrored axis exactly (u * 0.5f bit for bit), leaves every other batch's UVs bit for bit as libsa1 gave them,
//      never halves twice (prepare_view again), and halves the sphere map's UVs of a mirrored batch into the texture's own half;
//   T5 CLAMP and FLIP on one axis: drawn clamped; UVs inside 0..1 write nothing; UVs outside write ONE session-log line per character
//      ("a material sets both clamp and mirror on U and its UVs leave 0..1: drawn clamped"), never again for that character (the scan stops).
#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <string>
#include <vector>

#include "session.hpp"
#include "util.hpp"

static int g_fail = 0, g_checks = 0;
#define CHECK(cond, ...)                      \
    do {                                      \
        g_checks++;                           \
        std::printf((cond) ? "  ok    " : "  FAIL  "); \
        if (!(cond)) g_fail++;                \
        std::printf(__VA_ARGS__);             \
        std::printf("\n");                    \
    } while (0)

using gsa1::Character;
using gsa1::RenderBatch;

namespace {

const uint32_t BILINEAR = 1u << 13;   // SA1_MAT_FILTER 1
const uint32_t USE_TEXTURE = 0x00000100u;

// a triangle draw of n triangles appended to c's arrays; u / v per triangle corner from fu / fv (t, k)
template <class FU, class FV>
void add_tris(Character &c, int32_t archive, int32_t texture, uint32_t material, uint32_t flags, uint32_t n, FU fu, FV fv,
              uint8_t blend_src = SA1_BLEND_ONE, uint8_t blend_dst = SA1_BLEND_ZERO, uint8_t alpha = 255)
{
    sa1_draw d;
    std::memset(&d, 0, sizeof d);
    d.prim = SA1_PRIM_TRIANGLES;
    d.first = c.r_triangles;
    d.count = n;
    d.archive = archive;
    d.texture = texture;
    d.material = material;
    d.flags = flags;
    d.blend_src = blend_src;
    d.blend_dst = blend_dst;
    d.source = SA1_SOURCE_CHARACTER;
    d.order = (uint32_t)c.r_draws.size();
    for (uint32_t t = 0; t < n; t++) {
        uint32_t g = c.r_triangles + t;
        for (int k = 0; k < 3; k++) {
            float p[3] = {(float)g + 0.25f * (float)k, 2.0f * (float)k - 1.0f, 0.5f * (float)g};
            float nr[3] = {0.0f, (k == 1) ? 1.0f : 0.0f, (k == 1) ? 0.0f : 1.0f};
            for (int j = 0; j < 3; j++) {
                c.r_tpos.push_back(p[j]);
                c.r_tnrm.push_back(nr[j]);
            }
            c.r_tuv.push_back(fu(t, k));
            c.r_tuv.push_back(fv(t, k));
            uint8_t col[4] = {200, 150, 100, alpha};
            for (int j = 0; j < 4; j++) {
                c.r_tcol.push_back(col[j]);
            }
        }
    }
    c.r_triangles += n;
    c.r_draws.push_back(d);
}

Character fresh(int32_t kind = SA1_CHAR_SONIC)
{
    Character c;
    c.kind = kind;
    c.num_archives = 8;
    return c;
}

// the wrap the module gave before the fix (clamp bits and the point filter only)
uint32_t old_wrap(uint32_t m)
{
    uint32_t w = 0;
    if (m & SA1_MAT_CLAMP_U) w |= gsa1::WRAP_CLAMP_U;
    if (m & SA1_MAT_CLAMP_V) w |= gsa1::WRAP_CLAMP_V;
    if (m != 0 && SA1_MAT_FILTER(m) == 0) w |= gsa1::WRAP_POINT;
    return w;
}

const RenderBatch *batch_of(const Character &c, int32_t tex, uint32_t wrap)
{
    for (uint32_t b = 0; b < c.batch_count; b++) {
        if (c.batches[b].texture == tex && c.batches[b].wrap == wrap) return &c.batches[b];
    }
    return nullptr;
}

bool same_bits(float a, float b) { return std::memcmp(&a, &b, sizeof a) == 0; }

int count_lines(const std::vector<std::string> &log, const char *needle)
{
    int n = 0;
    for (const std::string &l : log) {
        if (l.find(needle) != std::string::npos) n++;
    }
    return n;
}

void prepare(gsa1::Session &s, Character &c)
{
    const float eye[3] = {100.0f, 0.0f, 0.0f}, right[3] = {0.0f, 1.0f, 0.0f}, up[3] = {0.0f, 0.0f, 1.0f};
    gsa1::ViewOptions o;
    s.prepare_view(c, eye, right, up, o);
}

}  // namespace

int main(int argc, char **argv)
{
    std::string gdi;
    if (const char *e = std::getenv("SA1_TEST_GDI")) gdi = e;
    for (int i = 1; i + 1 < argc; i++) {
        if (std::string(argv[i]) == "--gdi") gdi = argv[++i];
    }
    std::printf("G-SA1 feat_mirror_test (the core; no disc needed%s)\n", gdi.empty() ? "" : ", the disc is not used");
    gsa1::Session s;
    CHECK(gsa1::WRAP_FLIP_U == 0x20u && gsa1::WRAP_FLIP_V == 0x40u && (gsa1::WRAP_FLIP_U & (gsa1::WRAP_CLAMP_U | gsa1::WRAP_CLAMP_V | gsa1::WRAP_POINT |
          gsa1::WRAP_MASK | gsa1::WRAP_GOLD)) == 0 && ((gsa1::WRAP_FLIP_U | gsa1::WRAP_FLIP_V) & ~0xFFu) == 0,
          "WRAP_FLIP_U 0x20, WRAP_FLIP_V 0x40: apart from the clamp, point, mask and gold bits, inside the low byte the lit-alpha state packs");

    // ---- T1: every combination, one texture each ----------------------------------------------------------------------------------------------
    {
        Character c = fresh();
        uint32_t mats[17];
        for (uint32_t i = 0; i < 16; i++) {
            uint32_t m = USE_TEXTURE | BILINEAR;
            if (i & 1) m |= SA1_MAT_CLAMP_U;
            if (i & 2) m |= SA1_MAT_CLAMP_V;
            if (i & 4) m |= SA1_MAT_FLIP_U;
            if (i & 8) m |= SA1_MAT_FLIP_V;
            mats[i] = m;
            add_tris(c, 0, (int32_t)i, m, 0, 2, [](uint32_t, int k) { return 0.5f * (float)k; }, [](uint32_t, int k) { return 0.25f * (float)k; });
        }
        mats[16] = USE_TEXTURE | SA1_MAT_FLIP_U;   // point filtering (filter 0) and a mirrored U: 0x24
        add_tris(c, 0, 16, mats[16], 0, 1, [](uint32_t, int k) { return (float)k; }, [](uint32_t, int) { return 0.0f; });
        s.rebatch(c);
        CHECK(c.batch_count == 17, "17 draws of 17 textures: 17 batches (%u)", c.batch_count);
        int right = 0, unchanged = 0, unchanged_want = 0, keys_old = 0;
        std::string bad;
        for (uint32_t i = 0; i < 17; i++) {
            uint32_t m = mats[i];
            uint32_t want = 0;
            if (m & SA1_MAT_CLAMP_U) want |= gsa1::WRAP_CLAMP_U;
            else if (m & SA1_MAT_FLIP_U) want |= gsa1::WRAP_FLIP_U;
            if (m & SA1_MAT_CLAMP_V) want |= gsa1::WRAP_CLAMP_V;
            else if (m & SA1_MAT_FLIP_V) want |= gsa1::WRAP_FLIP_V;
            if (SA1_MAT_FILTER(m) == 0) want |= gsa1::WRAP_POINT;
            const RenderBatch *b = nullptr;
            for (uint32_t k = 0; k < c.batch_count; k++) {
                if (c.batches[k].texture == (int32_t)i) b = &c.batches[k];
            }
            if (b && b->wrap == want) right++;
            else bad += gsa1::format(" %u:%X->%u(want %u)", i, m, b ? b->wrap : 999u, want);
            bool uncovered = ((m & SA1_MAT_FLIP_U) && !(m & SA1_MAT_CLAMP_U)) || ((m & SA1_MAT_FLIP_V) && !(m & SA1_MAT_CLAMP_V));
            if (!uncovered) {
                unchanged_want++;
                if (b && b->wrap == old_wrap(m)) unchanged++;
                std::string old_key = gsa1::format("%d.%d.%X.%u.%u.%u.%u", 0, (int)i, 0u, 1u, 0u, old_wrap(m), 0u);
                if (b && b->key == old_key) keys_old++;
            }
        }
        CHECK(right == 17, "T1 the per-axis rule (CLAMP clamps, FLIP without CLAMP mirrors, CLAMP wins on one axis, point filter kept): %d of 17%s", right,
              bad.c_str());
        CHECK(unchanged == unchanged_want && keys_old == unchanged_want && unchanged_want == 9,
              "T1 the %d combinations without an uncovered FLIP give the wrap and the key the module gave before the fix: %d wraps, %d keys", unchanged_want,
              unchanged, keys_old);
        const RenderBatch *chest = batch_of(c, 6, 0x22u);   // (texture 6 = FLIP_U + CLAMP_V: Mecha Sonic's chest's material 942CA400)
        CHECK(chest && chest->key == "0.6.0.1.0.34.0", "T1 FLIP_U + CLAMP_V (the chest's 942CA400): wrap 34, key \"%s\"", chest ? chest->key.c_str() : "none");
    }

    // ---- T2: a FLIP material and a plain one of the same texture: separate batches ---------------------------------------------------------------
    {
        Character c = fresh();
        const uint32_t flipclamp = USE_TEXTURE | BILINEAR | SA1_MAT_FLIP_U | SA1_MAT_CLAMP_V, clamp = USE_TEXTURE | BILINEAR | SA1_MAT_CLAMP_V;
        auto u = [](uint32_t, int k) { return 0.9f * (float)k; };
        auto v = [](uint32_t, int k) { return 0.3f * (float)k; };
        add_tris(c, 1, 18, flipclamp, 0, 3, u, v);
        add_tris(c, 1, 18, clamp, 0, 2, u, v);
        add_tris(c, 1, 18, flipclamp, 0, 1, u, v);
        add_tris(c, 1, 18, flipclamp, SA1_DRAW_BLEND, 2, u, v, SA1_BLEND_SRC_ALPHA, SA1_BLEND_INV_SRC_ALPHA);
        add_tris(c, 1, 18, clamp, SA1_DRAW_BLEND, 2, u, v, SA1_BLEND_SRC_ALPHA, SA1_BLEND_INV_SRC_ALPHA);
        s.rebatch(c);
        int opq34 = 0, opq2 = 0, bl34 = 0, bl2 = 0;
        uint32_t tris34 = 0;
        std::string keys;
        for (uint32_t b = 0; b < c.batch_count; b++) {
            const RenderBatch &rb = c.batches[b];
            keys += " " + rb.key;
            if (rb.pass == 0 && rb.wrap == 34u) { opq34++; tris34 = rb.triangles; }
            if (rb.pass == 0 && rb.wrap == 2u) opq2++;
            if (rb.pass == 1 && rb.wrap == 34u) bl34++;
            if (rb.pass == 1 && rb.wrap == 2u) bl2++;
        }
        CHECK(c.batch_count == 4 && opq34 == 1 && tris34 == 4 && opq2 == 1 && bl34 == 1 && bl2 == 1,
              "T2 the same texture with FLIP_U + CLAMP_V and with CLAMP_V alone: opaque 34 (4 triangles: both of its draws) and 2, blended 34 and 2 -%s",
              keys.c_str());
    }

    // ---- T3: sprites, material-0 polygons and untextured draws never flip --------------------------------------------------------------------
    {
        Character c = fresh();
        sa1_sprite sp;
        std::memset(&sp, 0, sizeof sp);
        sp.rect[0] = -1.0f; sp.rect[1] = -1.0f; sp.rect[2] = 1.0f; sp.rect[3] = 1.0f;
        sp.uv[2] = 1.0f; sp.uv[3] = 1.0f;
        sp.color[0] = sp.color[1] = sp.color[2] = sp.color[3] = 255;
        c.r_sprites.push_back(sp);
        sa1_draw d;
        std::memset(&d, 0, sizeof d);
        d.prim = SA1_PRIM_SPRITES;
        d.count = 1;
        d.archive = 1;
        d.texture = 3;
        d.material = SA1_MAT_FLIP_U | SA1_MAT_FLIP_V | BILINEAR;   // (libsa1 gives sprites material 0; the bits must not matter)
        d.source = SA1_SOURCE_SPRITE;
        d.flags = SA1_DRAW_BLEND;
        d.blend_src = SA1_BLEND_SRC_ALPHA;
        d.blend_dst = SA1_BLEND_INV_SRC_ALPHA;
        c.r_draws.push_back(d);
        add_tris(c, 1, 4, 0, 0, 1, [](uint32_t, int k) { return 0.5f * (float)k; }, [](uint32_t, int) { return 0.5f; });
        c.r_draws.back().source = SA1_SOURCE_POLYGON;   // a material-0 polygon inside 0..1: clamped as a sprite
        add_tris(c, 1, 5, 0, 0, 1, [](uint32_t, int k) { return 1.5f * (float)k; }, [](uint32_t, int) { return 0.5f; });
        c.r_draws.back().source = SA1_SOURCE_POLYGON;   // ... outside 0..1: repeat (0)
        add_tris(c, -1, -1, USE_TEXTURE | SA1_MAT_FLIP_U | BILINEAR, 0, 1, [](uint32_t, int k) { return 2.0f * (float)k; }, [](uint32_t, int) { return 0.0f; });
        s.rebatch(c);
        const RenderBatch *bs = batch_of(c, 3, 3u), *bp = batch_of(c, 4, 3u), *bq = batch_of(c, 5, 0u), *bu = batch_of(c, -1, 0u);
        CHECK(bs && bp && bq && bu && c.batch_count == 4, "T3 a sprite with flip bits: wrap 3; a material-0 polygon: 3 inside 0..1, 0 outside; an untextured draw "
              "with FLIP_U: 0 (%u batches)", c.batch_count);
    }

    // ---- T4: the UVs -------------------------------------------------------------------------------------------------------------------------
    {
        Character c = fresh();
        auto u = [](uint32_t t, int k) { return 0.01f + 0.6531f * (float)k + 0.1f * (float)t; };   // up to about 1.98 (the chest's range)
        auto v = [](uint32_t t, int k) { return -0.9f + 0.47f * (float)k + 0.05f * (float)t; };
        add_tris(c, 2, 0, USE_TEXTURE | BILINEAR | SA1_MAT_FLIP_U | SA1_MAT_CLAMP_V, 0, 4, u, v);                  // 34
        add_tris(c, 2, 1, USE_TEXTURE | BILINEAR | SA1_MAT_FLIP_V | SA1_MAT_CLAMP_U, 0, 4, u, v);                  // 65
        add_tris(c, 2, 2, USE_TEXTURE | BILINEAR | SA1_MAT_FLIP_U | SA1_MAT_FLIP_V, 0, 4, u, v);                   // 96
        add_tris(c, 2, 3, USE_TEXTURE | BILINEAR | SA1_MAT_CLAMP_V, 0, 4, u, v);                                   // 2: unchanged
        add_tris(c, 2, 4, USE_TEXTURE | BILINEAR, 0, 4, u, v);                                                     // 0: unchanged
        add_tris(c, 2, 5, USE_TEXTURE | BILINEAR | SA1_MAT_FLIP_U | SA1_MAT_CLAMP_U | SA1_MAT_FLIP_V | SA1_MAT_CLAMP_V, 0, 4,
                 [](uint32_t, int k) { return 0.5f * (float)k; }, [](uint32_t, int k) { return 0.5f * (float)k; });   // 3: clamped both
        add_tris(c, 2, 6, USE_TEXTURE | BILINEAR | SA1_MAT_FLIP_U, SA1_DRAW_ENV_MAP, 4, u, v);                    // 32, sphere-mapped
        s.rebatch(c);
        prepare(s, c);
        static const int ccw_to_cw[3] = {0, 2, 1};
        struct Want { int tex; uint32_t wrap; float su, sv; };
        const Want wants[] = {{0, 34u, 0.5f, 1.0f}, {1, 65u, 1.0f, 0.5f}, {2, 96u, 0.5f, 0.5f}, {3, 2u, 1.0f, 1.0f}, {4, 0u, 1.0f, 1.0f}, {5, 3u, 1.0f, 1.0f}};
        for (const Want &w : wants) {
            const RenderBatch *b = batch_of(c, w.tex, w.wrap);
            int exact = 0, total = 0;
            if (b) {
                const sa1_draw &d = c.r_draws[b->draws[0]];
                for (uint32_t t = 0; t < d.count; t++) {
                    for (int k = 0; k < 3; k++) {
                        int corner = ccw_to_cw[k];
                        size_t vi = (size_t)t * 3u + (size_t)k;
                        float iu = c.r_tuv[(size_t)(d.first + t) * 6u + (size_t)corner * 2u];
                        float iv = c.r_tuv[(size_t)(d.first + t) * 6u + (size_t)corner * 2u + 1u];
                        total++;
                        if (same_bits(b->uv[vi * 2u], iu * w.su) && same_bits(b->uv[vi * 2u + 1u], iv * w.sv) &&
                            (w.su == 1.0f ? same_bits(b->uv[vi * 2u], iu) : true) && (w.sv == 1.0f ? same_bits(b->uv[vi * 2u + 1u], iv) : true) &&
                            same_bits(b->uv[vi * 2u] / w.su, iu) && same_bits(b->uv[vi * 2u + 1u] / w.sv, iv)) {
                            exact++;
                        }
                    }
                }
            }
            CHECK(b && total == 12 && exact == total, "T4 wrap %u: %d of %d UVs %s bit for bit (u x %.1f, v x %.1f; doubled back: libsa1's own)", w.wrap, exact,
                  total, (w.su == 1.0f && w.sv == 1.0f) ? "as libsa1 gave them," : "halved on the mirrored axis,", (double)w.su, (double)w.sv);
        }
        // prepare_view again (render_copy, far followers, EmitBatch's re-prepare): rebuilt from r_tuv, never halved twice
        std::vector<float> before = batch_of(c, 0, 34u)->uv;
        prepare(s, c);
        CHECK(batch_of(c, 0, 34u)->uv == before, "T4 prepare_view again: the halved UVs are the same (rebuilt from libsa1's, never halved twice)");
        const RenderBatch *env = batch_of(c, 6, 32u);
        float lo = 9.0f, hi = -9.0f;
        if (env) {
            for (size_t i = 0; i < env->uv.size(); i += 2) {
                lo = std::min(lo, env->uv[i]);
                hi = std::max(hi, env->uv[i]);
            }
        }
        CHECK(env && lo >= 0.0f && hi <= 0.5f, "T4 a sphere-mapped FLIP_U batch (wrap 32): its sphere-map u (0..1) halved into 0 .. 0.5, the texture's own half "
              "(%.3f .. %.3f)", (double)lo, (double)hi);
        // a mirrored batch's positions, normals and colours: libsa1's, bit for bit (only its UVs are scaled)
        const RenderBatch *m34 = batch_of(c, 0, 34u);
        int same = 0, all = 0;
        if (m34) {
            const sa1_draw &d = c.r_draws[m34->draws[0]];
            for (uint32_t t = 0; t < d.count; t++) {
                for (int k = 0; k < 3; k++) {
                    int corner = ccw_to_cw[k];
                    size_t vi = (size_t)t * 3u + (size_t)k, i3 = (size_t)(d.first + t) * 9u + (size_t)corner * 3u;
                    all++;
                    if (std::memcmp(&m34->pos[vi * 3u], &c.r_tpos[i3], 12) == 0 && std::memcmp(&m34->nrm[vi * 3u], &c.r_tnrm[i3], 12) == 0 &&
                        std::memcmp(&m34->col[vi * 4u], &c.r_tcol[(size_t)(d.first + t) * 12u + (size_t)corner * 4u], 4) == 0) {
                        same++;
                    }
                }
            }
        }
        CHECK(m34 && all == 12 && same == all, "T4 the mirrored batch's positions, normals and colours: %d of %d vertices as libsa1 gave them", same, all);
    }

    // ---- T5: CLAMP and FLIP on one axis -----------------------------------------------------------------------------------------------------
    {
        const char *needle_u = "a material sets both clamp and mirror on U and its UVs leave 0..1: drawn clamped";
        const char *needle_v = "a material sets both clamp and mirror on V and its UVs leave 0..1: drawn clamped";
        s.take_log();
        Character c = fresh();
        const uint32_t both_u = USE_TEXTURE | BILINEAR | SA1_MAT_FLIP_U | SA1_MAT_CLAMP_U | SA1_MAT_FLIP_V;   // 942F2400's kind: U clamped, V mirrored
        add_tris(c, 3, 0, both_u, 0, 2, [](uint32_t, int k) { return 0.5f * (float)k; }, [](uint32_t, int k) { return 0.9f * (float)k; });
        s.rebatch(c);
        std::vector<std::string> l1 = s.take_log();
        CHECK(batch_of(c, 0, 0x41u) && count_lines(l1, "clamp and mirror") == 0 && !c.mirror_clamp_logged,
              "T5 FLIP_U + CLAMP_U + FLIP_V with u inside 0..1: wrap 65 (U clamped, V mirrored), no log line (%zu lines)", l1.size());
        add_tris(c, 3, 1, both_u, 0, 2, [](uint32_t, int k) { return 0.75f * (float)k; }, [](uint32_t, int) { return 0.5f; });   // u up to 1.5
        s.rebatch(c);
        std::vector<std::string> l2 = s.take_log();
        std::string line = l2.empty() ? std::string() : l2.back();
        CHECK(count_lines(l2, needle_u) == 1 && c.mirror_clamp_logged &&
              line.find("(character kind 0, texture 1 of archive 3, material 00072100, u 0.000 .. 1.500); reported once per character") != std::string::npos,
              "T5 u up to 1.5 on the clamped and mirrored axis: drawn clamped (%s), one line: \"%s\"", batch_of(c, 1, 0x41u) ? "65" : "?", line.c_str());
        s.rebatch(c);
        s.rebatch(c);
        CHECK(count_lines(s.take_log(), "clamp and mirror") == 0, "T5 the next batches of that character: no second line (the scan stops)");
        Character c2 = fresh(SA1_CHAR_TAILS);
        add_tris(c2, 3, 2, USE_TEXTURE | BILINEAR | SA1_MAT_FLIP_V | SA1_MAT_CLAMP_V, 0, 1, [](uint32_t, int) { return 0.5f; },
                 [](uint32_t, int k) { return -0.5f * (float)k; });
        s.rebatch(c2);
        std::vector<std::string> l3 = s.take_log();
        CHECK(count_lines(l3, needle_v) == 1 && batch_of(c2, 2, 2u), "T5 another character, V clamped and mirrored, v down to -1: its own line, on V, drawn "
              "clamped (wrap 2): \"%s\"", l3.empty() ? "" : l3.back().c_str());
    }

    std::printf("\n%d checks, %d failed\n", g_checks, g_fail);
    return g_fail ? 1 : 0;
}
