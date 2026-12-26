#!/usr/bin/env python3
"""Headless Blender 5.3.x sandbox runner & GLB binary JSON chunk validator.

Features:
- Auto-discovers blender.exe via PATH or C:\\Program Files\\Blender Foundation\\Blender *\\blender.exe.
- Runs Blender isolated with:
    --background --factory-startup --python-exit-code 1
    private temporary BLENDER_USER_RESOURCES / CONFIG / SCRIPTS / DATAFILES / EXTENSIONS
    PYTHONDONTWRITEBYTECODE=1
- Directly inspects exported .glb binary JSON chunk (`inspect_glb`):
    magic == b"glTF", version == 2, file size > 0, meshes > 0,
    triangle count <= max_triangles (default 200000), materials count,
    AABB bottom-center sanity check (rejects NaN/inf/empty bounds).

CLI modes:
  --inspect <glb> [--max-triangles N] [--json <out>]
  --run-script <py> --output-glb <glb> [--blender <exe>] [--timeout N] [--max-triangles N] [--extra-args ...]
"""

from __future__ import annotations

import argparse
import glob
import json
import math
import os
import re
import shutil
import struct
import subprocess
import sys
import tempfile
from pathlib import Path
from typing import Any


DEFAULT_MAX_TRIANGLES = 200_000


def _configure_stdio() -> None:
    for stream in (sys.stdout, sys.stderr):
        if hasattr(stream, "reconfigure"):
            stream.reconfigure(encoding="utf-8", errors="backslashreplace")


def _version_sort_key(path_str: str) -> tuple[int, ...]:
    nums = [int(x) for x in re.findall(r"\d+", path_str)]
    return tuple(nums)


def discover_blender(explicit: str | None = None) -> Path | None:
    """Locate blender.exe via explicit arg, PATH, or Blender Foundation install dir."""
    if explicit:
        p = Path(explicit)
        return p if p.is_file() else None
    for candidate in ("blender", "blender.exe"):
        found = shutil.which(candidate)
        if found:
            return Path(found)
    pattern = r"C:\Program Files\Blender Foundation\Blender *\blender.exe"
    matches = sorted(glob.glob(pattern), key=_version_sort_key, reverse=True)
    if matches:
        return Path(matches[0])
    return None


def _is_finite_vec(vec: Any) -> bool:
    if not isinstance(vec, (list, tuple)) or len(vec) < 3:
        return False
    return all(isinstance(v, (int, float)) and math.isfinite(float(v)) for v in vec[:3])


def _primitive_triangle_count(prim: dict[str, Any], accessors: list[dict[str, Any]]) -> int:
    mode = int(prim.get("mode", 4))  # glTF default is TRIANGLES (4)
    count = 0
    if "indices" in prim:
        idx = int(prim["indices"])
        if 0 <= idx < len(accessors):
            count = int(accessors[idx].get("count", 0))
    else:
        pos_idx = prim.get("attributes", {}).get("POSITION")
        if pos_idx is not None and 0 <= int(pos_idx) < len(accessors):
            count = int(accessors[int(pos_idx)].get("count", 0))

    if mode == 4:  # TRIANGLES
        return count // 3
    if mode in (5, 6):  # TRIANGLE_STRIP / TRIANGLE_FAN
        return max(0, count - 2)
    return 0


def inspect_glb(glb_path: Path, max_triangles: int = DEFAULT_MAX_TRIANGLES) -> dict[str, Any]:
    """Validate a .glb binary directly from its header and JSON chunk."""
    errors: list[str] = []
    warnings: list[str] = []
    result: dict[str, Any] = {
        "tool": "blender_sandbox.inspect_glb",
        "glb_path": glb_path.as_posix(),
        "ok": False,
        "file_bytes": 0,
        "gltf_version": None,
        "meshes": 0,
        "materials": 0,
        "nodes": 0,
        "accessors": 0,
        "triangles": 0,
        "max_triangles": max_triangles,
        "aabb_min": None,
        "aabb_max": None,
        "bottom_center": None,
        "errors": errors,
        "warnings": warnings,
    }

    if not glb_path.is_file():
        errors.append(f"GLB file does not exist: {glb_path}")
        return result

    file_size = glb_path.stat().st_size
    result["file_bytes"] = file_size
    if file_size <= 0:
        errors.append("GLB file is empty (0 bytes).")
        return result
    if file_size < 20:
        errors.append(f"GLB file too small to contain header+chunk ({file_size} bytes).")
        return result

    raw = glb_path.read_bytes()
    magic, version, total_len = struct.unpack_from("<4sII", raw, 0)
    if magic != b"glTF":
        errors.append(f"Invalid GLB magic: {magic!r} (expected b'glTF').")
        return result
    result["gltf_version"] = version
    if version != 2:
        errors.append(f"Unsupported glTF version: {version} (expected 2).")
    if total_len != file_size:
        warnings.append(f"GLB header length ({total_len}) differs from file size ({file_size}).")

    chunk_len, chunk_type = struct.unpack_from("<I4s", raw, 12)
    if chunk_type != b"JSON":
        errors.append(f"First GLB chunk is not JSON: {chunk_type!r}.")
        return result
    if 20 + chunk_len > file_size:
        errors.append(f"GLB JSON chunk truncated (chunk_len={chunk_len}, file_size={file_size}).")
        return result

    try:
        gltf = json.loads(raw[20 : 20 + chunk_len].decode("utf-8").strip())
    except Exception as exc:
        errors.append(f"Failed to decode GLB JSON chunk: {exc}")
        return result

    meshes = gltf.get("meshes", []) or []
    materials = gltf.get("materials", []) or []
    nodes = gltf.get("nodes", []) or []
    accessors = gltf.get("accessors", []) or []

    result["meshes"] = len(meshes)
    result["materials"] = len(materials)
    result["nodes"] = len(nodes)
    result["accessors"] = len(accessors)

    if len(meshes) <= 0:
        errors.append("GLB contains 0 meshes.")
    if len(materials) <= 0:
        warnings.append("GLB contains 0 materials (will render default untextured).")

    total_tris = 0
    aabb_min: list[float] | None = None
    aabb_max: list[float] | None = None
    nan_inf_found = False

    for mesh in meshes:
        for prim in mesh.get("primitives", []) or []:
            total_tris += _primitive_triangle_count(prim, accessors)
            pos_idx = prim.get("attributes", {}).get("POSITION")
            if pos_idx is None or not (0 <= int(pos_idx) < len(accessors)):
                continue
            acc = accessors[int(pos_idx)]
            pmin = acc.get("min")
            pmax = acc.get("max")
            if pmin is None or pmax is None:
                continue
            if not _is_finite_vec(pmin) or not _is_finite_vec(pmax):
                nan_inf_found = True
                continue
            fmin = [float(pmin[0]), float(pmin[1]), float(pmin[2])]
            fmax = [float(pmax[0]), float(pmax[1]), float(pmax[2])]
            if aabb_min is None:
                aabb_min = fmin
                aabb_max = fmax
            else:
                assert aabb_max is not None
                for k in range(3):
                    aabb_min[k] = min(aabb_min[k], fmin[k])
                    aabb_max[k] = max(aabb_max[k], fmax[k])

    result["triangles"] = total_tris
    if total_tris <= 0:
        errors.append("GLB contains 0 triangles.")
    if total_tris > max_triangles:
        errors.append(f"Triangle count {total_tris} exceeds limit {max_triangles}.")

    if nan_inf_found:
        errors.append("GLB POSITION accessor min/max contains NaN or Infinity.")
    elif aabb_min is not None and aabb_max is not None:
        bottom_center = [
            round((aabb_min[0] + aabb_max[0]) * 0.5, 5),
            round(aabb_min[1], 5),
            round((aabb_min[2] + aabb_max[2]) * 0.5, 5),
        ]
        result["aabb_min"] = [round(v, 5) for v in aabb_min]
        result["aabb_max"] = [round(v, 5) for v in aabb_max]
        result["bottom_center"] = bottom_center
        if not (_is_finite_vec(bottom_center)):
            errors.append("Computed AABB bottom_center contains NaN or Infinity.")
        extents = [aabb_max[k] - aabb_min[k] for k in range(3)]
        if max(extents) <= 1e-6:
            errors.append(f"Degenerate zero-volume mesh AABB extents: {extents}")
        elif abs(aabb_min[1]) > 5.0:
            warnings.append(
                f"Mesh bottom Y ({aabb_min[1]:.3f}) is far from ground plane y=0; verify pivot placement."
            )
    else:
        warnings.append("GLB POSITION accessors lack min/max bounds for AABB check.")

    result["ok"] = len(errors) == 0
    return result


def run_blender_script(
    script_path: Path,
    output_glb: Path | None,
    extra_args: list[str],
    *,
    blender_exe: str | None = None,
    timeout_sec: int = 180,
    max_triangles: int = DEFAULT_MAX_TRIANGLES,
) -> dict[str, Any]:
    blender = discover_blender(blender_exe)
    if blender is None:
        return {
            "tool": "blender_sandbox.run_script",
            "ok": False,
            "errors": ["blender.exe not found on PATH or under C:\\Program Files\\Blender Foundation\\Blender *\\"],
        }
    if not script_path.is_file():
        return {
            "tool": "blender_sandbox.run_script",
            "ok": False,
            "errors": [f"Blender script does not exist: {script_path}"],
        }

    with tempfile.TemporaryDirectory(prefix="blender_sandbox_") as td:
        sandbox = Path(td)
        env = os.environ.copy()
        for key, sub in (
            ("BLENDER_USER_RESOURCES", "resources"),
            ("BLENDER_USER_CONFIG", "config"),
            ("BLENDER_USER_SCRIPTS", "scripts"),
            ("BLENDER_USER_DATAFILES", "datafiles"),
            ("BLENDER_USER_EXTENSIONS", "extensions"),
        ):
            d = sandbox / sub
            d.mkdir(parents=True, exist_ok=True)
            env[key] = str(d)
        env["PYTHONDONTWRITEBYTECODE"] = "1"

        cmd = [
            str(blender),
            "--background",
            "--factory-startup",
            "--python-exit-code",
            "1",
            "--python",
            str(script_path.resolve()),
        ]
        if extra_args:
            cmd.append("--")
            cmd.extend(extra_args)

        try:
            proc = subprocess.run(
                cmd,
                env=env,
                capture_output=True,
                text=True,
                encoding="utf-8",
                errors="replace",
                timeout=timeout_sec,
                check=False,
            )
            rc = proc.returncode
            stdout_tail = (proc.stdout or "")[-4000:]
            stderr_tail = (proc.stderr or "")[-4000:]
            timed_out = False
        except subprocess.TimeoutExpired as exc:
            rc = 124
            stdout_tail = str(exc.stdout or "")[-2000:]
            stderr_tail = str(exc.stderr or "")[-2000:]
            timed_out = True

    errors: list[str] = []
    if timed_out:
        errors.append(f"Blender timed out after {timeout_sec}s.")
    elif rc != 0:
        errors.append(f"Blender exited with code {rc}.")

    glb_report: dict[str, Any] | None = None
    if output_glb is not None:
        glb_report = inspect_glb(output_glb.resolve(), max_triangles=max_triangles)
        if not glb_report["ok"]:
            errors.extend(glb_report["errors"])

    return {
        "tool": "blender_sandbox.run_script",
        "ok": len(errors) == 0,
        "blender_exe": blender.as_posix(),
        "script": script_path.resolve().as_posix(),
        "exit_code": rc,
        "timed_out": timed_out,
        "errors": errors,
        "glb_report": glb_report,
        "stdout_tail": stdout_tail,
        "stderr_tail": stderr_tail,
    }


def main(argv: list[str] | None = None) -> int:
    _configure_stdio()
    raw_argv = list(sys.argv[1:] if argv is None else argv)
    passthrough: list[str] = []
    if "--" in raw_argv:
        idx = raw_argv.index("--")
        passthrough = raw_argv[idx + 1 :]
        raw_argv = raw_argv[:idx]

    parser = argparse.ArgumentParser(
        description="Isolated headless Blender 5.3.x sandbox & GLB JSON chunk validator.",
    )
    mode = parser.add_mutually_exclusive_group(required=True)
    mode.add_argument("--inspect", type=Path, metavar="GLB", help="Validate an existing .glb file.")
    mode.add_argument("--run-script", type=Path, metavar="PY", help="Run a Python script in isolated Blender.")
    parser.add_argument("--output-glb", type=Path, default=None, help="Expected .glb output path to validate.")
    parser.add_argument("--blender", type=str, default=None, help="Explicit path to blender.exe.")
    parser.add_argument("--max-triangles", type=int, default=DEFAULT_MAX_TRIANGLES)
    parser.add_argument("--timeout", type=int, default=180)
    parser.add_argument("--json", type=Path, default=None, help="Optional JSON report output file.")
    parser.add_argument(
        "--extra-args",
        nargs=argparse.REMAINDER,
        default=[],
        help="Extra args forwarded to the Blender Python script after '--'.",
    )
    args = parser.parse_args(raw_argv)

    if args.max_triangles <= 0:
        parser.error("--max-triangles must be positive")

    if args.inspect is not None:
        report = inspect_glb(args.inspect.resolve(), max_triangles=args.max_triangles)
    else:
        forwarded = list(args.extra_args) + passthrough
        report = run_blender_script(
            args.run_script,
            args.output_glb,
            forwarded,
            blender_exe=args.blender,
            timeout_sec=args.timeout,
            max_triangles=args.max_triangles,
        )

    payload = json.dumps(report, ensure_ascii=False, indent=2)
    if args.json is not None:
        args.json.parent.mkdir(parents=True, exist_ok=True)
        args.json.write_text(payload + "\n", encoding="utf-8")
    print(payload)
    return 0 if report.get("ok") else 1


if __name__ == "__main__":
    raise SystemExit(main())
