#!/usr/bin/env python3
"""Portable Lua 5.4 syntax + deterministic tests. No claim of Roblox runtime testing."""
import ctypes
import ctypes.util
from pathlib import Path
import subprocess
ROOT=Path(__file__).resolve().parents[1]
subprocess.run(['python', str(ROOT/'tools/build.py')], check=True)
lib=ctypes.CDLL(ctypes.util.find_library('lua5.4'))
lib.luaL_newstate.restype=ctypes.c_void_p
lib.luaL_openlibs.argtypes=[ctypes.c_void_p]
lib.luaL_loadfilex.argtypes=[ctypes.c_void_p,ctypes.c_char_p,ctypes.c_char_p]
lib.luaL_loadstring.argtypes=[ctypes.c_void_p,ctypes.c_char_p]
lib.lua_pcallk.argtypes=[ctypes.c_void_p,ctypes.c_int,ctypes.c_int,ctypes.c_int,ctypes.c_longlong,ctypes.c_void_p]
lib.lua_tolstring.argtypes=[ctypes.c_void_p,ctypes.c_int,ctypes.c_void_p]; lib.lua_tolstring.restype=ctypes.c_char_p
lib.lua_close.argtypes=[ctypes.c_void_p]
def run(source=None,path=None,syntax=False):
    state=lib.luaL_newstate(); lib.luaL_openlibs(state)
    status=lib.luaL_loadfilex(state,str(path).encode(),None) if path else lib.luaL_loadstring(state,source.encode())
    if status==0 and not syntax: status=lib.lua_pcallk(state,0,-1,0,0,None)
    message=lib.lua_tolstring(state,-1,None) if status else None
    lib.lua_close(state)
    if status: raise AssertionError(message.decode() if message else f'Lua status {status}')
for path in sorted((ROOT/'src').glob('*.lua')): run(path=path,syntax=True)
run(path=ROOT/'experiments/jjs-cinematic/Classic.luau',syntax=True)
run(path=ROOT/'experiments/jjs-cinematic/Current.luau',syntax=True)
run(path=ROOT/'experiments/jjs-cinematic/ShadowProbe.client.luau',syntax=True)
print('PASS syntax: all source files and bundled script',flush=True)
preamble=f"ROOT={str(ROOT)!r}\n"
run(source=preamble+(ROOT/'tests/mock.lua').read_text()+'\n'+(ROOT/'tests/spec.lua').read_text())
# Verify reproducible build, and prevent introducing dangerous or remote code dependencies.
import sys
sys.path.insert(0,str(ROOT/'tools'))
from build import bundle
assert (ROOT/'experiments/jjs-cinematic/Classic.luau').read_text()==bundle()
assert (ROOT/'experiments/jjs-cinematic/Current.luau').read_text()==bundle(current=True)
code='\n'.join(p.read_text() for p in (ROOT/'src').glob('*.lua'))
for forbidden in ['sethiddenproperty','getrawmetatable','hookfunction','FireServer','InvokeServer','loadstring','HttpGet','Drawing.new','setfpscap','GlobalWind =','CanCollide = false']:
    assert forbidden not in code, forbidden
print('PASS deterministic bundle and source boundary scan',flush=True)
