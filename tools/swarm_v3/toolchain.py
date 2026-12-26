"""Auto-discovery for Swarm V3 Windows toolchain (stdlib only)."""

from __future__ import annotations

import argparse
import importlib.util
import json
import os
import re
import shutil
import subprocess
import sys
from pathlib import Path
from typing import Any

REQUIRED_TOOLS = (
    "godot_console",
    "godot_gui",
    "blender",
    "ffmpeg",
    "codex",
    "python",
)

PYTHON_MODULES = ("PIL", "numpy", "yaml")

CODEX_KNOWN_FALLBACK = (
    r"C:\Program Files\WindowsApps"
    r"\OpenAI.Codex_26.1218.6710.0_x64__2p2nqsd0c76g0"
    r"\app\resources\codex.exe"
)


def _version_key(path_str: str) -> tuple[tuple[int, ...], float, str]:
    """Sort key preferring higher semantic version numbers, then newer mtime."""
    nums = tuple(int(n) for n in re.findall(r"\d+", path_str))
    try:
        mtime = os.path.getmtime(path_str)
    except OSError:
        mtime = 0.0
    return (nums, mtime, path_str.lower())


def _winget_packages_dir() -> Path | None:
    local_app_data = os.environ.get("LOCALAPPDATA")
    if not local_app_data:
        return None
    candidate = Path(local_app_data) / "Microsoft" / "WinGet" / "Packages"
    return candidate if candidate.is_dir() else None


def _scan_winget_exes(dir_prefix: str, pattern: str, exclude_substr: str | None = None) -> list[str]:
    pkg_root = _winget_packages_dir()
    if not pkg_root:
        return []
    matches: list[str] = []
    for child in pkg_root.iterdir():
        if not child.is_dir() or not child.name.startswith(dir_prefix):
            continue
        for exe in child.rglob(pattern):
            if not exe.is_file():
                continue
            name_lower = exe.name.lower()
            if exclude_substr and exclude_substr in name_lower:
                continue
            matches.append(str(exe))
    matches.sort(key=_version_key, reverse=True)
    return matches


def _find_godot_console() -> str | None:
    for name in ("godot_console", "godot4_console", "godot"):
        found = shutil.which(name)
        if found and "console" in Path(found).name.lower():
            return found

    winget_hits = _scan_winget_exes("GodotEngine.GodotEngine", "*console*.exe")
    if winget_hits:
        return winget_hits[0]

    # Secondary check on PATH for plain godot executable if named differently
    fallback = shutil.which("godot")
    if fallback:
        sibling_console = Path(fallback).with_name(
            Path(fallback).stem + "_console" + Path(fallback).suffix
        )
        if sibling_console.is_file():
            return str(sibling_console)
    return None


def _find_godot_gui() -> str | None:
    for name in ("godot", "godot4"):
        found = shutil.which(name)
        if found and "console" not in Path(found).name.lower():
            return found

    winget_hits = _scan_winget_exes("GodotEngine.GodotEngine", "Godot*.exe", exclude_substr="console")
    if winget_hits:
        return winget_hits[0]

    console_path = _find_godot_console()
    if console_path:
        stem = re.sub(r"_console$", "", Path(console_path).stem, flags=re.IGNORECASE)
        sibling = Path(console_path).with_name(stem + Path(console_path).suffix)
        if sibling.is_file():
            return str(sibling)
    return None


def _find_blender() -> str | None:
    found = shutil.which("blender")
    if found:
        return found

    base = Path(r"C:\Program Files\Blender Foundation")
    if base.is_dir():
        candidates: list[str] = []
        for child in base.glob("Blender *"):
            exe = child / "blender.exe"
            if exe.is_file():
                candidates.append(str(exe))
        candidates.sort(key=_version_key, reverse=True)
        if candidates:
            return candidates[0]
    return None


def _find_ffmpeg() -> str | None:
    found = shutil.which("ffmpeg")
    if found:
        return found

    winget_hits = _scan_winget_exes("Gyan.FFmpeg", "ffmpeg.exe")
    if winget_hits:
        return winget_hits[0]
    return None


def _find_codex() -> str | None:
    # Query AppxPackage install location without globbing WindowsApps.
    ps_cmd = '(Get-AppxPackage -Name "OpenAI.Codex" -ErrorAction SilentlyContinue).InstallLocation'
    try:
        proc = subprocess.run(
            ["powershell", "-NoProfile", "-NonInteractive", "-Command", ps_cmd],
            capture_output=True,
            text=True,
            encoding="utf-8",
            errors="replace",
            timeout=15,
            shell=False,
        )
        if proc.returncode == 0:
            for line in proc.stdout.splitlines():
                install_loc = line.strip()
                if not install_loc:
                    continue
                exe_path = os.path.join(install_loc, "app", "resources", "codex.exe")
                if os.path.exists(exe_path):
                    return exe_path
    except (OSError, subprocess.SubprocessError):
        pass

    found = shutil.which("codex")
    if found:
        return found

    # Exact-path existence check only — never glob WindowsApps.
    if os.path.exists(CODEX_KNOWN_FALLBACK):
        return CODEX_KNOWN_FALLBACK
    return None


def clean_codex_env(base_env: dict[str, str] | None = None) -> dict[str, str]:
    """Return a copy of the environment with CODEX_WINDOWS_REGISTERED_CORE removed."""
    env = dict(os.environ if base_env is None else base_env)
    env.pop("CODEX_WINDOWS_REGISTERED_CORE", None)
    return env


def check_python_modules(modules: tuple[str, ...] = PYTHON_MODULES) -> dict[str, bool]:
    """Check whether Python modules are importable without importing them."""
    return {mod: importlib.util.find_spec(mod) is not None for mod in modules}


def discover_toolchain() -> dict[str, Any]:
    """Discover all Swarm V3 tools and inspect required Python modules."""
    tools: dict[str, str | None] = {
        "godot_console": _find_godot_console(),
        "godot_gui": _find_godot_gui(),
        "blender": _find_blender(),
        "ffmpeg": _find_ffmpeg(),
        "codex": _find_codex(),
        "python": sys.executable or None,
    }
    missing = [name for name in REQUIRED_TOOLS if not tools.get(name)]
    py_modules = check_python_modules()
    return {
        "tools": tools,
        "missing_required_tools": missing,
        "all_required_tools_ok": len(missing) == 0,
        "python_version": sys.version.split()[0],
        "python_modules": py_modules,
        "codex_env_var_present": "CODEX_WINDOWS_REGISTERED_CORE" in os.environ,
    }


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Swarm V3 toolchain discovery")
    parser.add_argument(
        "--check",
        action="store_true",
        help="Print JSON report of discovered tools and exit 0 iff all required tools exist.",
    )
    args = parser.parse_args(argv)

    report = discover_toolchain()
    print(json.dumps(report, indent=2, ensure_ascii=False))
    if args.check:
        return 0 if report["all_required_tools_ok"] else 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
