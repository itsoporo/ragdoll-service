"""Runs the game's own Luau (BodyPose, Chairs, Capes) outside Studio, for the design sheets and the Blender renders.

`dump(script)` runs `script` after the datatype shims of tools/analysis/selftest.luau, with `load(path)` = require and
`emit(value)` = one JSON line back. Needs tools/analysis/bin/luau.exe (tools/analysis/check.ps1 downloads it).
"""
import json, os, subprocess, tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
AN = os.path.join(ROOT, "tools", "analysis")

LIB = """
local function load(path) return requireShim(find(path)) end
local function json(v)
	local t = typeofShim(v)
	if t == "Vector3" then return string.format("[%.5f,%.5f,%.5f]", v.X, v.Y, v.Z) end
	if t == "Color3" then return string.format("[%.4f,%.4f,%.4f]", v.R, v.G, v.B) end
	if t == "CFrame" then return "[" .. json(v.Position) .. "," .. json(v.RightVector) .. "," .. json(v.UpVector) .. "," .. json(-v.LookVector) .. "]" end
	if t == "string" then return string.format("%q", v) end
	if t ~= "table" then return tostring(v) end
	local o = {}
	if #v > 0 or next(v) == nil then
		for i, x in v do o[i] = json(x) end
		return "[" .. table.concat(o, ",") .. "]"
	end
	for k, x in v do table.insert(o, json(tostring(k)) .. ":" .. json(x)) end
	return "{" .. table.concat(o, ",") .. "}"
end
local function emit(v) print("JSON" .. json(v)) end
-- world CFrame of every bone: `out` = Rig.out, chest = the Chest movement
local function world(bones, out, chest)
	local pos, W = {}, {}
	for _, b in bones do pos[b.name] = b.position end
	for _, b in bones do
		local cc = CF.new(b.position)
		local t = if b.name == "Chest" then cc:Inverse() * chest * cc else out[b.name] or CF.identity
		W[b.name] = (if b.parent then W[b.parent] else CF.identity) * CF.new(b.position - (if b.parent then pos[b.parent] else V3.zero)) * t
	end
	return W
end
"""


def dump(script, mesh_names=None):
    src = ["local SOURCES = {"]
    base = os.path.join(ROOT, "src", "shared")
    for d, dirs, files in os.walk(base):
        select = mesh_names is not None and d == os.path.join(base, "meshes")
        if select:
            dirs.clear()
        for f in files:
            if select and f.split("_")[0].split(".")[0] not in mesh_names:
                continue
            s = open(os.path.join(d, f), encoding="utf-8").read()
            if "Instance.new" in s:
                continue
            rel = "shared/" + os.path.relpath(os.path.join(d, f), base).replace("\\", "/")[:-5]
            eq = ""
            while "]" + eq + "]" in s:
                eq += "="
            src.append('["%s"] = [%s[%s]%s],' % (rel, eq, s, eq))
    src.append("}")
    shims = open(os.path.join(AN, "selftest.luau"), encoding="utf-8").read().split("-- Run ---")[0]
    with tempfile.TemporaryDirectory() as tmp:
        p = os.path.join(tmp, "dump.luau")
        open(p, "w", encoding="utf-8", newline="\n").write("\n".join(src) + "\n" + shims + LIB + script)
        r = subprocess.run([os.path.join(AN, "bin", "luau.exe"), "-O2", "--codegen", p], capture_output=True, text=True, encoding="utf-8")
    if r.returncode:
        raise RuntimeError(r.stdout[-2000:] + r.stderr[-2000:])
    return [json.loads(l[4:]) for l in r.stdout.splitlines() if l.startswith("JSON")]
