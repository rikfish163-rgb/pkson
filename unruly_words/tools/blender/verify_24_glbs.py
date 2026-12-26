#!/usr/bin/env python3
"""Verify all 24 .glb slots for Unruly Words v8.0.6:
- File exists and non-empty
- Valid GLB header (magic == b'glTF', version == 2)
- Parses glTF JSON chunk & computes exact world-space glTF Y-up AABB from mesh accessors + node transforms
- Verifies required node names (Base/Cap, State_*, Mesh_*, Socket_*)
- Verifies Y=0 alignment (desk top Y=0; all others bottom Y=0) and target W x H x D tolerances.
"""
import json
import math
import os
import struct
import sys

MODELS_DIR = "/home/dianrobot/pkson/unruly_words/assets/models"

# slot: (target_W, target_H, target_D, y_mode, required_nodes)
# y_mode: "top0" for desk (max_y ~ 0), "bot0" for all others (min_y ~ 0)
SPECS = {
    "desk":            (4.10,  0.07,  2.08,  "top0", []),
    "cursor_red":      (0.048, 0.16,  0.036, "bot0", ["State_Halo1", "State_Halo2"]),
    "enter_key":       (0.24,  0.105, 0.22,  "bot0", ["Base", "Cap"]),
    "sentence_rail":   (1.36,  0.05,  0.16,  "bot0", []),
    "type_block":      (0.20,  0.095, 0.05,  "bot0", ["Mesh_TextPlate"]),
    "printer":         (0.26,  0.15,  0.19,  "bot0", ["Socket_Paper"]),
    "stamp":           (0.11,  0.16,  0.11,  "bot0", []),
    "noodle_bowl":     (0.18,  0.10,  0.18,  "bot0", ["State_cold", "State_hot_eggs", "State_clean_water", "State_twin_bowls"]),
    "mug_warm":        (0.24,  0.12,  0.18,  "bot0", []),
    "cat_figurine":    (0.15,  0.15,  0.15,  "bot0", []),
    "strawberry_box":  (0.18,  0.08,  0.14,  "bot0", []),
    "paper_note":      (0.17,  0.012, 0.12,  "bot0", ["Mesh_NoteText", "State_folded", "State_unfolded"]),
    "soul_journal":    (0.28,  0.04,  0.22,  "bot0", []),
    "phone_facedown":  (0.08,  0.012, 0.16,  "bot0", ["Mesh_EdgeGlow"]),
    "takeout_bag":     (0.22,  0.24,  0.16,  "bot0", ["Mesh_ReceiptTag"]),
    # lamp / alarm_clock preserve Poly Haven CC0 circular-base aspect ratio (uniform height scale)
    "lamp":            (0.13,  0.56,  0.36,  "bot0", ["Socket_Bulb"]),
    "alarm_clock":     (0.11,  0.14,  0.08,  "bot0", []),
    "potted_plant":    (0.26,  0.34,  0.26,  "bot0", ["State_Sprout_New"]),
    "ornate_mirror":   (0.34,  0.48,  0.14,  "bot0", ["Mesh_MirrorGlass"]),
    "book_stack":      (0.42,  0.22,  0.26,  "bot0", []),
    "cardboard_box":   (0.46,  0.32,  0.36,  "bot0", []),
    "mini_fridge":     (0.54,  0.88,  0.52,  "bot0", ["Socket_Magnet_0", "Socket_Magnet_1", "Socket_Magnet_2"]),
    "keepsake_shelf":  (0.78,  1.12,  0.28,  "bot0", []),
    "window_frame":    (1.80,  1.38,  0.22,  "bot0", []),
}


def mat4_identity():
    return [
        [1.0, 0.0, 0.0, 0.0],
        [0.0, 1.0, 0.0, 0.0],
        [0.0, 0.0, 1.0, 0.0],
        [0.0, 0.0, 0.0, 1.0],
    ]


def mat4_mul(a, b):
    out = [[0.0] * 4 for _ in range(4)]
    for i in range(4):
        for j in range(4):
            out[i][j] = sum(a[i][k] * b[k][j] for k in range(4))
    return out


def mat4_from_trs(t, r, s):
    qx, qy, qz, qw = r
    xx, yy, zz = qx * qx, qy * qy, qz * qz
    xy, xz, yz = qx * qy, qx * qz, qy * qz
    wx, wy, wz = qw * qx, qw * qy, qw * qz
    rot = [
        [1 - 2 * (yy + zz), 2 * (xy - wz),     2 * (xz + wy),     0.0],
        [2 * (xy + wz),     1 - 2 * (xx + zz), 2 * (yz - wx),     0.0],
        [2 * (xz - wy),     2 * (yz + wx),     1 - 2 * (xx + yy), 0.0],
        [0.0,               0.0,               0.0,               1.0],
    ]
    sx, sy, sz = s
    for i in range(3):
        rot[i][0] *= sx
        rot[i][1] *= sy
        rot[i][2] *= sz
    rot[0][3], rot[1][3], rot[2][3] = t
    return rot


def node_local_matrix(node):
    if "matrix" in node:
        m = node["matrix"]
        # glTF stores column-major
        return [
            [m[0], m[4], m[8],  m[12]],
            [m[1], m[5], m[9],  m[13]],
            [m[2], m[6], m[10], m[14]],
            [m[3], m[7], m[11], m[15]],
        ]
    t = node.get("translation", [0.0, 0.0, 0.0])
    r = node.get("rotation", [0.0, 0.0, 0.0, 1.0])
    s = node.get("scale", [1.0, 1.0, 1.0])
    return mat4_from_trs(t, r, s)


def transform_point(m, p):
    x, y, z = p
    return (
        m[0][0] * x + m[0][1] * y + m[0][2] * z + m[0][3],
        m[1][0] * x + m[1][1] * y + m[1][2] * z + m[1][3],
        m[2][0] * x + m[2][1] * y + m[2][2] * z + m[2][3],
    )


def inspect_glb(path):
    size = os.path.getsize(path)
    with open(path, "rb") as f:
        header = f.read(12)
        if len(header) < 12:
            return {"error": "truncated header"}
        magic, version, length = struct.unpack("<4sII", header)
        if magic != b"glTF" or version != 2:
            return {"error": f"invalid magic={magic} version={version}"}
        chunk_len, chunk_type = struct.unpack("<II", f.read(8))
        if chunk_type != 0x4E4F534A:  # JSON
            return {"error": f"first chunk not JSON: {hex(chunk_type)}"}
        gltf = json.loads(f.read(chunk_len).decode("utf-8"))

    nodes = gltf.get("nodes", [])
    meshes = gltf.get("meshes", [])
    accessors = gltf.get("accessors", [])
    node_names = [n.get("name", "") for n in nodes]

    # Build world transforms via scenes
    scenes = gltf.get("scenes", [])
    root_indices = []
    if scenes:
        sc = scenes[gltf.get("scene", 0)]
        root_indices = sc.get("nodes", [])
    else:
        children = set()
        for n in nodes:
            children.update(n.get("children", []))
        root_indices = [i for i in range(len(nodes)) if i not in children]

    min_v = [math.inf, math.inf, math.inf]
    max_v = [-math.inf, -math.inf, -math.inf]

    def walk(idx, parent_m):
        node = nodes[idx]
        m = mat4_mul(parent_m, node_local_matrix(node))
        if "mesh" in node:
            mesh = meshes[node["mesh"]]
            for prim in mesh.get("primitives", []):
                pos_idx = prim.get("attributes", {}).get("POSITION")
                if pos_idx is not None:
                    acc = accessors[pos_idx]
                    lo = acc.get("min")
                    hi = acc.get("max")
                    if lo and hi:
                        for dx in (lo[0], hi[0]):
                            for dy in (lo[1], hi[1]):
                                for dz in (lo[2], hi[2]):
                                    px, py, pz = transform_point(m, (dx, dy, dz))
                                    min_v[0] = min(min_v[0], px)
                                    min_v[1] = min(min_v[1], py)
                                    min_v[2] = min(min_v[2], pz)
                                    max_v[0] = max(max_v[0], px)
                                    max_v[1] = max(max_v[1], py)
                                    max_v[2] = max(max_v[2], pz)
        for c in node.get("children", []):
            walk(c, m)

    for r in root_indices:
        walk(r, mat4_identity())

    if min_v[0] == math.inf:
        return {"error": "no mesh vertices found"}

    return {
        "size": size,
        "min": min_v,
        "max": max_v,
        "dims": [max_v[i] - min_v[i] for i in range(3)],
        "node_names": node_names,
        "mesh_count": len(meshes),
        "material_count": len(gltf.get("materials", [])),
        "image_count": len(gltf.get("images", [])),
    }


def main():
    slots = sys.argv[1:] if len(sys.argv) > 1 else list(SPECS.keys())
    ok_count = 0
    issues = []
    print(f"{'SLOT':<18} {'KB':>7} {'W x H x D (m)':<24} {'Y_RANGE':<18} {'NODES_OK':<8} {'STATUS'}")
    print("-" * 96)
    for slot in slots:
        tw, th, td, ymode, req_nodes = SPECS[slot]
        path = os.path.join(MODELS_DIR, f"{slot}.glb")
        if not os.path.isfile(path):
            print(f"{slot:<18} {'MISSING':>7}")
            issues.append(f"{slot}: MISSING")
            continue
        info = inspect_glb(path)
        if "error" in info:
            print(f"{slot:<18} {'ERR':>7} {info['error']}")
            issues.append(f"{slot}: {info['error']}")
            continue

        w, h, d = info["dims"]
        min_y, max_y = info["min"][1], info["max"][1]
        missing_nodes = [rn for rn in req_nodes if rn not in info["node_names"]]
        slot_warns = []
        if missing_nodes:
            slot_warns.append(f"missing_nodes={missing_nodes}")
        if ymode == "top0":
            if abs(max_y) > 0.015:
                slot_warns.append(f"max_y={max_y:.4f}!=0")
        else:
            if abs(min_y) > 0.015:
                slot_warns.append(f"min_y={min_y:.4f}!=0")

        # Tolerance: ±15% on dimensions (twin_bowls may widen noodle_bowl slightly)
        tol = 0.20 if slot == "noodle_bowl" else 0.15
        for axis, actual, target in (("W", w, tw), ("H", h, th), ("D", d, td)):
            if abs(actual - target) > max(target * tol, 0.012):
                slot_warns.append(f"{axis}:{actual:.3f}vs{target:.3f}")

        status = "OK" if not slot_warns else "WARN: " + ", ".join(slot_warns)
        if not slot_warns:
            ok_count += 1
        else:
            issues.append(f"{slot}: {', '.join(slot_warns)}")

        kb = info["size"] / 1024.0
        dims_str = f"{w:.3f}x{h:.3f}x{d:.3f}"
        yr_str = f"{min_y:+.3f}..{max_y:+.3f}"
        nok = "YES" if not missing_nodes else f"NO({len(missing_nodes)})"
        print(f"{slot:<18} {kb:>6.1f}K {dims_str:<24} {yr_str:<18} {nok:<8} {status}")

    print("-" * 96)
    print(f"Summary: {ok_count}/{len(slots)} clean pass, {len(issues)} issues.")
    if issues:
        for iss in issues:
            print("  -", iss)
    return 0 if not issues else 1


if __name__ == "__main__":
    sys.exit(main())
