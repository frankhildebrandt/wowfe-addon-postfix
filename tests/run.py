#!/usr/bin/env python3
"""Run isolated Lua tests using Lua 5.1/LuaJIT, or optional lupa.lua51."""
from pathlib import Path
import os
import shutil
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
os.chdir(ROOT)
interpreter = next((shutil.which(name) for name in ("lua5.1", "luajit", "lua") if shutil.which(name)), None)

if not interpreter:
    try:
        from lupa.lua51 import LuaRuntime
    except ImportError:
        sys.exit("Zum Testen Lua 5.1 installieren oder: python3 -m pip install lupa==2.6")

files = sorted(Path("Postfix").glob("*.lua"))
for path in files:
    expression = 'assert(loadfile("%s"))' % path.as_posix()
    if interpreter:
        subprocess.run([interpreter, "-e", expression], check=True)
    else:
        LuaRuntime().execute(expression)
print("Syntax: %d Add-on-Module geprüft" % len(files), flush=True)

tests = sorted(Path("tests").glob("*_test.lua"))
for path in tests:
    print("Test: " + str(path), flush=True)
    if interpreter:
        subprocess.run([interpreter, str(path)], check=True)
    else:
        LuaRuntime().execute('assert(loadfile("%s"))()' % path.as_posix())
print("OK: %d Testsuiten" % len(tests), flush=True)
