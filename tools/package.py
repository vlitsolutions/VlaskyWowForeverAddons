#!/usr/bin/env python3
"""Build the uploadable zip for CurseForge / Wago.

    python3 tools/package.py                 # dist/HClerk-<version>.zip
    python3 tools/package.py --addon VlaskyCommerce --out dist

The zip holds the addon folder itself (VlaskyCommerce/VlaskyCommerce.toc, ...), as WoW and the
CurseForge app expect. Before writing it, every file the .toc lists must exist and compile as
Lua 5.1, and no Lua file may sit outside the list (the client would never load it).
"""
import argparse
import pathlib
import re
import subprocess
import sys
import time
import zipfile

ROOT = pathlib.Path(__file__).resolve().parents[1]
SKIP_NAMES = {".DS_Store", "Thumbs.db", "desktop.ini"}
SKIP_DIRS = {"__pycache__", ".git", ".idea", ".vscode"}


def toc_info(toc):
    meta, files = {}, []
    for raw in toc.read_text(encoding="utf-8").splitlines():
        line = raw.strip()
        if line.startswith("##"):
            key, _, value = line[2:].partition(":")
            meta[key.strip()] = value.strip()
        elif line and not line.startswith("#"):
            files.append(re.sub(r"\s*\[[^\]]*\]", "", line).replace("\\", "/"))
    return meta, files


def shipped_files(addon_dir):
    out = []
    for path in sorted(addon_dir.rglob("*")):
        rel = path.relative_to(addon_dir)
        if path.is_dir() or any(part in SKIP_DIRS or part.startswith(".") for part in rel.parts):
            continue
        if path.name in SKIP_NAMES or path.suffix in (".bak", ".tmp", ".orig"):
            continue
        out.append(path)
    return out


def check(addon_dir, toc_files):
    problems = []
    listed = {f.lower() for f in toc_files}
    for rel in toc_files:
        if not (addon_dir / rel).is_file():
            problems.append(f"listed in the .toc but missing: {rel}")
    for path in addon_dir.rglob("*.lua"):
        rel = path.relative_to(addon_dir).as_posix()
        if rel.lower() not in listed:
            problems.append(f"Lua file the .toc doesn't load: {rel}")
    try:
        from lupa import lua51
    except ImportError:
        print("lupa not installed: skipping the Lua syntax check (pip install lupa)")
        return problems
    lua = lua51.LuaRuntime()
    compile_ = lua.eval("function(code, name) local f, err = loadstring(code, '@' .. name) return err end")
    for rel in toc_files:
        path = addon_dir / rel
        if path.is_file() and path.suffix == ".lua":
            err = compile_(path.read_text(encoding="utf-8"), rel)
            if err:
                problems.append(f"Lua syntax: {err}")
    return problems


def commit_time():
    """The last commit's time, so the same commit always gives the same zip."""
    try:
        out = subprocess.run(["git", "-C", str(ROOT), "log", "-1", "--format=%ct"], capture_output=True, text=True, check=True)
        return time.localtime(int(out.stdout.strip()))[:6]
    except Exception:
        return time.localtime()[:6]


def build(addon="VlaskyCommerce", out_dir=None, name=None):
    addon_dir = ROOT / addon
    toc = addon_dir / f"{addon}.toc"
    meta, toc_files = toc_info(toc)
    version = meta.get("Version", "0")
    title = re.sub(r"\|c[0-9a-fA-F]{8}|\|r", "", meta.get("Title", addon)).strip()
    problems = check(addon_dir, toc_files)
    if problems:
        raise SystemExit("Not packaged:\n  " + "\n  ".join(problems))
    out_dir = pathlib.Path(out_dir) if out_dir else ROOT / "dist"
    out_dir.mkdir(parents=True, exist_ok=True)
    zip_path = out_dir / f"{name or title}-{version}.zip"
    stamp = commit_time()
    files = shipped_files(addon_dir)
    with zipfile.ZipFile(zip_path, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=9) as zf:
        for path in files:
            arc = f"{addon}/{path.relative_to(addon_dir).as_posix()}"
            info = zipfile.ZipInfo(arc, date_time=stamp)
            info.compress_type = zipfile.ZIP_DEFLATED
            info.external_attr = 0o644 << 16
            zf.writestr(info, path.read_bytes())
    return zip_path, meta, files


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--addon", default="VlaskyCommerce", help="addon folder (default VlaskyCommerce)")
    ap.add_argument("--out", help="output folder (default dist/)")
    ap.add_argument("--name", help="zip name before the version (default: the .toc Title)")
    args = ap.parse_args(argv)
    zip_path, meta, files = build(args.addon, args.out, args.name)
    print(f"{zip_path.name}: {len(files)} files, {zip_path.stat().st_size / 1024:.0f} KB")
    print(f"  Title {meta.get('Title')}, Version {meta.get('Version')}, Interface {meta.get('Interface')}")
    print(f"  -> {zip_path}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
