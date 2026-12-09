"""Check TOC Lua syntax and run all addon regression suites.

Usage: python tests/run_lua.py --library /path/to/lua51.dll
The Lua scenarios can also run directly: lua tests/inspect_session_spec.lua
"""

import argparse
import ctypes
import os
from pathlib import Path


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--library", required=True, help="Path to a Lua shared library")
    args = parser.parse_args()
    library = Path(args.library).resolve()
    dll_directory = os.add_dll_directory(str(library.parent)) if os.name == "nt" else None
    lua = ctypes.CDLL(str(library))
    lua.luaL_newstate.restype = ctypes.c_void_p
    lua.luaL_openlibs.argtypes = [ctypes.c_void_p]
    lua.lua_close.argtypes = [ctypes.c_void_p]
    lua.lua_settop.argtypes = [ctypes.c_void_p, ctypes.c_int]
    lua.lua_tolstring.argtypes = [ctypes.c_void_p, ctypes.c_int, ctypes.c_void_p]
    lua.lua_tolstring.restype = ctypes.c_char_p
    lua.luaL_loadstring.argtypes = [ctypes.c_void_p, ctypes.c_char_p]
    load = getattr(lua, "luaL_loadfilex", None)
    if load:
        load.argtypes = [ctypes.c_void_p, ctypes.c_char_p, ctypes.c_char_p]
    else:
        load = lua.luaL_loadfile
        load.argtypes = [ctypes.c_void_p, ctypes.c_char_p]
    call = getattr(lua, "lua_pcallk", None)
    if call:
        call.argtypes = [ctypes.c_void_p, ctypes.c_int, ctypes.c_int, ctypes.c_int, ctypes.c_ssize_t, ctypes.c_void_p]
    else:
        call = lua.lua_pcall
        call.argtypes = [ctypes.c_void_p, ctypes.c_int, ctypes.c_int, ctypes.c_int]

    root = Path(__file__).resolve().parents[1]
    os.chdir(root)
    state = lua.luaL_newstate()
    if not state:
        raise RuntimeError("Lua state allocation failed")
    try:
        lua.luaL_openlibs(state)
        files = [line.strip().replace("\\", "/") for line in Path("Inspector.toc").read_text().splitlines()
                 if line.strip() and not line.startswith("#")]
        suites = ["tests/startup_spec.lua", "tests/inspect_session_spec.lua", "tests/achievements_spec.lua", "tests/gems_spec.lua", "tests/pvp_spec.lua", "tests/tier_recruitment_spec.lua", "tests/raid_spec.lua", "tests/operations_spec.lua", "tests/ui_spec.lua"]
        for name in files + suites:
            status = load(state, os.fsencode(name), None) if load.__name__ == "luaL_loadfilex" else load(state, os.fsencode(name))
            if status:
                raise RuntimeError(lua.lua_tolstring(state, -1, None).decode())
            lua.lua_settop(state, 0)
        print(f"Syntax OK: {len(files)} addon files and regression suites", flush=True)
        scenarios = [(suite, None) for suite in suites if suite != "tests/ui_spec.lua"]
        scenarios += [("tests/ui_spec.lua", (density, theme, height))
                      for density in ("compact", "comfortable") for theme in ("default", "wotlk")
                      for height in (768, 720, 600)]
        for suite, config in scenarios:
            # Startup must run with clean globals, as in a fresh UI load.
            suite_state = lua.luaL_newstate()
            if not suite_state:
                raise RuntimeError("Lua state allocation failed")
            try:
                lua.luaL_openlibs(suite_state)
                if config:
                    density, theme, height = config
                    source = (f'INSPECTOR_TEST_DENSITY = "{density}"; INSPECTOR_TEST_THEME = "{theme}"; '
                              f'INSPECTOR_TEST_HEIGHT = {height}; '
                              'dofile("tests/ui_spec.lua")')
                    status = lua.luaL_loadstring(suite_state, source.encode())
                else:
                    status = load(suite_state, os.fsencode(suite), None) if load.__name__ == "luaL_loadfilex" else load(suite_state, os.fsencode(suite))
                if status:
                    raise RuntimeError(lua.lua_tolstring(suite_state, -1, None).decode())
                status = call(suite_state, 0, 0, 0, 0, None) if call.__name__ == "lua_pcallk" else call(suite_state, 0, 0, 0)
                if status:
                    raise RuntimeError(lua.lua_tolstring(suite_state, -1, None).decode())
            finally:
                lua.lua_close(suite_state)
    finally:
        lua.lua_close(state)
        if dll_directory:
            dll_directory.close()


if __name__ == "__main__":
    main()
