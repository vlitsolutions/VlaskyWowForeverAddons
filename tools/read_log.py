#!/usr/bin/env python3
"""Print Vlasky Commerce's log from a SavedVariables file.

    python3 tools/read_log.py <path>/VlaskyCommerce.lua            # latest session
    python3 tools/read_log.py <path>/VlaskyCommerce.lua --all      # everything kept
    python3 tools/read_log.py <path>/VlaskyCommerce.lua --last 200 # last 200 lines
    python3 tools/read_log.py <path>/VlaskyCommerce.lua --errors   # errors and warnings only

The file is WTF\\Account\\<account>\\SavedVariables\\VlaskyCommerce.lua; WoW writes it on
/reload, logout or exit (/vcomm save does a reload). It is loaded with Lua 5.1 in an empty
environment, so it can only define data.
"""
import argparse
import pathlib
import sys

from lupa import lua51


def load_log(path):
    lua = lua51.LuaRuntime(unpack_returned_tuples=True)
    run = lua.eval(
        "function(code) "
        "local f, err = loadstring(code, '=SavedVariables') "
        "if not f then error(err) end "
        "local env = {} "
        "setfenv(f, env) "
        "f() "
        "local db = env.VlaskyCommerceDB "
        "if type(db) ~= 'table' or type(db.log) ~= 'table' then return nil end "
        "local out = {} "
        "for i = 1, #db.log do out[i] = tostring(db.log[i]) end "
        "return out end"
    )
    lines = run(pathlib.Path(path).read_text(encoding="utf-8", errors="replace"))
    if lines is None:
        return None
    return [lines[i] for i in range(1, len(lines) + 1)]


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("path")
    ap.add_argument("--all", action="store_true", help="print every line kept")
    ap.add_argument("--last", type=int, help="print the last N lines")
    ap.add_argument("--errors", action="store_true", help="only errors and warnings")
    args = ap.parse_args()

    lines = load_log(args.path)
    if lines is None:
        print("No log in this file (Vlasky Commerce 0.1.1 or later writes one).")
        return 1
    if args.last:
        lines = lines[-args.last:]
    elif not args.all:
        starts = [i for i, l in enumerate(lines) if "] ===== session start" in l]
        if starts:
            lines = lines[starts[-1]:]
    if args.errors:
        lines = [l for l in lines if " [E] " in l or " [W] " in l]
    for line in lines:
        print(line)
    print(f"-- {len(lines)} lines", file=sys.stderr)
    return 0


if __name__ == "__main__":
    sys.exit(main())
