#!/usr/bin/env python3
"""
High-efficiency Switch RomFS asset compressor targeting < 320 MB total NRO size.
Reads clean original bytes from git HEAD (when tracked) to avoid double-lossy
generation loss, preserves exact PNG pixel dimensions, keeps RGB-shader note
assets lossless, subsets each CJK font per-language, and runs in parallel.
"""

import concurrent.futures
import io
import json
import os
import subprocess
import sys
import tempfile
import time
from pathlib import Path

import imageio_ffmpeg
import numpy as np
from fontTools.subset import Options, Subsetter, load_font, save_font
from PIL import Image

REPO_ROOT = Path(__file__).resolve().parent.parent
ASSET_ROOTS = [
    REPO_ROOT / "assets" / "legacy",
    REPO_ROOT / "assets" / "embeds",
    REPO_ROOT / "content" / "securitydlc",
]

FFMPEG = imageio_ffmpeg.get_ffmpeg_exe()
WORKERS = min(12, os.cpu_count() or 4)

# Paths where exact RGB channels must stay lossless (RGB note shaders, LUTs, pixel UI, bitmap fonts)
LOSSLESS_PNG_KEYWORDS = (
    "/noteskins/",
    "/pixelui/",
    "notesplash",
    "holdcover",
    "lut",
    "shader",
    "alphabet",
    "/icons/",
    "healthbar",
    "/sick.png",
    "/good.png",
    "/bad.png",
    "/shit.png",
    "/epic.png",
    "/num0.png",
    "/num1.png",
    "/num2.png",
    "/num3.png",
    "/num4.png",
    "/num5.png",
    "/num6.png",
    "/num7.png",
    "/num8.png",
    "/num9.png",
)


def git_head_bytes(path: Path) -> bytes:
    """Return original bytes from git HEAD if tracked, else current file bytes."""
    rel = str(path.relative_to(REPO_ROOT)).replace("\\", "/")
    try:
        res = subprocess.run(
            ["git", "-C", str(REPO_ROOT), "show", f"HEAD:{rel}"],
            capture_output=True,
        )
        if res.returncode == 0 and len(res.stdout) > 0:
            return res.stdout
    except Exception:
        pass
    return path.read_bytes()


def atomic_replace(dst: Path, data: bytes) -> bool:
    tmp = dst.with_suffix(dst.suffix + ".tmp_opt")
    try:
        tmp.write_bytes(data)
        os.replace(tmp, dst)
        return True
    except Exception:
        tmp.unlink(missing_ok=True)
        return False


def base_ascii_codepoints() -> set[int]:
    cps: set[int] = set()
    for lo, hi in ((0x0020, 0x007F), (0x00A0, 0x0100), (0x2000, 0x2070)):
        cps.update(range(lo, hi))
    return cps


def codepoints_from_files(paths: list[Path]) -> set[int]:
    cps = base_ascii_codepoints()
    for p in paths:
        if p.exists():
            try:
                cps.update(ord(ch) for ch in p.read_text(encoding="utf-8", errors="ignore"))
            except Exception:
                pass
    return cps


def collect_all_game_codepoints() -> set[int]:
    cps = base_ascii_codepoints()
    for lo, hi in (
        (0x0100, 0x0180),
        (0x0370, 0x0500),
        (0x0600, 0x0700),
        (0x0E00, 0x0E80),
        (0x1E00, 0x1F00),
        (0xFB50, 0xFE00),
        (0xFE70, 0xFF60),
    ):
        cps.update(range(lo, hi))

    for root in ASSET_ROOTS + [REPO_ROOT / "source"]:
        if not root.exists():
            continue
        for dp, _, fns in os.walk(root):
            for fn in fns:
                if fn.lower().endswith((".json", ".txt", ".hx", ".srt", ".xml", ".md")):
                    try:
                        txt = (Path(dp) / fn).read_text(encoding="utf-8", errors="ignore")
                        cps.update(ord(ch) for ch in txt)
                    except Exception:
                        pass
    return cps


def subset_fonts() -> tuple[int, int, int]:
    font_files: list[Path] = []
    for root in ASSET_ROOTS:
        if root.exists():
            for ext in ("*.ttf", "*.otf", "*.TTF", "*.OTF"):
                font_files.extend(root.rglob(ext))
    font_files = sorted(set(font_files))

    lang_dir = REPO_ROOT / "assets" / "legacy" / "lang"
    all_cps = collect_all_game_codepoints()
    jp_cps = codepoints_from_files([lang_dir / "japanese.json"])
    jp_cps.update(range(0x3000, 0x3100))
    kr_cps = codepoints_from_files([lang_dir / "korean.json"])
    zh_cps = codepoints_from_files([lang_dir / "zh-cn.json", lang_dir / "zh-tw.json"])
    tw_cps = codepoints_from_files([lang_dir / "zh-tw.json"])

    before_total = 0
    after_total = 0
    changed = 0

    for fp in font_files:
        cur_sz = fp.stat().st_size
        before_total += cur_sz
        raw = git_head_bytes(fp)
        if len(raw) < 250 * 1024:
            after_total += cur_sz
            continue

        lname = fp.name.lower()
        if lname in ("jp.ttf", "jpbold.ttf"):
            unicodes = jp_cps
        elif lname in ("kr.ttf", "krbold.ttf"):
            unicodes = kr_cps
        elif lname in ("notosanssc-semibold.ttf", "notosanssc-extrabold.ttf", "zh_zqbbt.ttf", "zhcn.otf"):
            unicodes = zh_cps
        elif lname in ("tc.ttf", "tcbold.ttf"):
            # Unused by zh-tw.json (which maps to NotoSansSC), keep minimal ASCII+TW fallback
            unicodes = base_ascii_codepoints()
        else:
            unicodes = all_cps

        tmp_in = fp.with_suffix(fp.suffix + ".tmp_in")
        tmp_out = fp.with_suffix(fp.suffix + ".tmp_sub")
        try:
            tmp_in.write_bytes(raw)
            font = load_font(str(tmp_in), Options())
            opts = Options()
            opts.layout_features = ["*"]
            opts.name_IDs = ["*"]
            opts.notdef_glyph = True
            opts.notdef_outline = True
            opts.recommended_glyphs = True
            opts.hinting = False
            subsetter = Subsetter(options=opts)
            subsetter.populate(unicodes=unicodes)
            subsetter.subset(font)
            save_font(font, str(tmp_out), opts)
            font.close()
            nsz = tmp_out.stat().st_size
            if 1024 < nsz < cur_sz:
                os.replace(tmp_out, fp)
                after_total += nsz
                changed += 1
            else:
                after_total += cur_sz
        except Exception as e:
            print(f"  [font skip] {fp.name}: {e}", flush=True)
            after_total += cur_sz
        finally:
            tmp_in.unlink(missing_ok=True)
            tmp_out.unlink(missing_ok=True)

    return before_total, after_total, changed


def eval_quantize(arr: np.ndarray, clean: Image.Image, colors: int) -> tuple[bytes, float, float]:
    q = clean.quantize(
        colors=colors,
        method=Image.Quantize.FASTOCTREE,
        dither=Image.Dither.NONE,
    )
    a = arr.astype(np.float32)
    b = np.asarray(q.convert("RGBA"), dtype=np.float32)
    a_mae = float(np.mean(np.abs(a[:, :, 3] - b[:, :, 3])))
    pa = a[:, :, :3] * (a[:, :, 3:4] / 255.0)
    pb = b[:, :, :3] * (b[:, :, 3:4] / 255.0)
    mse = float(np.mean((pa - pb) ** 2))
    psnr = 99.0 if mse == 0.0 else float(20.0 * np.log10(255.0 / np.sqrt(mse)))
    buf = io.BytesIO()
    q.save(buf, format="PNG", compress_level=9)
    return buf.getvalue(), psnr, a_mae


def compress_one_png(path_str: str) -> tuple[int, int, int]:
    p = Path(path_str)
    cur_sz = p.stat().st_size
    if cur_sz < 4096:
        return cur_sz, cur_sz, 0

    rel_lower = "/" + str(p.relative_to(REPO_ROOT)).replace("\\", "/").lower()
    force_lossless = any(k in rel_lower for k in LOSSLESS_PNG_KEYWORDS)

    try:
        orig_raw = git_head_bytes(p)
        with Image.open(io.BytesIO(orig_raw)) as im:
            im.load()
            orig_size = im.size
            orig_mode = im.mode

            best_bytes = None
            best_size = cur_sz

            if not force_lossless and orig_mode in ("RGBA", "RGB") and len(orig_raw) >= 8192:
                rgba = im.convert("RGBA")
                arr = np.array(rgba, copy=True)
                arr[arr[:, :, 3] == 0] = 0
                clean = Image.fromarray(arr, "RGBA")

                # 1) Try 128-color palette for cel-shaded sprites/backgrounds
                data128, psnr128, amae128 = eval_quantize(arr, clean, 128)
                if psnr128 >= 29.0 and amae128 <= 4.0 and len(data128) < best_size * 0.98:
                    best_bytes = data128
                    best_size = len(data128)
                else:
                    # 2) Try 256-color palette with slightly relaxed threshold for overlays/gradients
                    data256, psnr256, amae256 = eval_quantize(arr, clean, 256)
                    if psnr256 >= 26.5 and amae256 <= 6.0 and len(data256) < best_size * 0.98:
                        best_bytes = data256
                        best_size = len(data256)

            if best_bytes is None:
                save_im = im
                if orig_mode == "RGBA":
                    arr = np.array(im, copy=True)
                    arr[arr[:, :, 3] == 0] = 0
                    save_im = Image.fromarray(arr, "RGBA")
                buf = io.BytesIO()
                save_im.save(buf, format="PNG", compress_level=9)
                data = buf.getvalue()
                if len(data) < best_size * 0.98:
                    best_bytes = data
                    best_size = len(data)

            if best_bytes is not None:
                with Image.open(io.BytesIO(best_bytes)) as check:
                    if check.size != orig_size:
                        return cur_sz, cur_sz, 0
                if atomic_replace(p, best_bytes):
                    return cur_sz, best_size, 1
    except Exception:
        pass

    return cur_sz, cur_sz, 0


def compress_one_ogg(path_str: str) -> tuple[int, int, int]:
    p = Path(path_str)
    cur_sz = p.stat().st_size
    if cur_sz < 8 * 1024:
        return cur_sz, cur_sz, 0

    rel_lower = "/" + str(p.relative_to(REPO_ROOT)).replace("\\", "/").lower()
    fname_lower = p.name.lower()

    # Center-panned vocals and short SFX compress dramatically as clean mono 32kHz;
    # keep Inst / music tracks in full stereo 44.1kHz.
    is_mono_track = ("/sounds/" in rel_lower) or fname_lower.startswith("voices")

    tmp_in = p.with_suffix(".tmp_src.ogg")
    tmp_out = p.with_suffix(".tmp_opt.ogg")
    try:
        tmp_in.write_bytes(git_head_bytes(p))
        if is_mono_track:
            cmd = [
                FFMPEG, "-y", "-v", "error", "-i", str(tmp_in),
                "-vn", "-map_metadata", "-1",
                "-ac", "1", "-ar", "32000",
                "-c:a", "libvorbis", "-q:a", "0",
                str(tmp_out),
            ]
        else:
            cmd = [
                FFMPEG, "-y", "-v", "error", "-i", str(tmp_in),
                "-vn", "-map_metadata", "-1",
                "-ar", "44100",
                "-c:a", "libvorbis", "-q:a", "0.5",
                str(tmp_out),
            ]
        res = subprocess.run(cmd, capture_output=True)
        if res.returncode == 0 and tmp_out.exists():
            nsz = tmp_out.stat().st_size
            if 512 < nsz < cur_sz * 0.98:
                os.replace(tmp_out, p)
                return cur_sz, nsz, 1
    except Exception:
        pass
    finally:
        tmp_in.unlink(missing_ok=True)
        tmp_out.unlink(missing_ok=True)

    return cur_sz, cur_sz, 0


def compress_one_mp4(path_str: str) -> tuple[int, int, int]:
    p = Path(path_str)
    cur_sz = p.stat().st_size
    if cur_sz < 150 * 1024:
        return cur_sz, cur_sz, 0

    tmp_in = p.with_suffix(".tmp_src.mp4")
    tmp_out = p.with_suffix(".tmp_opt.mp4")
    try:
        tmp_in.write_bytes(git_head_bytes(p))
        cmd = [
            FFMPEG, "-y", "-v", "error", "-i", str(tmp_in),
            "-vf", "scale='min(960,iw)':-2",
            "-c:v", "libx264", "-preset", "medium", "-crf", "28",
            "-pix_fmt", "yuv420p",
            "-c:a", "aac", "-b:a", "64k", "-ac", "2",
            "-movflags", "+faststart",
            "-threads", "2",
            str(tmp_out),
        ]
        res = subprocess.run(cmd, capture_output=True)
        if res.returncode == 0 and tmp_out.exists():
            nsz = tmp_out.stat().st_size
            if 4096 < nsz < cur_sz * 0.98:
                os.replace(tmp_out, p)
                return cur_sz, nsz, 1
    except Exception:
        pass
    finally:
        tmp_in.unlink(missing_ok=True)
        tmp_out.unlink(missing_ok=True)

    return cur_sz, cur_sz, 0


def round_floats(obj):
    if isinstance(obj, float):
        r = round(obj, 3)
        return int(r) if r.is_integer() else r
    if isinstance(obj, list):
        return [round_floats(x) for x in obj]
    if isinstance(obj, dict):
        return {k: round_floats(v) for k, v in obj.items()}
    return obj


def compress_jsons() -> tuple[int, int, int]:
    before = after = changed = 0
    for root in ASSET_ROOTS:
        if not root.exists():
            continue
        for p in root.rglob("*.json"):
            osz = p.stat().st_size
            before += osz
            try:
                raw = p.read_text(encoding="utf-8")
                obj = json.loads(raw)
                # Round overly long float precision in chart & animate files
                rel_lower = str(p.relative_to(REPO_ROOT)).replace("\\", "/").lower()
                if "animation.json" in rel_lower or "/songs/" in rel_lower:
                    obj = round_floats(obj)
                minified = json.dumps(obj, separators=(",", ":"), ensure_ascii=False).encode("utf-8")
                if len(minified) < osz * 0.98:
                    if atomic_replace(p, minified):
                        after += len(minified)
                        changed += 1
                        continue
            except Exception:
                pass
            after += osz
    return before, after, changed


def run_parallel(fn, files: list[Path], max_workers: int, label: str) -> tuple[int, int, int]:
    t0 = time.time()
    before = after = changed = 0
    str_files = [str(f) for f in files]
    with concurrent.futures.ProcessPoolExecutor(max_workers=max_workers) as ex:
        for idx, (b, a, c) in enumerate(ex.map(fn, str_files, chunksize=1), 1):
            before += b
            after += a
            changed += c
            if idx % 100 == 0 or idx == len(str_files):
                print(
                    f"  [{label}] {idx}/{len(str_files)} "
                    f"({before/1048576:.1f} -> {after/1048576:.1f} MiB, {time.time()-t0:.1f}s)",
                    flush=True,
                )
    return before, after, changed


def total_assets_bytes() -> int:
    tot = 0
    for root in ASSET_ROOTS:
        if not root.exists():
            continue
        for dp, _, fns in os.walk(root):
            for fn in fns:
                tot += os.path.getsize(os.path.join(dp, fn))
    return tot


def main() -> int:
    t_start = time.time()
    init_bytes = total_assets_bytes()
    print(f"Starting assets total: {init_bytes / 1048576:.1f} MiB ({init_bytes / 1e6:.1f} MB)", flush=True)
    print(f"Using {WORKERS} workers, ffmpeg={FFMPEG}", flush=True)

    print("\n[1/5] Per-language font subsetting (from git HEAD)...", flush=True)
    fb, fa, fc = subset_fonts()
    print(f"  Fonts: {fb/1048576:.1f} -> {fa/1048576:.1f} MiB ({fc} updated)", flush=True)

    print("\n[2/5] Tightening strict JSONs...", flush=True)
    jb, ja, jc = compress_jsons()
    print(f"  JSON:  {jb/1048576:.1f} -> {ja/1048576:.1f} MiB ({jc} updated)", flush=True)

    pngs = sorted({p for r in ASSET_ROOTS if r.exists() for p in r.rglob("*.png")}, key=lambda x: x.stat().st_size, reverse=True)
    print(f"\n[3/5] Compressing {len(pngs)} PNG files (from git HEAD)...", flush=True)
    pb, pa, pc = run_parallel(compress_one_png, pngs, WORKERS, "PNG")
    print(f"  PNG:   {pb/1048576:.1f} -> {pa/1048576:.1f} MiB ({pc} updated)", flush=True)

    oggs = sorted({p for r in ASSET_ROOTS if r.exists() for p in r.rglob("*.ogg")}, key=lambda x: x.stat().st_size, reverse=True)
    print(f"\n[4/5] Re-encoding {len(oggs)} OGG files (from git HEAD)...", flush=True)
    ob, oa, oc = run_parallel(compress_one_ogg, oggs, WORKERS, "OGG")
    print(f"  OGG:   {ob/1048576:.1f} -> {oa/1048576:.1f} MiB ({oc} updated)", flush=True)

    mp4s = sorted({p for r in ASSET_ROOTS if r.exists() for p in r.rglob("*.mp4")}, key=lambda x: x.stat().st_size, reverse=True)
    print(f"\n[5/5] Re-encoding {len(mp4s)} MP4 files (from git HEAD)...", flush=True)
    mb, ma, mc = run_parallel(compress_one_mp4, mp4s, max(2, WORKERS // 2), "MP4")
    print(f"  MP4:   {mb/1048576:.1f} -> {ma/1048576:.1f} MiB ({mc} updated)", flush=True)

    final_bytes = total_assets_bytes()
    est_nro_mib = final_bytes / 1048576 + 64.5
    print("\n=== SUMMARY ===", flush=True)
    print(f"Assets: {init_bytes/1048576:.1f} MiB -> {final_bytes/1048576:.1f} MiB (saved {(init_bytes-final_bytes)/1048576:.1f} MiB)", flush=True)
    print(f"Estimated ImpostorLegacy.nro: ~{est_nro_mib:.1f} MiB (~{est_nro_mib*1.048576:.1f} MB decimal)", flush=True)
    print(f"Elapsed: {time.time() - t_start:.1f}s", flush=True)
    return 0


if __name__ == "__main__":
    sys.exit(main())
