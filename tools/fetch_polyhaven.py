#!/usr/bin/env python3
"""Download CC0 HDRIs, PBR textures, and 3D glTF/GLB models from Poly Haven API.

Automatically records CC0 provenance in assets/LICENSES.md for hackathon compliance.
"""

import argparse
import json
from pathlib import Path
import urllib.request

UA = "pkson-asset-fetcher/1.0 (+https://github.com/rikfish163-rgb/pkson)"


def api_get(url: str) -> dict:
    req = urllib.request.Request(url, headers={"User-Agent": UA})
    with urllib.request.urlopen(req, timeout=30) as resp:
        return json.loads(resp.read().decode("utf-8"))


def download_file(url: str, dest: Path) -> None:
    dest.parent.mkdir(parents=True, exist_ok=True)
    if dest.exists() and dest.stat().st_size > 0:
        print(f"  [skip] {dest} already exists")
        return
    req = urllib.request.Request(url, headers={"User-Agent": UA})
    with urllib.request.urlopen(req, timeout=60) as resp, open(dest, "wb") as f:
        while True:
            chunk = resp.read(1024 * 128)
            if not chunk:
                break
            f.write(chunk)
    print(f"  [ok]   {dest} ({dest.stat().st_size // 1024} KB)")


def fetch_hdri(asset_id: str, out_dir: Path, res: str = "2k") -> list[Path]:
    files = api_get(f"https://api.polyhaven.com/files/{asset_id}")
    hdri_node = files.get("hdri", {})
    pick_res = res if res in hdri_node else next(iter(hdri_node.keys()))
    fmt_node = hdri_node[pick_res]
    fmt = "hdr" if "hdr" in fmt_node else "exr"
    url = fmt_node[fmt]["url"]
    dest = out_dir / f"{asset_id}_{pick_res}.{fmt}"
    download_file(url, dest)
    return [dest]


def fetch_texture(asset_id: str, out_dir: Path, res: str = "1k") -> list[Path]:
    files = api_get(f"https://api.polyhaven.com/files/{asset_id}")
    target_dir = out_dir / asset_id
    saved = []
    # Prefer diffuse, OpenGL normal, roughness, AO
    for map_key in ("Diffuse", "nor_gl", "Rough", "AO"):
        if map_key not in files:
            continue
        node = files[map_key]
        pick_res = res if res in node else next(iter(node.keys()))
        fmt_node = node[pick_res]
        fmt = "jpg" if "jpg" in fmt_node else ("png" if "png" in fmt_node else next(iter(fmt_node.keys())))
        url = fmt_node[fmt]["url"]
        dest = target_dir / f"{asset_id}_{map_key.lower()}_{pick_res}.{fmt}"
        download_file(url, dest)
        saved.append(dest)
    return saved


def fetch_model(asset_id: str, out_dir: Path, res: str = "1k") -> list[Path]:
    files = api_get(f"https://api.polyhaven.com/files/{asset_id}")
    fmt_key = None
    for candidate in ("gltf", "blend", "fbx"):
        if files.get(candidate):
            fmt_key = candidate
            break
    if not fmt_key:
        raise RuntimeError(f"No supported 3D format found for {asset_id}: {list(files.keys())}")
    fmt_root = files[fmt_key]
    pick_res = res if res in fmt_root else next(iter(fmt_root.keys()))
    entry = fmt_root[pick_res][fmt_key]
    target_dir = out_dir / asset_id
    saved = []

    main_url = entry["url"]
    main_name = Path(main_url).name
    main_dest = target_dir / main_name
    download_file(main_url, main_dest)
    saved.append(main_dest)

    for rel_path, info in entry.get("include", {}).items():
        dest = target_dir / rel_path
        download_file(info["url"], dest)
        saved.append(dest)
    return saved


def append_license(licenses_path: Path, asset_type: str, asset_id: str, res: str) -> None:
    licenses_path.parent.mkdir(parents=True, exist_ok=True)
    if not licenses_path.exists():
        licenses_path.write_text(
            "# 开源与第三方素材来源清单（CC0 商用合规）\n\n"
            "| 类型 | 资产 ID | 分辨率 | 来源 | 协议 |\n"
            "| :--- | :--- | :--- | :--- | :--- |\n",
            encoding="utf-8",
        )
    content = licenses_path.read_text(encoding="utf-8")
    row = f"| {asset_type} | `{asset_id}` | {res} | https://polyhaven.com/a/{asset_id} | CC0 1.0 |\n"
    if f"`{asset_id}`" not in content:
        with open(licenses_path, "a", encoding="utf-8") as f:
            f.write(row)


def main() -> None:
    parser = argparse.ArgumentParser(description="Fetch CC0 assets from Poly Haven.")
    parser.add_argument("kind", choices=["hdri", "texture", "model"], help="Asset kind")
    parser.add_argument("ids", nargs="+", help="Poly Haven asset IDs")
    parser.add_argument("--res", default="1k", help="Resolution (1k, 2k, 4k)")
    parser.add_argument("--assets-root", type=Path, default=Path("assets"), help="Assets root directory")
    args = parser.parse_args()

    subdir_map = {"hdri": "hdris", "texture": "textures", "model": "models"}
    out_dir = args.assets_root / subdir_map[args.kind]
    licenses_path = args.assets_root / "LICENSES.md"

    for asset_id in args.ids:
        print(f"Fetching {args.kind}: {asset_id} ({args.res})")
        if args.kind == "hdri":
            fetch_hdri(asset_id, out_dir, args.res)
        elif args.kind == "texture":
            fetch_texture(asset_id, out_dir, args.res)
        else:
            fetch_model(asset_id, out_dir, args.res)
        append_license(licenses_path, args.kind, asset_id, args.res)


if __name__ == "__main__":
    main()
