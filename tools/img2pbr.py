#!/usr/bin/env pkson-3d-python
"""Convert a 2D image (e.g. from Banana 3 / GPT-Image) into Godot-ready PBR maps.

Generates:
  - <stem>_albedo.png    (seamless optional, resized to target)
  - <stem>_normal.png    (OpenGL tangent-space normal map, Y+ up for Godot 4)
  - <stem>_roughness.png (estimated micro-roughness map)
  - <stem>_ao.png        (cavity ambient occlusion map)

Usage:
  ~/.local/share/pkson-3d-tools/bin/python tools/img2pbr.py input.png -o assets/textures/custom --size 1024 --seamless
"""

import argparse
from pathlib import Path
import cv2
import numpy as np
from PIL import Image


def make_seamless(img: np.ndarray, blend_ratio: float = 0.2) -> np.ndarray:
    """Make an image tileable by rolling half-period and cosine-blending seams."""
    h, w = img.shape[:2]
    rolled = np.roll(np.roll(img, h // 2, axis=0), w // 2, axis=1)

    y = np.linspace(-1.0, 1.0, h, dtype=np.float32)
    x = np.linspace(-1.0, 1.0, w, dtype=np.float32)
    wy = np.clip((1.0 - np.abs(y)) / max(blend_ratio, 1e-4), 0.0, 1.0)
    wx = np.clip((1.0 - np.abs(x)) / max(blend_ratio, 1e-4), 0.0, 1.0)
    wy = 0.5 - 0.5 * np.cos(np.pi * wy)
    wx = 0.5 - 0.5 * np.cos(np.pi * wx)
    mask = (wy[:, None] * wx[None, :])[..., None]

    blended = img.astype(np.float32) * mask + rolled.astype(np.float32) * (1.0 - mask)
    return np.clip(blended, 0, 255).astype(np.uint8)


def generate_pbr_maps(
    src_path: Path,
    out_dir: Path,
    size: int = 1024,
    strength: float = 2.0,
    roughness_base: float = 0.65,
    roughness_contrast: float = 0.25,
    seamless: bool = False,
) -> dict[str, Path]:
    out_dir.mkdir(parents=True, exist_ok=True)
    stem = src_path.stem

    pil_img = Image.open(src_path).convert("RGB")
    if size > 0:
        pil_img = pil_img.resize((size, size), Image.Resampling.LANCZOS)
    rgb = np.array(pil_img, dtype=np.uint8)

    if seamless:
        rgb = make_seamless(rgb)

    # Luminance height proxy (0..1)
    gray = cv2.cvtColor(rgb, cv2.COLOR_RGB2GRAY).astype(np.float32) / 255.0
    # Slight blur to reduce high-frequency JPEG/diffusion noise in normals
    height = cv2.GaussianBlur(gray, (3, 3), 0.6)

    # Tangent-space OpenGL normal map (Godot 4 expects OpenGL Y+ normal maps)
    dx = cv2.Sobel(height, cv2.CV_32F, 1, 0, ksize=3) * strength
    dy = cv2.Sobel(height, cv2.CV_32F, 0, 1, ksize=3) * strength
    nx = -dx
    ny = dy  # OpenGL Y+ convention
    nz = np.ones_like(height, dtype=np.float32)
    norm = np.sqrt(nx * nx + ny * ny + nz * nz) + 1e-6
    nx /= norm
    ny /= norm
    nz /= norm
    normal_rgb = np.stack([(nx * 0.5 + 0.5), (ny * 0.5 + 0.5), (nz * 0.5 + 0.5)], axis=-1)
    normal_u8 = np.clip(normal_rgb * 255.0, 0, 255).astype(np.uint8)

    # Roughness map: smoother on bright highlights, rougher in dark crevices
    local_mean = cv2.GaussianBlur(gray, (0, 0), max(size / 64.0, 2.0))
    detail = gray - local_mean
    roughness = np.clip(roughness_base - detail * roughness_contrast * 2.0, 0.12, 0.98)
    rough_u8 = np.clip(roughness * 255.0, 0, 255).astype(np.uint8)

    # Cavity AO map
    blur_wide = cv2.GaussianBlur(gray, (0, 0), max(size / 32.0, 4.0))
    cavity = np.clip(1.0 + (gray - blur_wide) * 1.4, 0.35, 1.0)
    ao_u8 = np.clip(cavity * 255.0, 0, 255).astype(np.uint8)

    outputs = {
        "albedo": out_dir / f"{stem}_albedo.png",
        "normal": out_dir / f"{stem}_normal.png",
        "roughness": out_dir / f"{stem}_roughness.png",
        "ao": out_dir / f"{stem}_ao.png",
    }
    Image.fromarray(rgb, mode="RGB").save(outputs["albedo"], optimize=True)
    Image.fromarray(normal_u8, mode="RGB").save(outputs["normal"], optimize=True)
    Image.fromarray(rough_u8, mode="L").save(outputs["roughness"], optimize=True)
    Image.fromarray(ao_u8, mode="L").save(outputs["ao"], optimize=True)
    return outputs


def main() -> None:
    parser = argparse.ArgumentParser(description="Generate Godot 4 PBR maps from a 2D image.")
    parser.add_argument("input", type=Path, help="Input 2D image path")
    parser.add_argument("-o", "--out-dir", type=Path, required=True, help="Output directory")
    parser.add_argument("--size", type=int, default=1024, help="Output square resolution (default: 1024)")
    parser.add_argument("--strength", type=float, default=2.0, help="Normal map strength (default: 2.0)")
    parser.add_argument("--roughness", type=float, default=0.68, help="Base roughness 0..1 (default: 0.68)")
    parser.add_argument("--seamless", action="store_true", help="Make output tileable")
    args = parser.parse_args()

    out = generate_pbr_maps(
        src_path=args.input,
        out_dir=args.out_dir,
        size=args.size,
        strength=args.strength,
        roughness_base=args.roughness,
        seamless=args.seamless,
    )
    for k, v in out.items():
        print(f"  [{k}] {v}")


if __name__ == "__main__":
    main()
