// skin_args.hpp - round 0.9.9f (metal099e.md 4.2): a skin's entry (feat/sh_skins.lua GSA1.Skins.DescOf, a flat table) as libsa1's sa1_skin_desc. The data names the character: base, model
// source, animation overrides and voice live in the entry; libsa1 holds no Metal Sonic numbers. The struct and what it points at live as long as this object: libsa1 reads them during the call only.
#pragma once
#include "libsa1.h"
#include "GarrysMod/Lua/Interface.h"
#include <cstdint>
#include <cstring>
#include <deque>
#include <string>
#include <vector>

#if defined(SA1_API_SKIN)
namespace gsa1 {
namespace skinargs {

using GarrysMod::Lua::ILuaBase;
namespace LT = GarrysMod::Lua::Type;

inline bool get_string(ILuaBase *L, int t, const char *k, std::string &out)
{
    L->PushString(k);
    L->RawGet(t);
    bool ok = L->GetType(-1) == LT::String;
    if (ok) {
        out = L->GetString(-1);
    }
    L->Pop();
    return ok;
}

inline bool get_number(ILuaBase *L, int t, const char *k, double &out)
{
    L->PushString(k);
    L->RawGet(t);
    bool ok = L->GetType(-1) == LT::Number;
    if (ok) {
        out = L->GetNumber(-1);
    }
    L->Pop();
    return ok;
}

// the numbers of an array field; at most max, each lo..hi
inline bool get_array(ILuaBase *L, int t, const char *k, double lo, double hi, size_t max, std::vector<int> &out)
{
    out.clear();
    L->PushString(k);
    L->RawGet(t);
    bool ok = L->GetType(-1) == LT::Table;
    if (ok) {
        int a = L->Top();
        for (int i = 1;; i++) {
            L->PushNumber((double)i);
            L->RawGet(a);
            int ty = L->GetType(-1);
            if (ty != LT::Number) {
                L->Pop();
                ok = ty == LT::Nil || ty == LT::None;
                break;
            }
            double v = L->GetNumber(-1);
            L->Pop();
            if (!(v >= lo && v <= hi) || out.size() >= max) {
                ok = false;
                break;
            }
            out.push_back((int)v);
        }
    }
    L->Pop();
    return ok;
}

#if defined(SA1_API_SKIN_FILE)
// 1.0.0-beta1b (sadc docs/research/gsa1_100_skins.md 3.10, RS2.5, RS2.17): a Lua string field as a pointer into Lua's own string (valid while the
// table holds it: the call), no copy; false when absent or not a string
inline bool get_lstr(ILuaBase *L, int t, const char *k, const char *&p, size_t &n)
{
    L->PushString(k);
    L->RawGet(t);
    bool ok = L->GetType(-1) == LT::String;
    if (ok) {
        unsigned int len = 0;
        p = L->GetString(-1, &len);
        n = len;
    }
    L->Pop();
    return ok;
}

// the type of t[k] (raw)
inline int field_type(ILuaBase *L, int t, const char *k)
{
    L->PushString(k);
    L->RawGet(t);
    int ty = L->GetType(-1);
    L->Pop();
    return ty;
}

inline bool whole_in(double v, double lo, double hi) { return v >= lo && v <= hi && v == (double)(int64_t)v; }
#endif

struct SkinArgs {
    std::string model_file, model_sha1, tex_file, tex_sha1, id;
    std::vector<uint16_t> keep;
    std::vector<sa1_skin_part> parts;
    std::vector<uint16_t> anim, walk, fast; // pairs
    sa1_skin_desc d;
#if defined(SA1_API_SKIN_FILE)
    // 1.0.0-beta1b: a skin from files (source = "file"): its model files, a Mod Loader data INI's items, its pictures. Every byte pointer is a Lua string
    // of the description table (valid for the call only: libsa1 reads them during the call and keeps its own checked copies, never these)
    bool is_file = false;
    std::deque<std::string> names;          // the files' and pictures' relative paths (stable c_str pointers)
    std::vector<sa1_skin_file> files;
    std::vector<sa1_skin_item> items;
    std::vector<sa1_skin_item_info> items_out;
    std::vector<sa1_skin_pic_src> pics;
    sa1_skin_file_desc fd;
    uint64_t bytes_handed = 0;              // the model and picture bytes the description points at
#endif
    SkinArgs() { d = sa1_skin_desc(); }

#if defined(SA1_API_SKIN_FILE)
    // the file branch (K.FileDesc + the call's extra: files, items, pics, missing, pic_max, life_icon). Every cap of libsa1.h's "skins from files" is
    // checked here before libsa1 is called (defence in depth: any addon may call the module); false: what is wrong in err (numbers and names only)
    bool read_file(ILuaBase *L, int t, std::string &err)
    {
        is_file = true;
        id.clear();
        if (!get_string(L, t, "id", id) || id.empty() || id.size() > SA1_SKIN_ID_MAX) {
            err = "extras.skin: id: a file skin's identity, 1 to 200 bytes";
            return false;
        }
        double bk = 0.0, uc = 3.0, gr = 0.0, gg = 0.0, gb = 0.0, inflate = 0.0, tr = 0.0, tg = 0.0, tb = 0.0, scale = 0.0;
        get_number(L, t, "base_kind", bk);
        get_number(L, t, "upgrade_compat", uc);
        get_number(L, t, "glow_r", gr);
        get_number(L, t, "glow_g", gg);
        get_number(L, t, "glow_b", gb);
        get_number(L, t, "glow_inflate", inflate);
        get_number(L, t, "trail_r", tr);
        get_number(L, t, "trail_g", tg);
        get_number(L, t, "trail_b", tb);
        get_number(L, t, "scale", scale);
        if (!whole_in(bk, -1e6, 1e6) || !whole_in(uc, 0.0, 3.0)) {
            err = "extras.skin: base_kind a whole number, upgrade_compat 0 to 3";
            return false;
        }
        const double cols[6] = {gr, gg, gb, tr, tg, tb};
        for (double v : cols) {
            if (!(v >= 0.0 && v <= 1.0)) {
                err = "extras.skin: glow_r, glow_g, glow_b, trail_r, trail_g, trail_b: 0 to 1";
                return false;
            }
        }
        if (!(inflate >= 0.0 && inflate <= 2.0) || !(scale >= 0.0 && scale <= 100.0)) {
            err = "extras.skin: glow_inflate 0 to 2, scale 0 to 100";
            return false;
        }
        // the model files: { { name = <relative path>, data = <bytes> }, ... } (left out for a wear: num_files 0)
        files.clear();
        names.clear();
        uint64_t model_total = 0;
        int ty = field_type(L, t, "files");
        if (ty == LT::Table) {
            L->PushString("files");
            L->RawGet(t);
            int a = L->Top();
            for (int i = 1;; i++) {
                L->PushNumber((double)i);
                L->RawGet(a);
                int et = L->GetType(-1);
                if (et == LT::Nil || et == LT::None) {
                    L->Pop();
                    break;
                }
                if (et != LT::Table || files.size() >= SA1_SKIN_FILE_MAX_FILES) {
                    L->Pop(2);
                    err = et != LT::Table ? "extras.skin: files: an array of { name, data } tables"
                                         : "extras.skin: files: at most 32 model files a skin";
                    return false;
                }
                int e = L->Top();
                std::string nm;
                const char *p = nullptr;
                size_t n = 0;
                bool okn = get_string(L, e, "name", nm), okd = get_lstr(L, e, "data", p, n);
                L->Pop();
                if (!okn || nm.empty() || nm.size() > SA1_SKIN_NAME_MAX || !okd || n == 0 || n > SA1_SKIN_FILE_MAX_SIZE) {
                    L->Pop();
                    err = "extras.skin: files[" + std::to_string(i) + "]: a name of 1 to 260 bytes and data of 1 byte to 4 MiB";
                    return false;
                }
                model_total += n;
                if (model_total > SA1_SKIN_FILE_MAX_TOTAL) {
                    L->Pop();
                    err = "extras.skin: files: over 8 MiB of model files in one skin";
                    return false;
                }
                names.push_back(nm);
                sa1_skin_file f;
                std::memset(&f, 0, sizeof f);
                f.role = SA1_SKIN_ROLE_AUTO;
                f.bytes = reinterpret_cast<const uint8_t *>(p);
                f.size = (uint32_t)n;
                f.name = names.back().c_str();
                files.push_back(f);
            }
            L->Pop();
        } else if (ty != LT::Nil && ty != LT::None) {
            err = "extras.skin: files: a table";
            return false;
        }
        // a Mod Loader data INI's items: { text = <the data INI>, { kind, index, at, len }, ... } (RS2.5: each label by its place in text)
        items.clear();
        items_out.clear();
        ty = field_type(L, t, "items");
        if (ty == LT::Table) {
            L->PushString("items");
            L->RawGet(t);
            int a = L->Top();
            const char *text = nullptr;
            size_t tn = 0;
            bool has_text = get_lstr(L, a, "text", text, tn);
            for (int i = 1;; i++) {
                L->PushNumber((double)i);
                L->RawGet(a);
                int et = L->GetType(-1);
                if (et == LT::Nil || et == LT::None) {
                    L->Pop();
                    break;
                }
                if (et != LT::Table || items.size() >= SA1_SKIN_ITEMS_MAX || !has_text) {
                    L->Pop(2);
                    err = !has_text ? "extras.skin: items: its text (the data INI) is missing"
                          : et != LT::Table ? "extras.skin: items: an array of { kind, index, at, len } tables"
                                            : "extras.skin: items: at most 4096 items";
                    return false;
                }
                int e = L->Top();
                std::string kind;
                double index = -1.0, at = 0.0, len = 0.0;
                bool okk = get_string(L, e, "kind", kind), oki = get_number(L, e, "index", index), oka = get_number(L, e, "at", at),
                     okl = get_number(L, e, "len", len);
                L->Pop();
                uint32_t k = kind == "object" ? SA1_SKIN_ITEM_OBJECT : kind == "action" ? SA1_SKIN_ITEM_ACTION : kind == "attach" ? SA1_SKIN_ITEM_ATTACH : 0xFFFFFFFFu;
                if (!okk || !oki || !oka || !okl || k == 0xFFFFFFFFu || !whole_in(index, 0.0, 65535.0) || !whole_in(len, 1.0, SA1_SKIN_LABEL_MAX) ||
                    !whole_in(at, 1.0, (double)tn) || at + len - 1.0 > (double)tn) {
                    L->Pop();
                    err = "extras.skin: items[" + std::to_string(i) + "]: kind object / action / attach, index 0 to 65535, a label of 1 to 255 bytes inside the text";
                    return false;
                }
                sa1_skin_item it;
                std::memset(&it, 0, sizeof it);
                it.kind = k;
                it.index = (uint32_t)index;
                it.label = text + (size_t)at - 1;
                it.label_len = (uint32_t)len;
                items.push_back(it);
            }
            L->Pop();
            items_out.assign(items.size(), sa1_skin_item_info());
        } else if (ty != LT::Nil && ty != LT::None) {
            err = "extras.skin: items: a table";
            return false;
        }
        // the pictures (feat/cl_skinpics.lua DescFields): { { kind, set, number, group, gbix, name, data, file_size }, ... }
        pics.clear();
        uint64_t pic_total = 0;
        uint32_t archives = 0, singles = 0;
        ty = field_type(L, t, "pics");
        if (ty == LT::Table) {
            L->PushString("pics");
            L->RawGet(t);
            int a = L->Top();
            for (int i = 1;; i++) {
                L->PushNumber((double)i);
                L->RawGet(a);
                int et = L->GetType(-1);
                if (et == LT::Nil || et == LT::None) {
                    L->Pop();
                    break;
                }
                if (et != LT::Table || pics.size() >= SA1_SKIN_PIC_SOURCES_MAX) {
                    L->Pop(2);
                    err = et != LT::Table ? "extras.skin: pics: an array of picture tables" : "extras.skin: pics: at most 544 picture sources";
                    return false;
                }
                int e = L->Top();
                std::string kind, set, nm;
                double number = 0.0, group = 0.0, gbix = 4294967295.0, fsize = -1.0;
                const char *p = nullptr;
                size_t n = 0;
                bool okk = get_string(L, e, "kind", kind), oks = get_string(L, e, "set", set), okn = get_string(L, e, "name", nm),
                     okd = get_lstr(L, e, "data", p, n);
                get_number(L, e, "number", number);
                get_number(L, e, "group", group);
                get_number(L, e, "gbix", gbix);
                bool okf = get_number(L, e, "file_size", fsize);
                L->Pop();
                bool archive = kind == "archive";
                uint32_t s = set == "base" ? SA1_SKIN_SET_BASE : set == "super" ? SA1_SKIN_SET_SUPER : set == "hud" ? SA1_SKIN_SET_HUD
                             : set == "auto" ? SA1_SKIN_SET_AUTO : 0xFFFFFFF0u;
                double cap = archive ? (double)SA1_SKIN_PIC_ARCHIVE_MAX : (double)SA1_SKIN_PIC_FILE_MAX;
                std::string where = "extras.skin: pics[" + std::to_string(i) + "]: ";
                if (!okk || (!archive && kind != "picture") || !oks || s == 0xFFFFFFF0u || !okn || nm.empty() || nm.size() > SA1_SKIN_NAME_MAX || !okd) {
                    L->Pop();
                    err = where + "kind archive / picture, set base / super / hud / auto, a name of 1 to 260 bytes and its data";
                    return false;
                }
                if (!okf) fsize = (double)n;
                if (!whole_in(fsize, (double)n, cap) || n > (size_t)cap) {
                    L->Pop();
                    err = where + (archive ? "an archive of at most 32 MiB" : "a picture of at most 8 MiB") + " (file_size at least the bytes given)";
                    return false;
                }
                if (!whole_in(number, 0.0, archive ? 0.0 : 255.0) || !whole_in(group, 0.0, 65535.0) || !whole_in(gbix, 0.0, 4294967295.0)) {
                    L->Pop();
                    err = where + "number 0 to 255 (an archive: 0), group 0 to 65535, gbix 0 to 4294967295";
                    return false;
                }
                if ((archive && ++archives > 32u) || (!archive && ++singles > 512u)) {
                    L->Pop();
                    err = where + (archive ? "at most 32 picture archives a skin" : "at most 512 single pictures a skin");
                    return false;
                }
                pic_total += n;
                if (pic_total > SA1_SKIN_PIC_TOTAL_MAX) {
                    L->Pop();
                    err = "extras.skin: pics: over 64 MiB of picture bytes in one call";
                    return false;
                }
                names.push_back(nm);
                sa1_skin_pic_src ps;
                std::memset(&ps, 0, sizeof ps);
                ps.kind = archive ? SA1_SKIN_PIC_ARCHIVE : SA1_SKIN_PIC_SINGLE;
                ps.set = s;
                ps.number = (uint32_t)number;
                ps.group = (uint32_t)group;
                ps.gbix = (uint32_t)gbix;
                ps.bytes = reinterpret_cast<const uint8_t *>(p);
                ps.size = (uint32_t)n;
                ps.file_size = (uint32_t)fsize;
                ps.name = names.back().c_str();
                pics.push_back(ps);
            }
            L->Pop();
        } else if (ty != LT::Nil && ty != LT::None) {
            err = "extras.skin: pics: a table";
            return false;
        }
        std::string missing;
        uint32_t miss = SA1_SKIN_MISSING_CHECKER;
        if (get_string(L, t, "missing", missing)) {
            miss = missing == "checker" ? SA1_SKIN_MISSING_CHECKER : missing == "white" ? SA1_SKIN_MISSING_WHITE : missing == "sonic" ? SA1_SKIN_MISSING_BASE : 0xFFu;
            if (miss == 0xFFu) {
                err = "extras.skin: missing: checker, white or sonic";
                return false;
            }
        }
        double pic_max = 0.0;
        get_number(L, t, "pic_max", pic_max);
        if (pic_max != 0.0 && pic_max != 256.0 && pic_max != 512.0 && pic_max != 1024.0) {
            err = "extras.skin: pic_max: 256, 512 or 1024";
            return false;
        }
        bool life = false;
        L->PushString("life_icon");
        L->RawGet(t);
        if (L->GetType(-1) == LT::Bool) life = L->GetBool(-1);
        else if (L->GetType(-1) == LT::Number) life = L->GetNumber(-1) != 0.0;
        L->Pop();
        bytes_handed = model_total + pic_total;
        std::memset(&fd, 0, sizeof fd);
        fd.struct_size = sizeof fd;
        fd.files = files.empty() ? nullptr : files.data();
        fd.num_files = (uint32_t)files.size();
        fd.upgrades = (uint32_t)uc;
        fd.items = items.empty() ? nullptr : items.data();
        fd.num_items = (uint32_t)items.size();
        fd.items_out = items_out.empty() ? nullptr : items_out.data();
        fd.pics = pics.empty() ? nullptr : pics.data();
        fd.num_pics = (uint32_t)pics.size();
        fd.missing = miss;
        fd.pic_max = (uint32_t)pic_max;
        fd.life_icon = life ? 1u : 0u;
        d = sa1_skin_desc();
        d.struct_size = sizeof d;
        d.id = id.c_str();
        d.base_kind = (int32_t)bk;
        d.scale = (float)scale;
        d.glow_rgb[0] = (float)gr;
        d.glow_rgb[1] = (float)gg;
        d.glow_rgb[2] = (float)gb;
        d.glow_inflate = (float)inflate;
        d.trail_rgb[0] = (float)tr;
        d.trail_rgb[1] = (float)tg;
        d.trail_rgb[2] = (float)tb;
        d.file = &fd;
        return true;
    }
#endif

    // the table at stack index t (absolute); false: what is wrong in err
    bool read(ILuaBase *L, int t, std::string &err)
    {
#if defined(SA1_API_SKIN_FILE)
        {
            std::string src;
            if (get_string(L, t, "source", src) && src == "file") {
                return read_file(L, t, err);
            }
            is_file = false;
        }
#endif
        double load = 0.0, first = 0.0, end = 0.0, root = 0.0, scale = 0.0, lift = 0.0, turn = 0.0, ball = -1.0;
        std::vector<int> k, p, a, w;
        if (!get_string(L, t, "model_file", model_file) || !get_string(L, t, "model_sha1", model_sha1) || !get_string(L, t, "tex_file", tex_file) ||
            !get_string(L, t, "tex_sha1", tex_sha1) || !get_number(L, t, "model_load", load) || !get_number(L, t, "model_first", first) ||
            !get_number(L, t, "model_end", end) || !get_number(L, t, "model_root", root) || !get_number(L, t, "scale", scale) || !get_number(L, t, "lift", lift) ||
            !get_number(L, t, "turn", turn) || !get_number(L, t, "ball_texture", ball)) {
            err = "extras.skin: a field of the entry is missing (GSA1.Skins.DescOf)";
            return false;
        }
        if (!get_array(L, t, "keep", 0.0, 65535.0, 64, k) || !get_array(L, t, "parts", -1.0, 127.0, 4 * 32, p) || p.size() % 4 != 0 || !get_array(L, t, "anim", 0.0, 1023.0, 32, a) ||
            a.size() % 2 != 0 || !get_array(L, t, "anim_walk", 0.0, 1023.0, 16, w) || w.size() % 2 != 0) {
            err = "extras.skin: keep, parts, anim, anim_walk: arrays of whole numbers, parts by four, anim by two";
            return false;
        }
        // 0.9.9g: the way between a walk and a run, the glow; absent: none
        std::vector<int> f;
        double fast_on = 0.0, fast_off = 0.0, gr = 0.0, gg = 0.0, gb = 0.0, inflate = 0.0;
        L->PushString("anim_fast");
        L->RawGet(t);
        bool has_fast = L->GetType(-1) == LT::Table;
        L->Pop();
        if (has_fast && (!get_array(L, t, "anim_fast", 0.0, 1023.0, 16, f) || f.size() % 2 != 0)) {
            err = "extras.skin: anim_fast: an array of whole numbers, by two";
            return false;
        }
        get_number(L, t, "fast_on", fast_on);
        get_number(L, t, "fast_off", fast_off);
        get_number(L, t, "glow_r", gr);
        get_number(L, t, "glow_g", gg);
        get_number(L, t, "glow_b", gb);
        get_number(L, t, "glow_inflate", inflate);
        keep.assign(k.begin(), k.end());
        parts.resize(p.size() / 4);
        for (size_t i = 0; i < parts.size(); i++) {
            parts[i].joint_node = (int8_t)p[4 * i];
            parts[i].mesh_node = (int8_t)p[4 * i + 1];
            parts[i].bone_end = (int8_t)p[4 * i + 2];
            parts[i].driver_bone_end = (int8_t)p[4 * i + 3];
        }
        anim.assign(a.begin(), a.end());
        walk.assign(w.begin(), w.end());
        d = sa1_skin_desc();
        d.struct_size = sizeof d;
        d.model_file = model_file.c_str();
        d.model_sha1 = model_sha1.c_str();
        d.model_load = (uint32_t)load;
        d.model_first = (uint32_t)first;
        d.model_end = (uint32_t)end;
        d.model_root = (uint32_t)root;
        d.tex_file = tex_file.c_str();
        d.tex_sha1 = tex_sha1.c_str();
        d.tex_keep = keep.data();
        d.num_tex_keep = (uint32_t)keep.size();
        d.scale = (float)scale;
        d.lift = (float)lift;
        d.turn = (int32_t)turn;
        d.ball_texture = (int32_t)ball;
        d.parts = parts.data();
        d.num_parts = (uint32_t)parts.size();
        d.anim = reinterpret_cast<const uint16_t (*)[2]>(anim.data());
        d.num_anim = (uint32_t)(anim.size() / 2);
        d.anim_walk = reinterpret_cast<const uint16_t (*)[2]>(walk.data());
        d.num_anim_walk = (uint32_t)(walk.size() / 2);
        fast.assign(f.begin(), f.end());
        d.anim_fast = reinterpret_cast<const uint16_t (*)[2]>(fast.data());
        d.num_anim_fast = (uint32_t)(fast.size() / 2);
        d.fast_on = (float)fast_on;
        d.fast_off = (float)fast_off;
        d.glow_rgb[0] = (float)gr;
        d.glow_rgb[1] = (float)gg;
        d.glow_rgb[2] = (float)gb;
        d.glow_inflate = (float)inflate;
#if SA1_API_SKIN >= 3
        // 1.0.0-beta1 (sadc docs/research/gsa1_100_select.md 4.3.1, 4.3.2): the skin's identity (many skins at once), its base and the trails' colour; absent: none
        double bk = 0.0, tr = 0.0, tg = 0.0, tb = 0.0;
        id.clear();
        get_string(L, t, "id", id);
        get_number(L, t, "base_kind", bk);
        get_number(L, t, "trail_r", tr);
        get_number(L, t, "trail_g", tg);
        get_number(L, t, "trail_b", tb);
        if (id.size() > 64) {
            err = "extras.skin: id: at most 64 characters";
            return false;
        }
        if (!(tr >= 0.0 && tr <= 1.0 && tg >= 0.0 && tg <= 1.0 && tb >= 0.0 && tb <= 1.0)) {
            err = "extras.skin: trail_r, trail_g, trail_b: 0 to 1";
            return false;
        }
        d.id = id.empty() ? nullptr : id.c_str();
        d.base_kind = (int32_t)bk;
        d.trail_rgb[0] = (float)tr;
        d.trail_rgb[1] = (float)tg;
        d.trail_rgb[2] = (float)tb;
#endif
        return true;
    }
};

}  // namespace skinargs
}  // namespace gsa1
#endif  // SA1_API_SKIN
