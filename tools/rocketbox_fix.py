#!/usr/bin/env python3
"""
rocketbox-fix.py — ينزّل أفاتارات Rocketbox كاملة بالتكستشر ويحوّلها GLB ملوّنة،
ثم يستبدل اللي في المشروع (ويحفظ القديم) ويعمل commit + push.

التشغيل (من جذر مشروع اللعبة):
    python3 rocketbox-fix.py --dry-run          # معاينة: يجرب 2 أفاتار فقط
    python3 rocketbox-fix.py                    # تنفيذ كامل + commit + push
    python3 rocketbox-fix.py --no-push          # تنفيذ بدون push
    python3 rocketbox-fix.py --limit 5          # أول 5 أفاتار فقط (للتجربة)

المتطلبات: python3 (stdlib) + Pillow أو ImageMagick + git. مفيش clone للريبو:
كل ملف بيتنزّل من raw.githubusercontent.com.
"""

import argparse
import base64
import io
import json
import os
import shutil
import struct
import subprocess
import sys
import tempfile
import urllib.request

REPO = "microsoft/Microsoft-Rocketbox"
BRANCH = "master"
RAW = f"https://raw.githubusercontent.com/{REPO}/{BRANCH}/"
TREE_API = f"https://api.github.com/repos/{REPO}/git/trees/{BRANCH}?recursive=1"
FBX2GLTF_URL = "https://github.com/facebookincubator/FBX2glTF/releases/download/v0.9.7/FBX2glTF-linux-x64"
TEX_SIZE = 512
UA = {"User-Agent": "rocketbox-fix/1.0"}


def fetch(url, dest=None, timeout=120):
    req = urllib.request.Request(url, headers=UA)
    with urllib.request.urlopen(req, timeout=timeout) as r:
        data = r.read()
    if dest:
        with open(dest, "wb") as f:
            f.write(data)
        return len(data)
    return data


def ensure_fbx2gltf(workdir):
    exe = os.path.join(workdir, "FBX2glTF")
    if os.path.exists(exe):
        return exe
    print("→ تنزيل FBX2glTF 0.9.7 …")
    fetch(FBX2GLTF_URL, exe)
    os.chmod(exe, 0o755)
    out = subprocess.run([exe, "--version"], capture_output=True, text=True).stdout
    print("  ", out.strip().splitlines()[0] if out.strip() else "FBX2glTF جاهز")
    return exe


def tga_to_png(tga_path, size=TEX_SIZE):
    try:
        from PIL import Image
        im = Image.open(tga_path).convert("RGB")
        if max(im.size) > size:
            im = im.resize((size, size), Image.LANCZOS)
        buf = io.BytesIO()
        im.save(buf, format="PNG", optimize=True)
        return buf.getvalue()
    except ImportError:
        pass
    # fallback: ImageMagick
    out = tga_path + ".png"
    subprocess.run(["convert", tga_path, "-resize", f"{size}x{size}", out], check=True)
    data = open(out, "rb").read()
    os.remove(out)
    return data


def read_glb(path):
    data = open(path, "rb").read()
    off = 12
    js = None
    binc = b""
    while off < len(data):
        clen, ctype = struct.unpack("<II", data[off:off + 8])
        payload = data[off + 8:off + 8 + clen]
        if ctype == 0x4E4F534A:
            js = json.loads(payload)
        elif ctype == 0x004E4942:
            binc = payload
        off += 8 + clen
    return js, binc


def write_glb(path, js, binc):
    jb = json.dumps(js, separators=(",", ":")).encode()
    jb += b" " * ((4 - len(jb) % 4) % 4)
    bb = binc + b"\x00" * ((4 - len(binc) % 4) % 4)
    total = 12 + 8 + len(jb) + (8 + len(bb) if bb else 0)
    out = bytearray()
    out += struct.pack("<III", 0x46546C67, 2, total)
    out += struct.pack("<II", len(jb), 0x4E4F534A) + jb
    if bb:
        out += struct.pack("<II", len(bb), 0x004E4942) + bb
    open(path, "wb").write(bytes(out))


def inject_textures(glb_path, png_by_material):
    js, binc = read_glb(glb_path)
    if js is None:
        return 0
    imgs = js.get("images", [])
    texs = js.get("textures", [])
    patched = 0
    for m in js.get("materials", []):
        mname = (m.get("name") or "").lower()
        bt = m.get("pbrMetallicRoughness", {}).get("baseColorTexture")
        if not bt:
            continue
        ti = bt.get("index")
        if ti is None or ti >= len(texs):
            continue
        src = texs[ti].get("source")
        if src is None or src >= len(imgs):
            continue
        hit = None
        for key, png in png_by_material.items():
            k = key.lower()
            if k == mname or k.startswith(mname) or mname.startswith(k):
                hit = png
                break
        if hit is None:
            continue
        imgs[src] = {"uri": "data:image/png;base64," + base64.b64encode(hit).decode(), "mimeType": "image/png"}
        patched += 1
    if not js.get("materials"):
        body = None
        for key in sorted(png_by_material):
            if "body" in key.lower() and "color" in key.lower():
                body = png_by_material[key]
                break
        if body is None and png_by_material:
            body = png_by_material[sorted(png_by_material)[0]]
        if body is not None:
            imgs.append({"uri": "data:image/png;base64," + base64.b64encode(body).decode(), "mimeType": "image/png"})
            texs.append({"source": len(imgs) - 1, "sampler": 0})
            js["images"] = imgs
            js["textures"] = texs
            js.setdefault("samplers", [{"magFilter": 9729, "minFilter": 9987, "wrapS": 10497, "wrapT": 10497}])
            js["materials"] = [{"name": "body", "pbrMetallicRoughness": {
                "baseColorTexture": {"index": len(texs) - 1},
                "metallicFactor": 0.0, "roughnessFactor": 0.9}}]
            for mesh in js.get("meshes", []):
                for prim in mesh.get("primitives", []):
                    prim["material"] = 0
            patched += 1
    if patched:
        write_glb(glb_path, js, binc)
    return patched


def verify(glb_path):
    js, _ = read_glb(glb_path)
    if not js:
        return 0, 0
    imgs = js.get("images", [])
    real = sum(1 for i in imgs if len(i.get("uri", "")) > 1000)
    texs = js.get("textures", [])
    mats_ok = 0
    for m in js.get("materials", []):
        bt = m.get("pbrMetallicRoughness", {}).get("baseColorTexture")
        if not bt:
            continue
        ti = bt.get("index")
        if ti is None or ti >= len(texs):
            continue
        src = texs[ti].get("source")
        if src is not None and src < len(imgs) and len(imgs[src].get("uri", "")) > 1000:
            mats_ok += 1
    return real, mats_ok


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--dry-run", action="store_true")
    ap.add_argument("--no-push", action="store_true")
    ap.add_argument("--limit", type=int, default=0)
    ap.add_argument("--size", type=int, default=TEX_SIZE)
    args = ap.parse_args()

    root = os.getcwd()
    if not os.path.isdir(os.path.join(root, "models")):
        sys.exit(f"مش جذر مشروع (مفيش models/): {root}")

    work = tempfile.mkdtemp(prefix="rbfix-")
    print("workdir:", work)
    exe = ensure_fbx2gltf(work)

    print("→ قراءة شجرة الريبو …")
    tree = json.loads(fetch(TREE_API))
    paths = [x["path"] for x in tree.get("tree", [])]
    tex, fbx = {}, {}
    for p in paths:
        low = p.lower()
        if low.endswith(".tga") and "color" in low and "normal" not in low and "specular" not in low:
            parts = p.split("/")
            if len(parts) >= 6 and parts[0] == "Assets" and parts[1] == "Avatars":
                tex.setdefault(parts[3], []).append(p)
        elif low.endswith(".fbx") and "/export/" in low:
            name = os.path.basename(p)
            if name.endswith("_facial.fbx"):
                continue
            fbx[name[:-4]] = p

    avatars = sorted(set(tex) & set(fbx))
    if args.limit:
        avatars = avatars[:args.limit]
    print(f"avatars: {len(avatars)}")

    out_dir = os.path.join(work, "glb")
    os.makedirs(out_dir, exist_ok=True)
    ok = 0
    fail = []

    for i, av in enumerate(avatars, 1):
        wd = os.path.join(work, av)
        os.makedirs(wd, exist_ok=True)
        try:
            fetch(RAW + fbx[av], os.path.join(wd, av + ".fbx"))
        except Exception as e:
            fail.append((av, f"fbx: {e}"))
            continue
        pngs = {}
        for p in tex[av]:
            fn = os.path.basename(p)
            tp = os.path.join(wd, fn)
            try:
                fetch(RAW + p, tp)
                td = os.path.join(wd, "Textures")
                os.makedirs(td, exist_ok=True)
                try:
                    shutil.copy2(tp, os.path.join(td, fn))
                except Exception:
                    pass
                pngs[fn.rsplit(".", 1)[0]] = tga_to_png(tp, args.size)
            except Exception as e:
                pass
        subprocess.run([exe, "-b", "-i", os.path.join(wd, av + ".fbx"), "-o", os.path.join(out_dir, av)],
                       capture_output=True)
        glb = os.path.join(out_dir, av + ".glb")
        if not os.path.exists(glb):
            fail.append((av, "no glb"))
            continue
        inject_textures(glb, pngs)
        real, mats_ok = verify(glb)
        if real > 0 and mats_ok > 0:
            ok += 1
        else:
            fail.append((av, f"no tex (real={real}, mats={mats_ok})"))
        shutil.rmtree(wd, ignore_errors=True)
        if i % 10 == 0:
            print(f"  {i}/{len(avatars)} ok={ok} fail={len(fail)}")

    print(f"RB total={len(avatars)} with_tex={ok} missing_tex={len(fail)}")
    for f in fail[:10]:
        print("  FAIL", f)

    if args.dry_run:
        print("dry-run: مفيش نسخ ولا commit. الملفات في:", out_dir)
        return

    dst = os.path.join(root, "models/char/rocketbox")
    old = os.path.join(root, "addons-unused/unlicensed/models/char/rocketbox-notexture")
    os.makedirs(old, exist_ok=True)
    if os.path.isdir(dst):
        for f in os.listdir(dst):
            if f.endswith(".glb"):
                shutil.move(os.path.join(dst, f), os.path.join(old, f))
    os.makedirs(dst, exist_ok=True)
    n = 0
    for f in os.listdir(out_dir):
        if f.endswith(".glb"):
            shutil.copy2(os.path.join(out_dir, f), os.path.join(dst, f))
            n += 1
    print(f"copied {n} glb -> {dst}")

    for f in os.listdir(dst):
        if f.endswith(".glb.import"):
            os.remove(os.path.join(dst, f))

    subprocess.run(["git", "add", "-A"], cwd=root)
    msg = f"rocketbox: {n} avatars re-exported with embedded 512px textures (with_tex={ok}, missing={len(fail)})"
    subprocess.run(["git", "commit", "-m", msg], cwd=root)
    if not args.no_push:
        subprocess.run(["git", "push"], cwd=root)
    print("done.")


if __name__ == "__main__":
    main()
