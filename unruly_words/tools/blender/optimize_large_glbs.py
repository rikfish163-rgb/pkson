#!/usr/bin/env python3
"""Safely slim large (>1.5MB) .glb files by re-encoding embedded textures
(opaque PNG / heavy JPEG -> crisp JPEG q=82, max 1024 for hero desk/window_frame,
max 512 for medium props) and running `gltfpack -kn -noq` to preserve all node names.
"""
import io
import json
import os
import shutil
import struct
import subprocess
import sys
from PIL import Image

MODELS_DIR = "/home/dianrobot/pkson/unruly_words/assets/models"
GLTFPACK = "/home/dianrobot/.local/bin/gltfpack"

TARGETS = {
    "window_frame": 1024,
    "desk": 1024,
    "potted_plant": 512,
    "soul_journal": 512,
    "book_stack": 512,
    "lamp": 512,
    "alarm_clock": 512,
    "cardboard_box": 512,
}


def has_real_alpha(img: Image.Image) -> bool:
    if img.mode in ("RGBA", "LA") or (img.mode == "P" and "transparency" in img.info):
        rgba = img.convert("RGBA")
        lo, hi = rgba.getchannel("A").getextrema()
        return lo < 250
    return False


def reencode_glb_textures(in_path: str, out_path: str, max_dim: int, quality: int = 82):
    with open(in_path, "rb") as f:
        magic, version, total_len = struct.unpack("<4sII", f.read(12))
        assert magic == b"glTF" and version == 2
        json_len, json_type = struct.unpack("<II", f.read(8))
        assert json_type == 0x4E4F534A
        gltf = json.loads(f.read(json_len).decode("utf-8"))
        bin_len, bin_type = struct.unpack("<II", f.read(8))
        assert bin_type == 0x004E4942
        bin_data = f.read(bin_len)

    images = gltf.get("images", [])
    bvs = gltf.get("bufferViews", [])
    img_bv_indices = {im["bufferView"]: idx for idx, im in enumerate(images) if "bufferView" in im}

    new_bin = bytearray()
    for bv_idx, bv in enumerate(bvs):
        offset = bv.get("byteOffset", 0)
        length = bv["byteLength"]
        raw = bin_data[offset : offset + length]

        if bv_idx in img_bv_indices:
            im_obj = images[img_bv_indices[bv_idx]]
            try:
                pil_im = Image.open(io.BytesIO(raw))
                w, h = pil_im.size
                if max(w, h) > max_dim:
                    scale = max_dim / float(max(w, h))
                    pil_im = pil_im.resize(
                        (max(1, int(round(w * scale))), max(1, int(round(h * scale)))),
                        Image.Resampling.LANCZOS,
                    )
                buf = io.BytesIO()
                if has_real_alpha(pil_im):
                    pil_im.save(buf, format="PNG", optimize=True)
                    im_obj["mimeType"] = "image/png"
                else:
                    pil_im.convert("RGB").save(buf, format="JPEG", quality=quality, optimize=True)
                    im_obj["mimeType"] = "image/jpeg"
                encoded = buf.getvalue()
                if len(encoded) < len(raw):
                    raw = encoded
            except Exception as e:
                print(f"  [warn] skip image bv {bv_idx}: {e}")

        # 4-byte align
        while len(new_bin) % 4 != 0:
            new_bin.append(0)
        bv["byteOffset"] = len(new_bin)
        bv["byteLength"] = len(raw)
        new_bin.extend(raw)

    while len(new_bin) % 4 != 0:
        new_bin.append(0)

    if gltf.get("buffers"):
        gltf["buffers"][0]["byteLength"] = len(new_bin)

    json_bytes = json.dumps(gltf, separators=(",", ":"), ensure_ascii=False).encode("utf-8")
    while len(json_bytes) % 4 != 0:
        json_bytes += b" "

    total_out = 12 + 8 + len(json_bytes) + 8 + len(new_bin)
    with open(out_path, "wb") as f:
        f.write(struct.pack("<4sII", b"glTF", 2, total_out))
        f.write(struct.pack("<II", len(json_bytes), 0x4E4F534A))
        f.write(json_bytes)
        f.write(struct.pack("<II", len(new_bin), 0x004E4942))
        f.write(new_bin)


def main():
    before_total = 0
    after_total = 0
    for name, max_dim in TARGETS.items():
        path = os.path.join(MODELS_DIR, f"{name}.glb")
        if not os.path.isfile(path):
            continue
        orig_sz = os.path.getsize(path)
        before_total += orig_sz
        tmp1 = f"/tmp/{name}_tex.glb"
        tmp2 = f"/tmp/{name}_pack.glb"
        reencode_glb_textures(path, tmp1, max_dim=max_dim, quality=82)
        final_src = tmp1
        if os.path.isfile(GLTFPACK):
            res = subprocess.run([GLTFPACK, "-i", tmp1, "-o", tmp2, "-kn", "-noq"], capture_output=True)
            if res.returncode == 0 and os.path.isfile(tmp2) and os.path.getsize(tmp2) <= os.path.getsize(tmp1):
                final_src = tmp2
        shutil.copy2(final_src, path)
        new_sz = os.path.getsize(path)
        after_total += new_sz
        print(f"{name:<16} {orig_sz/1024:>7.1f}K -> {new_sz/1024:>7.1f}K  ({100.0*(1.0 - new_sz/orig_sz):.1f}% saved)")
        for t in (tmp1, tmp2):
            if os.path.exists(t):
                os.remove(t)
    print(f"Total 8 large GLBs: {before_total/1024/1024:.2f}MB -> {after_total/1024/1024:.2f}MB")


if __name__ == "__main__":
    main()
