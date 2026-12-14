// feat_cast_test: the feature "cast"'s core test (1.0.0-beta2, lane b2-p2-module: sadc docs/research/gsa1_100_photo.md 4.5, 4.12, 8.2). Linked like
// core_test (the core objects and libsa1, no module, no Lua). Builds characters' render state by hand (Character::r_draws / r_t*: triangles, an
// environment-mapped batch, sprites, lines) and runs the module core's own Session::rebatch and Session::prepare_view on it:
//   X1 IDENTITY WHEN UNSET (S-GOLD on the module side): every triangle vertex written is the definition of the untransformed drawing, position
//      (float)(p - origin) and libsa1's normal bit for bit, absolute and camera-relative; a transform set and cleared again (and an exact identity,
//      which clears) gives every batch's positions, normals, UVs and colours byte for byte what they were before it was ever set;
//   X2 the transform's math: triangles p' = root + scale x turn(yaw) x (p - root) + offset (within 1e-3 of a double computation), normals turned
//      (unit, z kept), the sphere map's UVs from the turned normal, a sprite's anchor moved and its quad scaled, a line's ends moved, the filler at
//      the moved root; camera-relative too;
//   X3 the box of what it wrote (Character::xform_vertices / _lo / _hi) equals the written vertices' own min / max, absolute;
//   X4 refusals: scale 0.2, 4.1, NaN, an offset of 1e6, an unknown id: false and nothing changes; the transform's generation counts sets and clears;
//      the module's self-check line once a session;
//   X5 THE SILENT SWITCH (Session::admit_sound through take_event, the event tap): a silent character's one-shot sound and its voice stay out of the
//      mixer and are counted; a stop and a jingle pass; its events still reach Lua (poll_events); off: everything passes; another character is
//      untouched; a voiceless skin's rule unchanged;
//   X6 with the disc (--gdi): the sound banks open; libsa1's own cues tell a lasting sound: a KEEP cue (the game's 8C094330 call) is kept, a looping
//      tone is kept, a one-shot tone is dropped (the tones are found on the disc at run time: numbers only).
#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <limits>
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

const uint32_t USE_TEXTURE = 0x00000100u;

void add_draw(Character &c, uint32_t prim, uint32_t first, uint32_t count, int32_t archive, int32_t texture, uint32_t flags,
              uint8_t bs = SA1_BLEND_ONE, uint8_t bd = SA1_BLEND_ZERO)
{
    sa1_draw d;
    std::memset(&d, 0, sizeof d);
    d.prim = prim;
    d.first = first;
    d.count = count;
    d.archive = archive;
    d.texture = texture;
    d.material = prim == SA1_PRIM_TRIANGLES && archive >= 0 ? (USE_TEXTURE | (1u << 13)) : 0u;
    d.flags = flags;
    d.blend_src = bs;
    d.blend_dst = bd;
    d.source = SA1_SOURCE_CHARACTER;
    d.order = (uint32_t)c.r_draws.size();
    c.r_draws.push_back(d);
}

// n triangles about (cx, cy, cz), with normals that are not axis-aligned
void add_tris(Character &c, uint32_t n, int32_t archive, int32_t tex, uint32_t flags, float cx, float cy, float cz, uint8_t bs = SA1_BLEND_ONE,
              uint8_t bd = SA1_BLEND_ZERO)
{
    uint32_t first = c.r_triangles;
    for (uint32_t t = 0; t < n; t++) {
        for (int k = 0; k < 3; k++) {
            float g = (float)(first + t);
            float p[3] = {cx + 3.25f * (float)k - 1.5f + 0.125f * g, cy + 1.75f * (float)((k * 2) % 3) - 2.0f, cz + 0.5f * g + 7.0f * (float)k};
            float nr[3] = {0.48f, -0.6f + 0.1f * (float)k, 0.64f};
            float l = std::sqrt(nr[0] * nr[0] + nr[1] * nr[1] + nr[2] * nr[2]);
            for (int j = 0; j < 3; j++) {
                c.r_tpos.push_back(p[j]);
                c.r_tnrm.push_back(nr[j] / l);
            }
            c.r_tuv.push_back(0.25f * (float)k + 0.01f * g);
            c.r_tuv.push_back(0.5f - 0.125f * (float)k);
            uint8_t col[4] = {(uint8_t)(200 - k), 150, (uint8_t)(100 + k), 255};
            for (int j = 0; j < 4; j++) c.r_tcol.push_back(col[j]);
        }
    }
    c.r_triangles += n;
    add_draw(c, SA1_PRIM_TRIANGLES, first, n, archive, tex, flags, bs, bd);
}

// a character as a render leaves it: 9 textured triangles, 4 sphere-mapped ones, an untextured blended draw, 3 sprites, 2 line segments
void fill(Character &c, const float root[3])
{
    c.r_triangles = 0;
    c.r_draws.clear();
    c.r_tpos.clear();
    c.r_tnrm.clear();
    c.r_tuv.clear();
    c.r_tcol.clear();
    c.r_sprites.clear();
    c.r_lines.clear();
    c.kind = SA1_CHAR_SONIC;
    c.num_archives = 8;
    std::memcpy(c.r_pos, root, sizeof c.r_pos);
    c.r_yaw = 0.3f;
    c.rendered = true;
    add_tris(c, 9, 0, 3, 0, root[0] + 4.0f, root[1] - 3.0f, root[2] + 10.0f);
    add_tris(c, 4, 0, 5, SA1_DRAW_ENV_MAP, root[0] - 6.0f, root[1] + 2.0f, root[2] + 20.0f);
    add_tris(c, 3, -1, -1, SA1_DRAW_BLEND | SA1_DRAW_NO_TEXTURE, root[0], root[1], root[2] + 30.0f, SA1_BLEND_SRC_ALPHA, SA1_BLEND_INV_SRC_ALPHA);
    for (int s = 0; s < 3; s++) {
        sa1_sprite sp;
        std::memset(&sp, 0, sizeof sp);
        sp.position[0] = root[0] + 10.0f * (float)s;
        sp.position[1] = root[1] - 5.0f;
        sp.position[2] = root[2] + 15.0f + (float)s;
        sp.rect[0] = -4.0f - (float)s;
        sp.rect[1] = -3.0f;
        sp.rect[2] = 5.0f;
        sp.rect[3] = 2.5f + (float)s;
        sp.angle = 0.2f * (float)s;
        sp.uv[0] = 0.0f;
        sp.uv[1] = 0.0f;
        sp.uv[2] = 1.0f;
        sp.uv[3] = 1.0f;
        sp.color[0] = sp.color[1] = sp.color[2] = sp.color[3] = 255;
        c.r_sprites.push_back(sp);
    }
    add_draw(c, SA1_PRIM_SPRITES, 0, 3, 1, 2, SA1_DRAW_BLEND | SA1_DRAW_EFFECT, SA1_BLEND_SRC_ALPHA, SA1_BLEND_ONE);
    for (int s = 0; s < 4; s++) {
        sa1_line_vertex lv;
        std::memset(&lv, 0, sizeof lv);
        lv.position[0] = root[0] + 2.0f * (float)s;
        lv.position[1] = root[1] + 8.0f;
        lv.position[2] = root[2] + 5.0f * (float)s;
        lv.color[0] = 255;
        lv.color[3] = 200;
        c.r_lines.push_back(lv);
    }
    add_draw(c, SA1_PRIM_LINES, 0, 2, -1, -1, SA1_DRAW_BLEND | SA1_DRAW_NO_TEXTURE | SA1_DRAW_EFFECT, SA1_BLEND_SRC_ALPHA, SA1_BLEND_ONE);
}

struct Snap {
    std::vector<std::vector<float>> pos, nrm, uv;
    std::vector<std::vector<uint8_t>> col;
};

Snap snap(const Character &c)
{
    Snap s;
    for (uint32_t b = 0; b < c.batch_count; b++) {
        s.pos.push_back(c.batches[b].pos);
        s.nrm.push_back(c.batches[b].nrm);
        s.uv.push_back(c.batches[b].uv);
        s.col.push_back(c.batches[b].col);
    }
    return s;
}

bool same(const Snap &a, const Snap &b)
{
    if (a.pos.size() != b.pos.size()) return false;
    for (size_t i = 0; i < a.pos.size(); i++) {
        if (a.pos[i].size() != b.pos[i].size() || a.nrm[i].size() != b.nrm[i].size() || a.uv[i].size() != b.uv[i].size() ||
            a.col[i].size() != b.col[i].size())
            return false;
        if (!a.pos[i].empty() && std::memcmp(a.pos[i].data(), b.pos[i].data(), a.pos[i].size() * 4u) != 0) return false;
        if (!a.nrm[i].empty() && std::memcmp(a.nrm[i].data(), b.nrm[i].data(), a.nrm[i].size() * 4u) != 0) return false;
        if (!a.uv[i].empty() && std::memcmp(a.uv[i].data(), b.uv[i].data(), a.uv[i].size() * 4u) != 0) return false;
        if (a.col[i] != b.col[i]) return false;
    }
    return true;
}

const float kEye[3] = {300.0f, -120.0f, 80.0f}, kRight[3] = {0.3713907f, 0.9284767f, 0.0f}, kUp[3] = {0.0f, 0.0f, 1.0f};

void prepare(gsa1::Session &s, Character &c, bool relative, const float origin[3] = nullptr)
{
    gsa1::ViewOptions o;
    o.relative = relative;
    if (relative && origin) std::memcpy(o.origin, origin, sizeof o.origin);
    s.prepare_view(c, kEye, kRight, kUp, o);
}

// the batch holding the draws of primitive kind p (the first such)
const RenderBatch *batch_prim(const Character &c, uint32_t prim_bit)
{
    for (uint32_t b = 0; b < c.batch_count; b++) {
        if (c.batches[b].prims & (1u << prim_bit)) return &c.batches[b];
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

// the event tap: what went to the mixer
struct Tap {
    int seen = 0, mixed = 0;
    bool last_mixed = false;
};
void tap_fn(void *user, const sa1_event &e, bool mixed)
{
    (void)e;
    Tap *t = (Tap *)user;
    t->seen++;
    t->mixed += mixed ? 1 : 0;
    t->last_mixed = mixed;
}

sa1_event ev(int32_t id, uint32_t type, uint32_t tone, uint32_t arg = 0)
{
    sa1_event e;
    std::memset(&e, 0, sizeof e);
    e.character = (sa1_character_id)id;
    e.type = type;
    e.id = tone;
    e.bank = 3;
    e.arg = arg;
    return e;
}

}  // namespace

int main(int argc, char **argv)
{
    std::string gdi;
    if (const char *e = std::getenv("SA1_TEST_GDI")) gdi = e;
    for (int i = 1; i + 1 < argc; i++) {
        if (std::string(argv[i]) == "--gdi") gdi = argv[++i];
    }
    std::printf("G-SA1 feat_cast_test (the core; X6 with the disc%s)\n", gdi.empty() ? ": none given" : "");
    gsa1::Session s;
    const float root[3] = {1234.5f, -876.25f, 64.0f};

    // ---- X1: identity when unset -------------------------------------------------------------------------------------------------------------------
    Character *c = s.test_add_character(7, SA1_CHAR_SONIC);
    fill(*c, root);
    s.rebatch(*c);
    CHECK(c->batch_count >= 4 && !c->xform_on, "X1 the made render: %u batches (triangles, sphere map, untextured blend, sprites, lines), no transform",
          c->batch_count);
    const float org[3] = {1200.0f, -900.0f, 50.0f};
    prepare(s, *c, false);
    Snap abs0 = snap(*c);
    // the definition of the untransformed drawing, triangle by triangle (the opaque textured batch: draws of SA1_PRIM_TRIANGLES)
    int def_ok = 0, def_n = 0;
    for (uint32_t b = 0; b < c->batch_count; b++) {
        const RenderBatch &rb = c->batches[b];
        if (rb.prims != (1u << SA1_PRIM_TRIANGLES)) continue;
        size_t v = 0;
        for (uint32_t di : rb.draws) {
            const sa1_draw &d = c->r_draws[di];
            for (uint32_t t = d.first; t < d.first + d.count; t++) {
                static const int ccw_to_cw[3] = {0, 2, 1};
                for (int k = 0; k < 3; k++, v++) {
                    size_t i3 = (size_t)t * 9u + (size_t)ccw_to_cw[k] * 3u;
                    bool ok = true;
                    for (int j = 0; j < 3; j++) {
                        ok = ok && same_bits(rb.pos[v * 3u + (size_t)j], (float)((double)c->r_tpos[i3 + (size_t)j] - 0.0)) &&
                             same_bits(rb.nrm[v * 3u + (size_t)j], c->r_tnrm[i3 + (size_t)j]);
                    }
                    def_n++;
                    def_ok += ok ? 1 : 0;
                }
            }
        }
    }
    CHECK(def_n > 0 && def_ok == def_n, "X1 unset: every triangle vertex is libsa1's position and normal bit for bit (%d of %d)", def_ok, def_n);
    prepare(s, *c, true, org);
    Snap rel0 = snap(*c);
    int rdef_ok = 0, rdef_n = 0;
    {
        const RenderBatch *rb = batch_prim(*c, SA1_PRIM_TRIANGLES);
        if (rb) {
            const sa1_draw &d = c->r_draws[rb->draws[0]];
            for (int k = 0; k < 3; k++) {
                static const int ccw_to_cw[3] = {0, 2, 1};
                size_t i3 = (size_t)d.first * 9u + (size_t)ccw_to_cw[k] * 3u;
                for (int j = 0; j < 3; j++) {
                    rdef_n++;
                    rdef_ok += same_bits(rb->pos[(size_t)k * 3u + (size_t)j], (float)((double)c->r_tpos[i3 + (size_t)j] - (double)org[j])) ? 1 : 0;
                }
            }
        }
    }
    CHECK(rdef_n == 9 && rdef_ok == rdef_n, "X1 unset, camera-relative: the first triangle is (float)(p - origin) in double, bit for bit (%d of %d)", rdef_ok,
          rdef_n);
    CHECK(c->xform_vertices == 0 && !c->xform_bounds, "X1 unset: no transformed vertices, no box (vertices %u)", c->xform_vertices);

    // ---- X2: the transform's math ------------------------------------------------------------------------------------------------------------------
    const float off[3] = {100.0f, -50.0f, 25.0f};
    const double yaw_deg = 90.0, scale = 2.0;
    // (CHECK evaluates its condition twice: every call with an effect is made before it)
    bool set1 = s.set_draw_transform(7, off, (float)(yaw_deg * 3.14159265358979323846 / 180.0), (float)scale);
    CHECK(set1 && c->xform_on && c->xform_gen == 1,
          "X2 set_draw_transform(7, (100, -50, 25), 90 degrees, x2): set, generation %u", c->xform_gen);
    prepare(s, *c, false);
    double yr = (double)c->xform_yaw, cs = std::cos(yr), sn = std::sin(yr);
    auto expect = [&](const float *p, double out[3], const double O[3]) {
        double q0 = (double)p[0] - root[0], q1 = (double)p[1] - root[1], q2 = (double)p[2] - root[2];
        out[0] = root[0] + scale * (cs * q0 - sn * q1) + off[0] - O[0];
        out[1] = root[1] + scale * (sn * q0 + cs * q1) + off[1] - O[1];
        out[2] = root[2] + scale * q2 + off[2] - O[2];
    };
    const double Oz[3] = {0.0, 0.0, 0.0}, Oo[3] = {org[0], org[1], org[2]};
    int tri_ok = 0, tri_n = 0, nrm_ok = 0;
    double worst = 0.0;
    for (uint32_t b = 0; b < c->batch_count; b++) {
        const RenderBatch &rb = c->batches[b];
        if (rb.prims != (1u << SA1_PRIM_TRIANGLES)) continue;
        size_t v = 0;
        for (uint32_t di : rb.draws) {
            const sa1_draw &d = c->r_draws[di];
            for (uint32_t t = d.first; t < d.first + d.count; t++) {
                static const int ccw_to_cw[3] = {0, 2, 1};
                for (int k = 0; k < 3; k++, v++) {
                    size_t i3 = (size_t)t * 9u + (size_t)ccw_to_cw[k] * 3u;
                    double e[3];
                    expect(&c->r_tpos[i3], e, Oz);
                    double err = 0.0;
                    for (int j = 0; j < 3; j++) err = std::max(err, std::fabs((double)rb.pos[v * 3u + (size_t)j] - e[j]));
                    worst = std::max(worst, err);
                    tri_n++;
                    tri_ok += err < 1e-3 ? 1 : 0;
                    const float *n = &c->r_tnrm[i3];
                    double en[3] = {cs * n[0] - sn * n[1], sn * n[0] + cs * n[1], n[2]};
                    double nerr = 0.0;
                    for (int j = 0; j < 3; j++) nerr = std::max(nerr, std::fabs((double)rb.nrm[v * 3u + (size_t)j] - en[j]));
                    nrm_ok += (nerr < 1e-6 && same_bits(rb.nrm[v * 3u + 2u], n[2])) ? 1 : 0;
                }
            }
        }
    }
    CHECK(tri_n > 0 && tri_ok == tri_n, "X2 triangles: root + 2 x turn(90) x (p - root) + offset, %d of %d vertices within 1e-3 (worst %.6f)", tri_ok, tri_n,
          worst);
    CHECK(nrm_ok == tri_n, "X2 normals turned by the same yaw, z kept bit for bit (%d of %d)", nrm_ok, tri_n);
    {
        // the sphere map: its UVs from the turned normal (0.5 + 0.5 n.R, 0.5 - 0.5 n.U)
        const RenderBatch *env = nullptr;
        for (uint32_t b = 0; b < c->batch_count; b++) {
            if (c->batches[b].flags & SA1_DRAW_ENV_MAP) env = &c->batches[b];
        }
        bool ok = env != nullptr;
        for (size_t v = 0; ok && v < (size_t)env->triangles * 3u; v++) {
            const float *n = &env->nrm[v * 3u];
            float u = 0.5f + 0.5f * (n[0] * c->view_right[0] + n[1] * c->view_right[1] + n[2] * c->view_right[2]);
            float w = 0.5f - 0.5f * (n[0] * c->view_up[0] + n[1] * c->view_up[1] + n[2] * c->view_up[2]);
            ok = std::fabs(env->uv[v * 2u] - u) < 1e-6f && std::fabs(env->uv[v * 2u + 1u] - w) < 1e-6f;
        }
        CHECK(ok, "X2 the sphere-mapped batch's UVs follow the turned normals");
    }
    {
        // sprites: the anchor moved, the quad scaled about it and still facing the eye: every corner anchor' + s x (R xr - U yr), (xr, yr) the rect's
        // corner turned by the sprite's angle (prepare_view's order: corners 0, 1, 2, 0, 2, 3 of x0y0, x1y0, x1y1, x0y1)
        const RenderBatch *sb = batch_prim(*c, SA1_PRIM_SPRITES);
        bool ok = sb && sb->triangles == 6;
        double sworst = 0.0;
        static const int cx[4] = {0, 2, 2, 0}, cy[4] = {1, 1, 3, 3}, ord[6] = {0, 1, 2, 0, 2, 3};
        for (int sp = 0; ok && sp < 3; sp++) {
            const sa1_sprite &spr = c->r_sprites[(size_t)sp];
            double a[3];
            expect(spr.position, a, Oz);
            double ca = std::cos((double)spr.angle), sa = std::sin((double)spr.angle);
            for (int k = 0; k < 6; k++) {
                double x = scale * spr.rect[cx[ord[k]]], y = scale * spr.rect[cy[ord[k]]];
                double xr = x * ca - y * sa, yr = x * sa + y * ca;
                for (int j = 0; j < 3; j++) {
                    double want = a[j] + (double)c->view_right[j] * xr - (double)c->view_up[j] * yr;
                    sworst = std::max(sworst, std::fabs((double)sb->pos[((size_t)sp * 6u + (size_t)k) * 3u + (size_t)j] - want));
                }
            }
        }
        ok = ok && sworst < 1e-3;
        CHECK(ok, "X2 sprites: each quad twice its size about its moved anchor, facing the eye (worst %.6f)", sworst);
    }
    {
        const RenderBatch *lb = batch_prim(*c, SA1_PRIM_LINES);
        bool ok = lb && lb->triangles == 4;
        for (int sgm = 0; ok && sgm < 2; sgm++) {
            double a[3], b2[3];
            expect(c->r_lines[2u * (size_t)sgm].position, a, Oz);
            expect(c->r_lines[2u * (size_t)sgm + 1u].position, b2, Oz);
            // the quad's 6 vertices: their mean is the segment's middle
            double mean[3] = {0, 0, 0};
            for (int k = 0; k < 6; k++)
                for (int j = 0; j < 3; j++) mean[j] += lb->pos[((size_t)sgm * 6u + (size_t)k) * 3u + (size_t)j] / 6.0;
            for (int j = 0; j < 3; j++) ok = ok && std::fabs(mean[j] - 0.5 * (a[j] + b2[j])) < 1e-2;
        }
        CHECK(ok, "X2 lines: each segment's quad lies about its moved ends");
    }
    // ---- X3: the box ---------------------------------------------------------------------------------------------------------------------------------
    {
        uint32_t nv = 0;
        double lo[3] = {1e30, 1e30, 1e30}, hi[3] = {-1e30, -1e30, -1e30};
        for (uint32_t b = 0; b < c->batch_count; b++) {
            const RenderBatch &rb = c->batches[b];
            for (size_t v = 0; v < (size_t)rb.triangles * 3u; v++, nv++)
                for (int j = 0; j < 3; j++) {
                    lo[j] = std::min(lo[j], (double)rb.pos[v * 3u + (size_t)j]);
                    hi[j] = std::max(hi[j], (double)rb.pos[v * 3u + (size_t)j]);
                }
        }
        bool ok = c->xform_bounds && c->xform_vertices == nv;
        for (int j = 0; j < 3; j++) ok = ok && same_bits(c->xform_lo[j], (float)lo[j]) && same_bits(c->xform_hi[j], (float)hi[j]);
        CHECK(ok, "X3 the box of what it wrote: %u vertices (%u written), %.1f %.1f %.1f .. %.1f %.1f %.1f", c->xform_vertices, nv, c->xform_lo[0],
              c->xform_lo[1], c->xform_lo[2], c->xform_hi[0], c->xform_hi[1], c->xform_hi[2]);
    }
    {
        // camera-relative with the transform: the same points less the origin (in double), and the box absolute again
        prepare(s, *c, true, org);
        const RenderBatch *rb = batch_prim(*c, SA1_PRIM_TRIANGLES);
        bool ok = rb != nullptr;
        if (ok) {
            const sa1_draw &d = c->r_draws[rb->draws[0]];
            static const int ccw_to_cw[3] = {0, 2, 1};
            for (int k = 0; k < 3 && ok; k++) {
                double e[3];
                expect(&c->r_tpos[(size_t)d.first * 9u + (size_t)ccw_to_cw[k] * 3u], e, Oo);
                for (int j = 0; j < 3; j++) ok = ok && std::fabs((double)rb->pos[(size_t)k * 3u + (size_t)j] - e[j]) < 1e-3;
            }
        }
        double lo0 = c->xform_lo[0];
        prepare(s, *c, false);
        CHECK(ok && std::fabs(lo0 - (double)c->xform_lo[0]) < 1e-2, "X2 camera-relative: the moved points less the origin; the box stays absolute (%.3f, %.3f)",
              lo0, (double)c->xform_lo[0]);
    }
    std::vector<std::string> log = s.take_log();
    CHECK(count_lines(log, "cast: module self-check: the drawing transform moved") == 1,
          "X4 the module's self-check line once: \"%s\"", log.empty() ? "none" : log.front().c_str());
    prepare(s, *c, false);
    log = s.take_log();
    CHECK(count_lines(log, "cast: module self-check") == 0, "X4 not again in the same session (%d lines)", (int)log.size());

    // ---- X1 again: cleared, and an exact identity --------------------------------------------------------------------------------------------------
    bool clr1 = s.clear_draw_transform(7);
    CHECK(clr1 && !c->xform_on && c->xform_gen == 2, "X1 clear_draw_transform: unset, generation %u", c->xform_gen);
    prepare(s, *c, false);
    Snap abs1 = snap(*c);
    prepare(s, *c, true, org);
    Snap rel1 = snap(*c);
    CHECK(same(abs0, abs1) && same(rel0, rel1), "X1 set and cleared: every batch's positions, normals, UVs and colours byte for byte as before it was ever set "
          "(absolute and camera-relative)");
    CHECK(c->xform_vertices == 0 && !c->xform_bounds, "X1 cleared: no transformed vertices, no box");
    const float zero[3] = {0.0f, 0.0f, 0.0f};
    bool id1 = s.set_draw_transform(7, off, 0.5f, 1.5f), id2 = s.set_draw_transform(7, zero, 0.0f, 1.0f);
    CHECK(id1 && id2 && !c->xform_on && c->xform_gen == 4,
          "X1 an exact identity (0, 0, 0, 0, 1) clears it (generation %u)", c->xform_gen);
    prepare(s, *c, false);
    CHECK(same(abs0, snap(*c)), "X1 after the identity: byte for byte as before");

    // ---- X4: refusals ---------------------------------------------------------------------------------------------------------------------------
    {
        const float big[3] = {1.0e6f, 0.0f, 0.0f}, nanv[3] = {std::numeric_limits<float>::quiet_NaN(), 0.0f, 0.0f};
        uint32_t g0 = c->xform_gen;
        bool r1 = s.set_draw_transform(7, off, 0.0f, 0.2f), r2 = s.set_draw_transform(7, off, 0.0f, 4.1f),
             r3 = s.set_draw_transform(7, off, 0.0f, std::numeric_limits<float>::quiet_NaN()), r4 = s.set_draw_transform(7, big, 0.0f, 1.0f),
             r5 = s.set_draw_transform(7, nanv, 0.0f, 1.0f), r6 = s.set_draw_transform(7, off, std::numeric_limits<float>::infinity(), 1.0f),
             r7 = s.set_draw_transform(99, off, 0.0f, 1.0f), r8 = s.clear_draw_transform(99);
        CHECK(!r1 && !r2 && !r3 && !r4 && !r5 && !r6 && !r7 && !r8 && !c->xform_on && c->xform_gen == g0,
              "X4 scale 0.2, 4.1, NaN, an offset of 1e6, a NaN offset, an infinite yaw, an unknown id: false, nothing changed");
        bool e1 = s.set_draw_transform(7, off, 0.0f, 0.25f), e2 = s.set_draw_transform(7, off, 0.0f, 4.0f);
        CHECK(e1 && e2 && c->xform_scale == 4.0f,
              "X4 the ends of the scale, 0.25 and 4, are taken");
        s.clear_draw_transform(7);
    }

    // ---- X5: the silent switch ------------------------------------------------------------------------------------------------------------------
    {
        Character *o = s.test_add_character(8, SA1_CHAR_TAILS);
        Tap tap;
        s.set_event_tap(tap_fn, &tap);
        std::vector<sa1_event> out;
        s.poll_events(out);
        // banks closed: nothing tells a loop, so every sound of a silent character counts as a one-shot
        CHECK(!s.audio().can_tell_loops(), "X5 (no sound banks open: Audio::can_tell_loops false)");
        bool si1 = s.set_silent(7, true), si2 = s.set_silent(99, true);
        CHECK(si1 && c->silent && !si2, "X5 set_silent(7, true); an unknown id: false");
        s.take_event(ev(7, SA1_EVENT_SOUND, 7));
        bool d1 = !tap.last_mixed;
        s.take_event(ev(7, SA1_EVENT_VOICE, 396));
        bool d2 = !tap.last_mixed;
        s.take_event(ev(7, SA1_EVENT_SOUND_STOP, 7));
        bool p1 = tap.last_mixed;
        s.take_event(ev(7, SA1_EVENT_JINGLE, 44));
        bool p2 = tap.last_mixed;
        s.take_event(ev(8, SA1_EVENT_SOUND, 7));
        bool p3 = tap.last_mixed;
        CHECK(d1 && d2 && c->silent_dropped == 2 && c->silent_kept == 0, "X5 silent: its sound and its voice stay out of the mixer (dropped %llu)",
              (unsigned long long)c->silent_dropped);
        CHECK(p1 && p2, "X5 silent: a stop and a jingle pass");
        CHECK(p3 && o->silent_dropped == 0, "X5 another character's sound passes");
        s.poll_events(out);
        int sounds = 0;
        for (const sa1_event &e : out) sounds += (e.character == 7 && (e.type == SA1_EVENT_SOUND || e.type == SA1_EVENT_VOICE)) ? 1 : 0;
        CHECK(sounds == 2, "X5 the dropped events still reach Lua (poll_events: %d)", sounds);
        bool si3 = s.set_silent(7, false);
        CHECK(si3 && !c->silent, "X5 set_silent(7, false)");
        s.take_event(ev(7, SA1_EVENT_SOUND, 7));
        bool q1 = tap.last_mixed;
        s.take_event(ev(7, SA1_EVENT_VOICE, 396));
        bool q2 = tap.last_mixed;
        CHECK(q1 && q2 && c->silent_dropped == 2, "X5 off: its sound and voice pass again (dropped stays %llu)", (unsigned long long)c->silent_dropped);
        // a voiceless skin's rule is unchanged, silent or not
        s.set_voiceless(7, true);
        uint64_t vm = c->voices_muted;
        s.take_event(ev(7, SA1_EVENT_VOICE, 396));
        CHECK(!tap.last_mixed && c->voices_muted == vm + 1 && c->silent_dropped == 2, "X5 a voiceless character's voice: kept out by the voiceless rule as before");
        s.set_voiceless(7, false);
        s.set_event_tap(nullptr, nullptr);
        s.poll_events(out);
    }

    // ---- X6: with the disc, libsa1's own answers tell a lasting sound -------------------------------------------------------------------------------
    if (gdi.empty()) {
        std::printf("  info  X6: no disc (--gdi / SA1_TEST_GDI): the sound banks' part is not run here\n");
    } else {
        gsa1::Session sd;
        std::string err;
        bool up = sd.init(gdi, err) && sd.audio_open(false, err);
        CHECK(up && sd.audio().can_tell_loops(), "X6 the disc and the sound banks open (%s)", up ? "ok" : err.c_str());
        if (up) {
            // the tones of the game's table, found by libsa1's own cue and sound answers (a default PLAY cue: arg 0)
            int looping = -1, oneshot = -1, nloop = 0, nshot = 0;
            for (uint32_t t = 1; t <= 1274u; t++) {
                sa1_event e = ev(1, SA1_EVENT_SOUND, t);
                bool l = sd.audio().sound_lasts(e);
                if (l) {
                    nloop++;
                    if (looping < 0) looping = (int)t;
                } else {
                    nshot++;
                    if (oneshot < 0 && t >= 2) oneshot = (int)t;
                }
            }
            std::printf("  info  X6 MEASURED: of tones 1..1274 under a plain PLAY cue, %d last (a looping layer), %d do not; first lasting %d, first one-shot %d\n",
                        nloop, nshot, looping, oneshot);
            CHECK(looping > 0 && oneshot > 0, "X6 the disc has looping tones (%d) and one-shot tones (%d)", nloop, nshot);
            sa1_event keep = ev(1, SA1_EVENT_SOUND, (uint32_t)(oneshot > 0 ? oneshot : 2), 0x8C094330u);   // the game's refreshed call (FN_SE_KEEP)
            CHECK(sd.audio().sound_lasts(keep), "X6 a KEEP cue (the game's 8C094330 call) lasts, whatever its tone");
            CHECK(!sd.audio().sound_lasts(ev(1, SA1_EVENT_VOICE, 396)) && !sd.audio().sound_lasts(ev(1, SA1_EVENT_SOUND, 1300)),
                  "X6 a voice and a tone above 1274 (a voice clip) are no lasting sound");
            Character *sc = sd.test_add_character(21, SA1_CHAR_SONIC);
            Tap tap;
            sd.set_event_tap(tap_fn, &tap);
            sd.set_silent(21, true);
            sd.take_event(ev(21, SA1_EVENT_SOUND, (uint32_t)looping));
            bool k1 = tap.last_mixed;
            keep.character = 21;
            sd.take_event(keep);
            bool k2 = tap.last_mixed;
            sd.take_event(ev(21, SA1_EVENT_SOUND, (uint32_t)oneshot));
            bool k3 = !tap.last_mixed;
            CHECK(k1 && k2 && k3 && sc->silent_kept == 2 && sc->silent_dropped == 1,
                  "X6 silent with the banks open: the looping tone %d and the KEEP cue kept, the one-shot tone %d dropped (kept %llu, dropped %llu)", looping,
                  oneshot, (unsigned long long)sc->silent_kept, (unsigned long long)sc->silent_dropped);
            sd.set_event_tap(nullptr, nullptr);
        }
        sd.shutdown();
    }
    s.destroy_all();
    std::printf("\n%d checks, %d failed\n", g_checks, g_fail);
    return g_fail ? 1 : 0;
}
