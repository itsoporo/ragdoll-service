"""Use launch_dump with the actual upgraded tools, stripe meshes, cosmetics and gestures."""

from pathlib import Path
import sys
import os
import inspect
import subprocess
import argparse

base = Path(__file__).resolve().parents[4] / "tools" / "blender"
home = base / "_out"
sys.path.insert(0, str(base))
import render_launch as r  # noqa: E402
from shots import scenes  # noqa: E402

r.SCENES = scenes
BLENDER = os.environ.get("BLENDER", r"C:\Program Files\Blender Foundation\Blender 4.4\blender.exe")

for name in scenes:
    scenes[name].setdefault("gloves", [])


def edit(src):
    client = Path(r.ROOT) / "src/client"
    parts = (client / "ToolDefs.luau").read_text(encoding="utf8")
    link = (
        (client / "Hands.luau")
        .read_text(encoding="utf8")
        .split("function Hands.linkMesh()")[1]
        .split("local linkPart")[0]
    )
    add = parts[parts.index("DEFS.foam = {") : parts.index("DEFS.cup = {")]
    # Match the Luau seams used by render_launch.dump without changing shared sources.
    if not all(
        k in src
        for k in (
            "local function clippers()",
            "local CLIP, GRIP = clippers()",
            "local W = posed(d.bones",
            "arm = arm, parts = parts",
        )
    ):
        raise RuntimeError("launch_dump.luau changed. Recheck the v2 tool and skin adapter.")
    src = (
        src.replace("local function clippers()", "local function partsFor(id)")
        .replace(
            "--CLIPPERS--",
            """
    local UPCYL = CF.Angles(0,0,math.pi/2)
    local PENCIL = CF.new(-.12,.05,0)*aim(V3.new(-.25,-.55,-.8))*CF.new(0,0,.15)
    --CLIPPERS--
    """
            + add,
        )
        .replace("DEFS.clippers.build(nil)", "if id ~= 'clippers' then DEFS[id].build(nil) end")
        .replace("return parts, DEFS.clippers.grip", "return parts, DEFS[id].grip")
    )
    src = src.replace(
        "local CLIP, GRIP = clippers()",
        """
local function links()
    local Vector2, Vector3, Color3 = V2, V3, C3
"""
        + link.replace("Vector2.zero", "{}")
        + """
local sleeve = links()
local Path = requireShim(find("shared/ArmPath"))
local signs = requireShim(find("shared/Gestures")).BY_ID
local models = data("ToolData").tools
local function held(id)
    local info = models[id]
    if not info then return partsFor(id) end
    local p = info.grip
    local at = vec(p)
    return {}, CF.lookAt(at,at+V3.new(p[4],p[5],p[6]),V3.new(p[7],p[8],p[9]))
end
local function addmesh(dst, d, frame, scale, colour, first, last)
    local idx = {}
    for i=first or 1,last or #d.tris do
        local t={}
        for k,j in d.tris[i] do
            if not idx[j] then
                local p=d.positions[j]
                p=V3.new(p.X*scale.X,p.Y*scale.Y,p.Z*scale.Z)
                table.insert(dst.P,frame*p)
                table.insert(dst.N,turned(frame,d.normals[j]))
                table.insert(dst.C,colour or d.colors[j])
                idx[j]=#dst.P
            end
            t[k]=idx[j]
        end
        table.insert(dst.T,t)
    end
end
local function extend(g, out, root, tool, back, elbow, s)
    local frames={}
    local n,pitch=Path.links(back,back+(elbow-back)*.6667,s+(elbow-s)*.6667,s,.42,24,frames)
    local tone = g.sleeve or {38,132,170}
    for i=1,n do
        local width=.36+.02*math.min(i-1,6)
        local c=C3.fromRGB(table.unpack(tone))
        if i%2==0 then c=c:Lerp(C3.fromRGB(255,246,226),.45) end
        addmesh(out,sleeve,frames[i],V3.new(pitch*1.3,width,width),c)
    end
    if not tool then return end
    local id=g.tool.id
    if id=="clippers" then
        local src=data("ClipperData")
        local d=MD.decode(table.clone(src))
        local copy = table.clone(d)
        copy.colors, copy.tris = {}, {}
        for i,c in d.colors do
            local hex=src.pieces[d.tags[i]].color
            local function val(k) return tonumber(string.sub(hex,k,k+1),16)/255 end
            copy.colors[i]=C3.new(c.R*val(2),c.G*val(4),c.B*val(6))
        end
        for _,t in d.tris do
            local tag=d.tags[t[1]]
            if not tag:find("guard") or tag=="guard"..tostring(g.tool.guard or 2) then table.insert(copy.tris,t) end
        end
        addmesh(out,copy,tool,V3.one)
    elseif models[id] then
        local info = models[id]
        local d = MD.decode(table.clone(data(info.set)))
        for name, part in info.parts do
            local cf = tool
            if part.kind=="turn" then
                local p = vec(part.at)
                local amount = g.tool.amount or part.rest
                local a = part.range[1]*(1-amount)+part.range[2]*amount
                cf *= CF.new(p)*CF.fromAxisAngle(vec(part.axis),math.rad(a))*CF.new(-p)
            end
            for _,m in part.groups do addmesh(out,d,cf,V3.one,nil,m[2],m[3]) end
        end
    end
end
""",
    )
    src = src.replace(
        "local root, tool",
        """if g.sign then
        for b,r in signs[g.sign].pose do pose[b]={rot={r.X,r.Y*flip,r.Z*flip}} end
    end
    local CLIP, GRIP
    if g.tool then CLIP, GRIP = held(g.tool.id) end
    local root, tool""",
    )
    src = src.replace(
        "return { P = P, N = N, T = handD.tris, C = handD.colors, arm = arm, parts = parts }",
        """local out = { P=P,N=N,T=table.clone(handD.tris),C=table.clone(handD.colors),parts=parts }
    extend(g,out,root,tool,back,elbow,s)
    return out""",
    )
    src = src.replace(
        "local W = posed(d.bones",
        """if who.mask or who.makeup then
        if who.mask then
            for i,v in state.face do
                local p=headD.positions[v]
                if p.Z < -0.22 and p.Y>2.02 and (p.X>who.mask or p.Y<2.30) and headD.tags[v]~="lip" and (math.abs(p.X)>.52 or p.Y>2.64 or p.Y<2.25) then state.mask[i]=true end
            end
            skin:setMaskSet(.1)
        end
        for k,idx in who.makeup or {} do
            for _,j in state.zones[k] do state.makeup[k][j]=idx end
        end
        skin:sync()
        skin.img.WritePixelsBuffer=function(self,pt,size,b) skin.base=b end
        skin:_composite(0,0,511,511)
    end
    local W = posed(d.bones""",
    )
    return src


def run(names, draft):
    dest = home / ("v2-draft" if draft else "v2")
    dest.mkdir(exist_ok=True, parents=True)
    # Bake the Luau export for Blender, one batch per camera group.
    print("Dump", names, flush=True)
    raw = r.dump(names, edit=edit)
    (dest / "launch.json").write_text(raw, encoding="utf8")
    print("Luau done", len(raw), flush=True)
    # Run a private copy of the v1 Blender function. The original CLI and its outputs stay intact.
    script = inspect.getsource(r.render)
    if not all(
        k in script
        for k in (
            'sc.render.film_transparent = "backdrop" in S',
            "24 if draft else 128",
            "v // (2 if draft else 1)",
        )
    ):
        raise RuntimeError("render_launch.py changed. Recheck the v2 camera and sample overrides.")
    script = script.replace("24 if draft else 128, True, 5", "4 if draft else 32, True, 3")
    script = script.replace("v // (2 if draft else 1)", 'v // (4 if draft and S["room"] else 2 if draft else 1)')
    script = script.replace(
        'sc.render.film_transparent = "backdrop" in S',
        '''sc.render.film_transparent = False
        if "backdrop" in S:
            nodes = w.node_tree.nodes
            links = w.node_tree.links
            lightpath = nodes.new("ShaderNodeLightPath")
            cat = nodes.new("ShaderNodeTexCoord")
            radius = nodes.new("ShaderNodeVectorMath")
            radius.operation = 'DISTANCE'
            links.new(cat.outputs['Window'], radius.inputs[0])
            radius.inputs[1].default_value = (.50,.54,0)
            factor = nodes.new("ShaderNodeMath")
            factor.operation='MULTIPLY'
            factor.inputs[1].default_value=1.48
            links.new(radius.outputs['Value'],factor.inputs[0])
            mix = nodes.new("ShaderNodeMixRGB")
            links.new(factor.outputs[0], mix.inputs[0])
            for j,v in enumerate(S["backdrop"]): mix.inputs[1+j].default_value=(*lin(hexc(v)),1)
            plate = nodes.new("ShaderNodeBackground")
            links.new(mix.outputs[0], plate.inputs[0])
            m = nodes.new("ShaderNodeMixShader")
            links.new(lightpath.outputs[0],m.inputs[0])
            links.new(bg.outputs[0],m.inputs[1])
            links.new(plate.outputs[0],m.inputs[2])
            links.new(m.outputs[0],nodes.get("World Output").inputs[0])
        if S["room"]:
            cd.dof.use_dof=True
            cd.dof.focus_distance=(A(S["eye"])-A(S["look"])).dot(A(S["eye"])-A(S["look"]))**.5-.72
            cd.dof.aperture_fstop=.65
        sc.cycles.use_adaptive_sampling=True
        sc.cycles.adaptive_threshold=.055 if draft else .025
        if hip:
            p=bpy.context.preferences.addons["cycles"].preferences
            p.compute_device_type="HIP"
            p.refresh_devices()
            for device in p.devices: device.use = device.type=="HIP" and "RX" in device.name
        sc.cycles.device="GPU" if hip else "CPU"
        sc.cycles.seed=157
        sc.render.threads_mode="FIXED"
        sc.render.threads=8
        sc.render.image_settings.file_format="PNG"''',
    )
    script = (
        script.replace('color_mode = "RGBA"', 'color_mode = "RGB"')
        .replace("450, 3.5", "520, 4.5")
        .replace("260, 5", "320, 5")
        .replace("240, 2.5", "315, 3.5")
    )
    script = (
        """import bpy, numpy,math,json,os,sys
p=bpy.context.preferences.addons['cycles'].preferences
hip=False
try:
    p.compute_device_type='HIP'
    p.refresh_devices()
    for d in p.devices:
        d.use=d.type=="HIP" and "RX" in d.name
        hip=hip or d.use
except (AttributeError, TypeError, RuntimeError): pass
"""
        + f"OUT={str(dest)!r}\nSCENES={repr({n: scenes[n] for n in names})}\n"
        + script
        + f"\nrender({names!r},{draft!r})"
    )
    (dest / "render.py").write_text(script, encoding="utf8")
    with open(dest / "log.txt", "w") as log:
        ret = subprocess.run(
            [BLENDER, "-b", "--factory-startup", "--python-exit-code", "1", "-P", str(dest / "render.py")],
            stdout=log,
            stderr=log,
        )
    if ret.returncode:
        raise SystemExit((dest / "log.txt").read_text()[-1600:])
    print("Done", names, flush=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--draft", action="store_true", help="Reduce resolution and samples for staging")
    parser.add_argument("names", nargs="*", help="By default, render every camera")
    options = parser.parse_args()
    names = options.names or list(scenes)
    unknown = set(names) - scenes.keys()
    if unknown:
        parser.error(f"Unknown camera(s) {sorted(unknown)}. Choices are {list(scenes)}")
    for i in range(0, len(names), 7):
        run(names[i : i + 7], options.draft)
