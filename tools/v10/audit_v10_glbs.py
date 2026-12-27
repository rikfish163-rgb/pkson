#!/usr/bin/env python3
"""v10.0 GLB Structural, Size, AABB, Material & Preview Auditor.

Pure-Python (stdlib + numpy + Pillow) glTF 2.0 Binary (.glb) auditor for
`game/assets/models/v10/*.glb` in 《给明天留一份》 v10.0 Studio.

Validates per-GLB:
  - Binary GLB 2.0 header (magic, version == 2, exact file length, JSON/BIN chunks)
  - File size budget (default <= 12.0 MB, non-empty)
  - Scene/node/mesh/primitive integrity & triangle/vertex counts
  - Material presence & valid material indices
  - Embedded texture/image bufferView integrity (no broken external URIs)
  - World-space AABB computed across node hierarchy (finite, non-degenerate, bounded)
  - Optional orthographic preview PNG + contact sheet generation (`--preview-dir`)

Exit codes:
  0 — all discovered GLBs pass (or 0 discovered without `--strict-expected`), or `--self-test` passes
  1 — one or more GLBs fail audit, `--strict-expected` count unmet, or `--self-test` fails
"""

from __future__ import annotations

import argparse
import json
import math
import struct
import sys
import tempfile
from dataclasses import asdict, dataclass, field
from pathlib import Path
from typing import Any

import numpy as np

try:
    from PIL import Image, ImageDraw
except ImportError:  # pragma: no cover - Pillow is installed in studio env
    Image = None  # type: ignore[assignment]
    ImageDraw = None  # type: ignore[assignment]


GLB_MAGIC = b"glTF"
GLB_VERSION = 2
CHUNK_TYPE_JSON = 0x4E4F534A  # b"JSON"
CHUNK_TYPE_BIN = 0x004E4942   # b"BIN\0"

COMPONENT_TYPE_INFO: dict[int, tuple[str, int]] = {
    5120: ("<b", 1),  # BYTE
    5121: ("<B", 1),  # UNSIGNED_BYTE
    5122: ("<h", 2),  # SHORT
    5123: ("<H", 2),  # UNSIGNED_SHORT
    5125: ("<I", 4),  # UNSIGNED_INT
    5126: ("<f", 4),  # FLOAT
}

ACCESSOR_TYPE_COMPONENTS: dict[str, int] = {
    "SCALAR": 1,
    "VEC2": 2,
    "VEC3": 3,
    "VEC4": 4,
    "MAT2": 4,
    "MAT3": 9,
    "MAT4": 16,
}

REPO_ROOT = Path(__file__).resolve().parents[2]
DEFAULT_MODELS_DIR = REPO_ROOT / "game" / "assets" / "models" / "v10"
DEFAULT_EXPECTED_COUNT = 35


@dataclass
class GLBAuditResult:
    file: str
    relative_path: str
    status: str = "PASS"
    size_bytes: int = 0
    size_kb: float = 0.0
    gltf_version: str = ""
    generator: str = ""
    scene_count: int = 0
    node_count: int = 0
    mesh_count: int = 0
    primitive_count: int = 0
    material_count: int = 0
    texture_count: int = 0
    image_count: int = 0
    vertex_count: int = 0
    triangle_count: int = 0
    aabb_min: list[float] = field(default_factory=list)
    aabb_max: list[float] = field(default_factory=list)
    aabb_size: list[float] = field(default_factory=list)
    max_extent_m: float = 0.0
    bottom_y_m: float = 0.0
    preview_path: str = ""
    warnings: list[str] = field(default_factory=list)
    errors: list[str] = field(default_factory=list)


def _quat_to_mat4(q: list[float]) -> np.ndarray:
    x, y, z, w = float(q[0]), float(q[1]), float(q[2]), float(q[3])
    n = math.sqrt(x * x + y * y + z * z + w * w)
    if n > 1e-12:
        x, y, z, w = x / n, y / n, z / n, w / n
    xx, yy, zz = x * x, y * y, z * z
    xy, xz, yz = x * y, x * z, y * z
    wx, wy, wz = w * x, w * y, w * z
    return np.array(
        [
            [1.0 - 2.0 * (yy + zz), 2.0 * (xy - wz), 2.0 * (xz + wy), 0.0],
            [2.0 * (xy + wz), 1.0 - 2.0 * (xx + zz), 2.0 * (yz - wx), 0.0],
            [2.0 * (xz - wy), 2.0 * (yz + wx), 1.0 - 2.0 * (xx + yy), 0.0],
            [0.0, 0.0, 0.0, 1.0],
        ],
        dtype=np.float64,
    )


def _node_local_matrix(node: dict[str, Any]) -> np.ndarray:
    if "matrix" in node and isinstance(node["matrix"], list) and len(node["matrix"]) == 16:
        # glTF matrices are column-major
        return np.array(node["matrix"], dtype=np.float64).reshape((4, 4), order="F")
    t = node.get("translation", [0.0, 0.0, 0.0])
    r = node.get("rotation", [0.0, 0.0, 0.0, 1.0])
    s = node.get("scale", [1.0, 1.0, 1.0])
    mat_t = np.eye(4, dtype=np.float64)
    mat_t[0, 3], mat_t[1, 3], mat_t[2, 3] = float(t[0]), float(t[1]), float(t[2])
    mat_r = _quat_to_mat4(r)
    mat_s = np.diag([float(s[0]), float(s[1]), float(s[2]), 1.0])
    return mat_t @ mat_r @ mat_s


def _compute_world_matrices(gltf: dict[str, Any]) -> dict[int, np.ndarray]:
    nodes: list[dict[str, Any]] = gltf.get("nodes", [])
    if not nodes:
        return {}

    world_mats: dict[int, np.ndarray] = {}
    child_set: set[int] = set()
    for node in nodes:
        for ch in node.get("children", []):
            child_set.add(int(ch))

    roots: list[int] = []
    scenes = gltf.get("scenes", [])
    default_scene = gltf.get("scene", 0)
    if isinstance(scenes, list) and 0 <= default_scene < len(scenes):
        roots = [int(i) for i in scenes[default_scene].get("nodes", [])]
    if not roots:
        roots = [i for i in range(len(nodes)) if i not in child_set]

    visited: set[int] = set()

    def walk(idx: int, parent_mat: np.ndarray) -> None:
        if idx < 0 or idx >= len(nodes) or idx in visited:
            return
        visited.add(idx)
        mat = parent_mat @ _node_local_matrix(nodes[idx])
        world_mats[idx] = mat
        for ch in nodes[idx].get("children", []):
            walk(int(ch), mat)

    ident = np.eye(4, dtype=np.float64)
    for r in roots:
        walk(r, ident)
    for i in range(len(nodes)):
        if i not in visited:
            walk(i, ident)
    return world_mats


def _parse_glb_chunks(raw: bytes) -> tuple[dict[str, Any], bytes]:
    if len(raw) < 12:
        raise ValueError(f"File too small for GLB header ({len(raw)} bytes)")
    magic, version, total_length = struct.unpack_from("<4sII", raw, 0)
    if magic != GLB_MAGIC:
        raise ValueError(f"Invalid GLB magic: {magic!r} (expected b'glTF')")
    if version != GLB_VERSION:
        raise ValueError(f"Unsupported GLB version: {version} (expected 2)")
    if total_length != len(raw):
        raise ValueError(f"GLB header length {total_length} != actual file size {len(raw)}")

    offset = 12
    gltf_json: dict[str, Any] | None = None
    bin_data = b""

    while offset < len(raw):
        if offset + 8 > len(raw):
            raise ValueError(f"Truncated chunk header at byte offset {offset}")
        chunk_len, chunk_type = struct.unpack_from("<II", raw, offset)
        offset += 8
        if offset + chunk_len > len(raw):
            raise ValueError(
                f"Chunk at offset {offset - 8} overflows file ({offset + chunk_len} > {len(raw)})"
            )
        chunk_bytes = raw[offset : offset + chunk_len]
        offset += chunk_len
        if chunk_type == CHUNK_TYPE_JSON and gltf_json is None:
            try:
                gltf_json = json.loads(chunk_bytes.decode("utf-8"))
            except Exception as exc:
                raise ValueError(f"Invalid JSON chunk: {exc}") from exc
        elif chunk_type == CHUNK_TYPE_BIN and not bin_data:
            bin_data = chunk_bytes

    if gltf_json is None or not isinstance(gltf_json, dict):
        raise ValueError("Missing or non-object JSON chunk in GLB")
    return gltf_json, bin_data


def _read_accessor_vec3(
    gltf: dict[str, Any], bin_data: bytes, accessor_idx: int
) -> np.ndarray | None:
    accessors = gltf.get("accessors", [])
    buffer_views = gltf.get("bufferViews", [])
    if not (0 <= accessor_idx < len(accessors)):
        return None
    acc = accessors[accessor_idx]
    if acc.get("type") != "VEC3" or acc.get("componentType") != 5126:
        return None
    bv_idx = acc.get("bufferView")
    if bv_idx is None or not (0 <= bv_idx < len(buffer_views)):
        return None
    bv = buffer_views[bv_idx]
    count = int(acc.get("count", 0))
    if count <= 0:
        return np.zeros((0, 3), dtype=np.float32)

    byte_offset = int(bv.get("byteOffset", 0)) + int(acc.get("byteOffset", 0))
    byte_stride = int(bv.get("byteStride", 0)) or 12
    needed = byte_offset + (count - 1) * byte_stride + 12
    if needed > len(bin_data):
        return None

    if byte_stride == 12:
        arr = np.frombuffer(bin_data, dtype="<f4", count=count * 3, offset=byte_offset)
        return arr.reshape((count, 3)).astype(np.float64)

    pts = np.empty((count, 3), dtype=np.float64)
    for i in range(count):
        pos = byte_offset + i * byte_stride
        pts[i] = struct.unpack_from("<fff", bin_data, pos)
    return pts


def _read_indices(
    gltf: dict[str, Any], bin_data: bytes, accessor_idx: int
) -> np.ndarray | None:
    accessors = gltf.get("accessors", [])
    buffer_views = gltf.get("bufferViews", [])
    if not (0 <= accessor_idx < len(accessors)):
        return None
    acc = accessors[accessor_idx]
    comp_type = int(acc.get("componentType", 0))
    dtype_map = {5121: "<u1", 5123: "<u2", 5125: "<u4"}
    if comp_type not in dtype_map:
        return None
    bv_idx = acc.get("bufferView")
    if bv_idx is None or not (0 <= bv_idx < len(buffer_views)):
        return None
    bv = buffer_views[bv_idx]
    count = int(acc.get("count", 0))
    if count <= 0:
        return np.zeros((0,), dtype=np.int64)
    elem_size = COMPONENT_TYPE_INFO[comp_type][1]
    byte_offset = int(bv.get("byteOffset", 0)) + int(acc.get("byteOffset", 0))
    if byte_offset + count * elem_size > len(bin_data):
        return None
    return np.frombuffer(bin_data, dtype=dtype_map[comp_type], count=count, offset=byte_offset).astype(
        np.int64
    )


def _render_preview_png(
    points: np.ndarray,
    result: GLBAuditResult,
    output_path: Path,
) -> str:
    if Image is None or ImageDraw is None or points.shape[0] == 0:
        return ""
    width, height = 512, 320
    img = Image.new("RGB", (width, height), (28, 25, 24))
    draw = ImageDraw.Draw(img)

    # Subsample points for fast deterministic preview rendering
    max_pts = 8000
    if points.shape[0] > max_pts:
        step = max(1, points.shape[0] // max_pts)
        pts = points[::step]
    else:
        pts = points

    # Isometric projection (yaw 35 deg, pitch 25 deg)
    yaw = math.radians(35.0)
    pitch = math.radians(25.0)
    cy, sy = math.cos(yaw), math.sin(yaw)
    cp, sp = math.cos(pitch), math.sin(pitch)

    center = (pts.min(axis=0) + pts.max(axis=0)) * 0.5
    p = pts - center
    rx = p[:, 0] * cy - p[:, 2] * sy
    rz = p[:, 0] * sy + p[:, 2] * cy
    ry = p[:, 1] * cp - rz * sp
    depth = p[:, 1] * sp + rz * cp

    span = max(float(np.ptp(rx)), float(np.ptp(ry)), 1e-4)
    scale = min(width - 80, height - 110) / span
    px = (rx * scale + width * 0.5).astype(np.int32)
    py = (-ry * scale + (height - 40) * 0.5).astype(np.int32)

    d_min = float(depth.min())
    d_span = max(float(depth.max() - d_min), 1e-5)
    order = np.argsort(depth)
    for idx in order:
        x_i, y_i = int(px[idx]), int(py[idx])
        if 8 <= x_i < width - 8 and 8 <= y_i < height - 56:
            shade = (float(depth[idx]) - d_min) / d_span
            r_c = int(135 + 105 * shade)
            g_c = int(115 + 95 * shade)
            b_c = int(92 + 78 * shade)
            draw.rectangle((x_i, y_i, x_i + 1, y_i + 1), fill=(r_c, g_c, b_c))

    # Footer metadata strip
    draw.rectangle((0, height - 52, width, height), fill=(20, 18, 17))
    status_color = (120, 210, 140) if result.status == "PASS" else (235, 100, 90)
    draw.text((12, height - 46), f"[{result.status}] {result.file}", fill=status_color)
    ext_str = (
        f"{result.aabb_size[0]:.3f}x{result.aabb_size[1]:.3f}x{result.aabb_size[2]:.3f}m"
        if len(result.aabb_size) == 3
        else "n/a"
    )
    draw.text(
        (12, height - 24),
        f"tris={result.triangle_count} mats={result.material_count} size={result.size_kb:.1f}KB aabb={ext_str}",
        fill=(210, 198, 184),
    )

    output_path.parent.mkdir(parents=True, exist_ok=True)
    img.save(output_path)
    return str(output_path)


def _build_contact_sheet(preview_paths: list[Path], out_path: Path) -> str:
    if Image is None or not preview_paths:
        return ""
    imgs = [Image.open(p) for p in preview_paths if p.exists()]
    if not imgs:
        return ""
    cols = min(9, max(4, math.ceil(math.sqrt(len(imgs) * 1.35))))
    rows = math.ceil(len(imgs) / cols)
    tw, th = imgs[0].size
    sheet = Image.new("RGB", (cols * tw, rows * th), (18, 16, 15))
    for i, im in enumerate(imgs):
        sheet.paste(im, ((i % cols) * tw, (i // cols) * th))
        im.close()
    out_path.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(out_path)
    return str(out_path)


def audit_single_glb(
    path: Path,
    base_dir: Path,
    *,
    max_size_mb: float = 12.0,
    max_triangles: int = 150000,
    min_extent_m: float = 0.005,
    max_extent_m: float = 10.0,
    preview_dir: Path | None = None,
) -> GLBAuditResult:
    try:
        rel = str(path.relative_to(base_dir))
    except ValueError:
        rel = path.name

    res = GLBAuditResult(file=path.name, relative_path=rel)
    if not path.is_file():
        res.status = "FAIL"
        res.errors.append(f"File does not exist: {path}")
        return res

    raw = path.read_bytes()
    res.size_bytes = len(raw)
    res.size_kb = round(len(raw) / 1024.0, 2)

    if res.size_bytes < 100:
        res.errors.append(f"File suspiciously tiny ({res.size_bytes} bytes)")
    max_bytes = int(max_size_mb * 1024 * 1024)
    if res.size_bytes > max_bytes:
        res.errors.append(f"File exceeds size budget ({res.size_kb:.1f} KB > {max_size_mb:.1f} MB)")
    elif res.size_bytes > int(5.0 * 1024 * 1024):
        res.warnings.append(f"Large GLB ({res.size_kb:.1f} KB > 5 MB mobile target)")

    try:
        gltf, bin_data = _parse_glb_chunks(raw)
    except ValueError as exc:
        res.status = "FAIL"
        res.errors.append(str(exc))
        return res

    asset = gltf.get("asset", {})
    res.gltf_version = str(asset.get("version", ""))
    res.generator = str(asset.get("generator", ""))
    if not res.gltf_version.startswith("2."):
        res.errors.append(f"Unsupported glTF asset.version: {res.gltf_version!r}")

    scenes = gltf.get("scenes", [])
    nodes = gltf.get("nodes", [])
    meshes = gltf.get("meshes", [])
    materials = gltf.get("materials", [])
    textures = gltf.get("textures", [])
    images = gltf.get("images", [])
    buffer_views = gltf.get("bufferViews", [])
    accessors = gltf.get("accessors", [])

    res.scene_count = len(scenes)
    res.node_count = len(nodes)
    res.mesh_count = len(meshes)
    res.material_count = len(materials)
    res.texture_count = len(textures)
    res.image_count = len(images)

    if res.mesh_count == 0:
        res.errors.append("GLB contains 0 meshes")
    if res.material_count == 0:
        res.errors.append("GLB contains 0 materials")
    if res.node_count == 0:
        res.errors.append("GLB contains 0 nodes")

    # Validate bufferViews stay inside BIN chunk
    for bv_i, bv in enumerate(buffer_views):
        bv_off = int(bv.get("byteOffset", 0))
        bv_len = int(bv.get("byteLength", 0))
        if bv_off < 0 or bv_len < 0 or bv_off + bv_len > len(bin_data):
            res.errors.append(
                f"bufferView[{bv_i}] out of BIN bounds ({bv_off}+{bv_len} > {len(bin_data)})"
            )

    # Validate images are embedded (no broken external file references)
    for img_i, img_obj in enumerate(images):
        uri = img_obj.get("uri")
        if isinstance(uri, str) and not uri.startswith("data:"):
            res.errors.append(f"image[{img_i}] uses external URI {uri!r} instead of embedded bufferView")
        elif "bufferView" in img_obj:
            bv_idx = int(img_obj["bufferView"])
            if not (0 <= bv_idx < len(buffer_views)):
                res.errors.append(f"image[{img_i}] references invalid bufferView {bv_idx}")

    # Traverse nodes referencing meshes and compute world-space AABB + triangle/vertex counts
    world_mats = _compute_world_matrices(gltf)
    mesh_node_pairs: list[tuple[int, np.ndarray]] = []
    for node_i, node in enumerate(nodes):
        if "mesh" in node:
            m_idx = int(node["mesh"])
            if 0 <= m_idx < len(meshes):
                mesh_node_pairs.append((m_idx, world_mats.get(node_i, np.eye(4, dtype=np.float64))))
            else:
                res.errors.append(f"node[{node_i}] references out-of-range mesh {m_idx}")

    if res.mesh_count > 0 and not mesh_node_pairs:
        res.errors.append("Meshes exist in GLB but no node instantiates any mesh")

    aabb_min = np.array([math.inf, math.inf, math.inf], dtype=np.float64)
    aabb_max = np.array([-math.inf, -math.inf, -math.inf], dtype=np.float64)
    preview_point_chunks: list[np.ndarray] = []

    for m_idx, w_mat in mesh_node_pairs:
        mesh = meshes[m_idx]
        primitives = mesh.get("primitives", [])
        if not primitives:
            res.errors.append(f"mesh[{m_idx}] has 0 primitives")
            continue

        for p_i, prim in enumerate(primitives):
            res.primitive_count += 1
            mat_idx = prim.get("material")
            if mat_idx is None:
                res.errors.append(f"mesh[{m_idx}].primitives[{p_i}] has no material assigned")
            elif not (0 <= int(mat_idx) < len(materials)):
                res.errors.append(
                    f"mesh[{m_idx}].primitives[{p_i}] references invalid material {mat_idx}"
                )

            attrs = prim.get("attributes", {})
            pos_idx = attrs.get("POSITION")
            if pos_idx is None or not (0 <= int(pos_idx) < len(accessors)):
                res.errors.append(f"mesh[{m_idx}].primitives[{p_i}] missing valid POSITION accessor")
                continue

            pos_acc = accessors[int(pos_idx)]
            v_count = int(pos_acc.get("count", 0))
            res.vertex_count += v_count

            # Triangle count
            mode = int(prim.get("mode", 4))  # 4 = TRIANGLES
            if "indices" in prim:
                idx_i = int(prim["indices"])
                if 0 <= idx_i < len(accessors):
                    idx_count = int(accessors[idx_i].get("count", 0))
                    if mode == 4:
                        res.triangle_count += idx_count // 3
                    elif mode in (5, 6) and idx_count >= 3:
                        res.triangle_count += idx_count - 2
                else:
                    res.errors.append(f"mesh[{m_idx}].primitives[{p_i}] invalid indices accessor {idx_i}")
            else:
                if mode == 4:
                    res.triangle_count += v_count // 3
                elif mode in (5, 6) and v_count >= 3:
                    res.triangle_count += v_count - 2

            # Read raw vertices for exact world AABB + preview
            pts = _read_accessor_vec3(gltf, bin_data, int(pos_idx))
            if pts is not None and pts.shape[0] > 0:
                if not np.all(np.isfinite(pts)):
                    res.errors.append(f"mesh[{m_idx}].primitives[{p_i}] contains NaN/Inf vertices")
                    continue
                hom = np.hstack([pts, np.ones((pts.shape[0], 1), dtype=np.float64)])
                w_pts = (hom @ w_mat.T)[:, :3]
                aabb_min = np.minimum(aabb_min, w_pts.min(axis=0))
                aabb_max = np.maximum(aabb_max, w_pts.max(axis=0))
                if preview_dir is not None:
                    preview_point_chunks.append(w_pts)
            elif "min" in pos_acc and "max" in pos_acc:
                lo = np.array(pos_acc["min"][:3], dtype=np.float64)
                hi = np.array(pos_acc["max"][:3], dtype=np.float64)
                corners = np.array(
                    [
                        [x, y, z, 1.0]
                        for x in (lo[0], hi[0])
                        for y in (lo[1], hi[1])
                        for z in (lo[2], hi[2])
                    ],
                    dtype=np.float64,
                )
                w_corners = (corners @ w_mat.T)[:, :3]
                aabb_min = np.minimum(aabb_min, w_corners.min(axis=0))
                aabb_max = np.maximum(aabb_max, w_corners.max(axis=0))
            else:
                res.errors.append(f"mesh[{m_idx}].primitives[{p_i}] unreadable POSITION data")

    if res.triangle_count == 0:
        res.errors.append("GLB contains 0 triangles")
    elif res.triangle_count > max_triangles:
        res.errors.append(
            f"Triangle count {res.triangle_count} exceeds budget ({max_triangles})"
        )

    if np.all(np.isfinite(aabb_min)) and np.all(np.isfinite(aabb_max)):
        size = aabb_max - aabb_min
        res.aabb_min = [round(float(v), 4) for v in aabb_min]
        res.aabb_max = [round(float(v), 4) for v in aabb_max]
        res.aabb_size = [round(float(v), 4) for v in size]
        res.max_extent_m = round(float(np.max(size)), 4)
        res.bottom_y_m = round(float(aabb_min[1]), 4)

        if res.max_extent_m < min_extent_m:
            res.errors.append(
                f"AABB max extent {res.max_extent_m:.4f}m < min {min_extent_m:.4f}m (degenerate/tiny)"
            )
        if res.max_extent_m > max_extent_m:
            res.errors.append(
                f"AABB max extent {res.max_extent_m:.4f}m > max {max_extent_m:.4f}m (unnormalized scale)"
            )
        if abs(res.bottom_y_m) > 1.5:
            res.warnings.append(
                f"Bottom Y ({res.bottom_y_m:.3f}m) far from desk origin y=0"
            )
    else:
        res.errors.append("Failed to compute finite world-space AABB")

    res.status = "PASS" if not res.errors else "FAIL"

    if preview_dir is not None and preview_point_chunks:
        all_pts = np.vstack(preview_point_chunks)
        out_png = preview_dir / f"{path.stem}_preview.png"
        res.preview_path = _render_preview_png(all_pts, res, out_png)

    return res


def _build_synthetic_glb(
    *,
    scale: float = 0.2,
    include_material: bool = True,
    include_mesh: bool = True,
) -> bytes:
    """Build a minimal valid glTF 2.0 binary (.glb) cube for `--self-test`."""
    # Unit cube resting on y=0: x,z in [-0.5, 0.5], y in [0, 1]
    s = float(scale)
    verts = np.array(
        [
            [-0.5 * s, 0.0, -0.5 * s],
            [0.5 * s, 0.0, -0.5 * s],
            [0.5 * s, s, -0.5 * s],
            [-0.5 * s, s, -0.5 * s],
            [-0.5 * s, 0.0, 0.5 * s],
            [0.5 * s, 0.0, 0.5 * s],
            [0.5 * s, s, 0.5 * s],
            [-0.5 * s, s, 0.5 * s],
        ],
        dtype="<f4",
    )
    indices = np.array(
        [
            0, 1, 2, 0, 2, 3,
            4, 6, 5, 4, 7, 6,
            0, 4, 5, 0, 5, 1,
            2, 6, 7, 2, 7, 3,
            0, 3, 7, 0, 7, 4,
            1, 5, 6, 1, 6, 2,
        ],
        dtype="<u2",
    )
    v_bytes = verts.tobytes()
    i_bytes = indices.tobytes()
    bin_chunk = v_bytes + i_bytes
    while len(bin_chunk) % 4 != 0:
        bin_chunk += b"\x00"

    gltf: dict[str, Any] = {
        "asset": {"version": "2.0", "generator": "audit_v10_glbs_self_test"},
        "scene": 0,
        "scenes": [{"nodes": [0]}],
        "nodes": [{"name": "TestProp", **({"mesh": 0} if include_mesh else {})}],
        "buffers": [{"byteLength": len(bin_chunk)}],
        "bufferViews": [
            {"buffer": 0, "byteOffset": 0, "byteLength": len(v_bytes), "target": 34962},
            {"buffer": 0, "byteOffset": len(v_bytes), "byteLength": len(i_bytes), "target": 34963},
        ],
        "accessors": [
            {
                "bufferView": 0,
                "componentType": 5126,
                "count": len(verts),
                "type": "VEC3",
                "min": verts.min(axis=0).tolist(),
                "max": verts.max(axis=0).tolist(),
            },
            {
                "bufferView": 1,
                "componentType": 5123,
                "count": len(indices),
                "type": "SCALAR",
            },
        ],
    }
    if include_material:
        gltf["materials"] = [
            {
                "name": "WarmCeramic",
                "pbrMetallicRoughness": {
                    "baseColorFactor": [0.82, 0.72, 0.60, 1.0],
                    "metallicFactor": 0.0,
                    "roughnessFactor": 0.65,
                },
            }
        ]
    if include_mesh:
        prim: dict[str, Any] = {"attributes": {"POSITION": 0}, "indices": 1}
        if include_material:
            prim["material"] = 0
        gltf["meshes"] = [{"name": "TestCubeMesh", "primitives": [prim]}]

    json_bytes = json.dumps(gltf, separators=(",", ":")).encode("utf-8")
    while len(json_bytes) % 4 != 0:
        json_bytes += b" "

    total_len = 12 + 8 + len(json_bytes) + 8 + len(bin_chunk)
    header = struct.pack("<4sII", GLB_MAGIC, GLB_VERSION, total_len)
    j_hdr = struct.pack("<II", len(json_bytes), CHUNK_TYPE_JSON)
    b_hdr = struct.pack("<II", len(bin_chunk), CHUNK_TYPE_BIN)
    return header + j_hdr + json_bytes + b_hdr + bin_chunk


def run_self_test() -> int:
    checks: list[tuple[str, bool, str]] = []
    with tempfile.TemporaryDirectory(prefix="v10_glb_audit_selftest_") as tmp:
        tmp_dir = Path(tmp)
        preview_dir = tmp_dir / "previews"

        valid_path = tmp_dir / "valid_mug.glb"
        valid_path.write_bytes(_build_synthetic_glb(scale=0.14, include_material=True, include_mesh=True))
        r_valid = audit_single_glb(valid_path, tmp_dir, preview_dir=preview_dir)
        checks.append(("valid_glb_passes", r_valid.status == "PASS", f"errors={r_valid.errors}"))
        checks.append(("valid_glb_tris_12", r_valid.triangle_count == 12, f"tris={r_valid.triangle_count}"))
        checks.append(("valid_glb_aabb_0.14", abs(r_valid.max_extent_m - 0.14) < 1e-3, f"ext={r_valid.max_extent_m}"))
        if Image is not None:
            checks.append(
                ("valid_glb_preview_written", bool(r_valid.preview_path) and Path(r_valid.preview_path).is_file(), r_valid.preview_path)
            )

        corrupt_path = tmp_dir / "corrupt.glb"
        corrupt_path.write_bytes(b"NOT_A_GLB_FILE" * 10)
        r_corrupt = audit_single_glb(corrupt_path, tmp_dir)
        checks.append(("corrupt_glb_fails", r_corrupt.status == "FAIL", f"status={r_corrupt.status}"))

        nomat_path = tmp_dir / "no_material.glb"
        nomat_path.write_bytes(_build_synthetic_glb(scale=0.2, include_material=False, include_mesh=True))
        r_nomat = audit_single_glb(nomat_path, tmp_dir)
        checks.append(("no_material_fails", r_nomat.status == "FAIL", f"status={r_nomat.status}"))

        huge_path = tmp_dir / "huge_unnormalized.glb"
        huge_path.write_bytes(_build_synthetic_glb(scale=25.0, include_material=True, include_mesh=True))
        r_huge = audit_single_glb(huge_path, tmp_dir, max_extent_m=10.0)
        checks.append(("oversized_aabb_fails", r_huge.status == "FAIL", f"ext={r_huge.max_extent_m}"))

        nomesh_path = tmp_dir / "no_mesh.glb"
        nomesh_path.write_bytes(_build_synthetic_glb(scale=0.2, include_material=True, include_mesh=False))
        r_nomesh = audit_single_glb(nomesh_path, tmp_dir)
        checks.append(("no_mesh_fails", r_nomesh.status == "FAIL", f"status={r_nomesh.status}"))

    passed = sum(1 for _, ok, _ in checks if ok)
    failed = len(checks) - passed
    report = {
        "mode": "self_test",
        "verdict": "PASS" if failed == 0 else "FAIL",
        "passed": passed,
        "failed": failed,
        "checks": [{"name": n, "ok": ok, "detail": d} for n, ok, d in checks],
    }
    print(json.dumps(report, indent=2, ensure_ascii=False))
    return 0 if failed == 0 else 1


def parse_args(argv: list[str] | None = None) -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="Audit v10.0 GLB 3D assets for structure, size, materials, AABB, and previews."
    )
    parser.add_argument(
        "--models-dir",
        type=Path,
        default=DEFAULT_MODELS_DIR,
        help=f"Directory containing .glb models (default: {DEFAULT_MODELS_DIR})",
    )
    parser.add_argument(
        "--expected-count",
        type=int,
        default=DEFAULT_EXPECTED_COUNT,
        help=f"Expected number of v10 GLB models (default: {DEFAULT_EXPECTED_COUNT})",
    )
    parser.add_argument(
        "--strict-expected",
        action="store_true",
        help="Exit 1 if discovered GLB count is lower than --expected-count.",
    )
    parser.add_argument("--max-size-mb", type=float, default=12.0, help="Max file size per GLB in MB.")
    parser.add_argument("--max-triangles", type=int, default=150000, help="Max triangle count per GLB.")
    parser.add_argument("--min-extent-m", type=float, default=0.005, help="Min AABB max-axis extent (m).")
    parser.add_argument("--max-extent-m", type=float, default=10.0, help="Max AABB max-axis extent (m).")
    parser.add_argument(
        "--preview-dir",
        type=Path,
        default=None,
        help="Optional directory to write orthographic preview PNGs and contact sheet.",
    )
    parser.add_argument("--json", action="store_true", help="Emit JSON report to stdout.")
    parser.add_argument("--self-test", action="store_true", help="Run built-in self-test suite and exit.")
    return parser.parse_args(argv)


def main(argv: list[str] | None = None) -> int:
    args = parse_args(argv)
    if args.self_test:
        return run_self_test()

    models_dir: Path = args.models_dir.resolve()
    glb_files: list[Path] = (
        sorted(models_dir.rglob("*.glb")) if models_dir.is_dir() else []
    )

    results: list[GLBAuditResult] = [
        audit_single_glb(
            p,
            models_dir,
            max_size_mb=args.max_size_mb,
            max_triangles=args.max_triangles,
            min_extent_m=args.min_extent_m,
            max_extent_m=args.max_extent_m,
            preview_dir=args.preview_dir,
        )
        for p in glb_files
    ]

    contact_sheet = ""
    if args.preview_dir is not None and results:
        preview_paths = [Path(r.preview_path) for r in results if r.preview_path]
        if preview_paths:
            contact_sheet = _build_contact_sheet(
                preview_paths, args.preview_dir / "v10_glb_contact_sheet.png"
            )

    discovered = len(results)
    passed = sum(1 for r in results if r.status == "PASS")
    failed = sum(1 for r in results if r.status == "FAIL")
    pending = max(0, args.expected_count - discovered)

    strict_violation = args.strict_expected and discovered < args.expected_count
    if failed > 0 or strict_violation:
        verdict = "FAIL"
    elif discovered == 0:
        verdict = "PENDING"
    elif pending > 0:
        verdict = "PASS_WITH_PENDING"
    else:
        verdict = "PASS"

    report = {
        "tool": "audit_v10_glbs",
        "models_dir": str(models_dir),
        "dir_exists": models_dir.is_dir(),
        "verdict": verdict,
        "expected_count": args.expected_count,
        "discovered": discovered,
        "passed": passed,
        "failed": failed,
        "pending": pending,
        "total_size_kb": round(sum(r.size_kb for r in results), 2),
        "total_meshes": sum(r.mesh_count for r in results),
        "total_materials": sum(r.material_count for r in results),
        "total_triangles": sum(r.triangle_count for r in results),
        "contact_sheet": contact_sheet,
        "models": [asdict(r) for r in results],
    }

    if args.json:
        print(json.dumps(report, indent=2, ensure_ascii=False))
    else:
        print(
            f"[audit_v10_glbs] verdict={verdict} discovered={discovered}/{args.expected_count} "
            f"passed={passed} failed={failed} pending={pending} "
            f"total_size={report['total_size_kb']}KB total_tris={report['total_triangles']}"
        )
        for r in results:
            ext = (
                f"{r.aabb_size[0]:.3f}x{r.aabb_size[1]:.3f}x{r.aabb_size[2]:.3f}m"
                if len(r.aabb_size) == 3
                else "n/a"
            )
            print(
                f"  - [{r.status}] {r.relative_path}: {r.size_kb:.1f}KB, "
                f"meshes={r.mesh_count}, mats={r.material_count}, tris={r.triangle_count}, aabb={ext}"
            )
            for warn in r.warnings:
                print(f"      WARN: {warn}")
            for err in r.errors:
                print(f"      ERR:  {err}")
        if strict_violation:
            print(
                f"  ERR: --strict-expected requires {args.expected_count} GLBs, found {discovered}"
            )

    return 1 if verdict == "FAIL" else 0


if __name__ == "__main__":
    sys.exit(main())
