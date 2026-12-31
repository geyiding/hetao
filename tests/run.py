"""Headless tests on the actual game modules, using Lua 5.4."""
from pathlib import Path
from lupa.lua54 import LuaRuntime
import os,sys,json
from lupa.lua54 import lua_type
os.chdir(Path(__file__).resolve().parents[1])
runtime=LuaRuntime(unpack_returned_tuples=True)
runtime.execute('package.path="./scripts/?.lua;"..package.path')
def native(t):
    if lua_type(t)!="table": return t
    obj={k:native(v) for k,v in t.items()}
    if obj and set(obj)==set(range(1,len(obj)+1)): return [obj[i+1] for i in range(len(obj))]
    return obj
runtime.globals().cjson=runtime.table_from(dict(encode=lambda t:json.dumps(native(t),ensure_ascii=False,separators=(",",":")),decode=lambda s:runtime.table_from(json.loads(s),recursive=True)))
for path in Path("scripts").rglob("*.lua"):
    runtime.execute("assert(loadfile(...))",path.as_posix())
for name in (sys.argv[1:] or ["pricing","rarity","workbench","rules","street","husk","rubbing","stall_safety","storage","comparison","modes","guide","shape","market","care"]):
    runtime.execute((Path("tests")/(name+".lua")).read_text(encoding="utf-8"))
