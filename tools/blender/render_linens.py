"""python tools/blender/render_linens.py
Pose the exported hot towel with its Luau springs. Include the fixed rail and
three hanging towels and a side view of the press on a real customer.
"""
import json, os, subprocess, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import render_body as rb

FILE = os.path.join(rb.OUT, "linens.json")
EXPORT = """
local cloth, md = load("shared/Towels"), load("shared/MeshData")
local d = md.decode(load("shared/meshes/HotTowel"))
local head = md.decode(load("shared/meshes/HeadData"))
local center, view = V3.new(0,3,-.11), {}
function view:headPosition() return center end
function view:towelSupport(axis)
    local reach = 0
    for i, p in head.positions do
        local tag = head.tags[i]
        if tag ~= "torso" and tag ~= "collar" and (tag ~= "neck" or p.Y >= 1.95) then
            reach = math.max(reach, (p-center):Dot(axis))
        end
    end
    self.axis, self.reach = axis, reach
    return reach
end
local links, bones = cloth.new(), {}
for _, b in d.bones do bones[b.name] = {Transform = CF.identity} end
local function draw(data)
    local p, n, delta = {}, {}, {}
    for _, b in data.bones do
        local origin = CF.new(b.position)
        local angle = if bones[b.name] then bones[b.name].Transform else CF.identity
        delta[b.name] = (delta[b.parent] or CF.identity) * origin * angle * origin:Inverse()
    end
    for i, s in data.skin do
        local at, normal = V3.zero, V3.zero
        for j, id in s.ids do
            local cf = delta[data.bones[id].name]
            at += (cf * data.positions[i]) * s.weights[j]
            normal += cf:VectorToWorldSpace(data.normals[i]) * s.weights[j]
        end
        p[i], n[i] = at, normal.Unit
    end
    if data == d then
        for i = 0, 23 do
            local aim = CF.new(center) * CF.Angles(math.sin(i)*.65, i*math.pi/12, i*.41) * CF.new(.16,-.85,.24)
            local placed = aim + cloth.clear(aim,view)
            for _, v in p do
                assert((placed*v-center):Dot(view.axis) >= view.reach+.03, "hot towel inside head")
            end
        end
    end
    emit({p=p, n=n, t=data.tris, c=data.colors})
end
for i = 0, 32 do
    local y = if i <= 5 then i*.2 elseif i <= 11 then 1 - (i-5)*.24 else -.44
    cloth.step(links, CF.new(0,y,0), 1/30, i>=18, bones)
    if i==0 or i==5 or i==11 or i==32 then draw(d) end
end
for _, id in {"LinenRail","HangingTowels"} do draw(md.decode(load("shared/meshes/"..id))) end
"""


def pictures():
    import meshkit as mk
    import numpy as np
    with open(FILE) as f:
        body, pieces = json.load(f)
    _, person = rb.studio(body)
    parts = [(np.array(s["p"]),np.array(s["t"])-1,np.array(s["c"])**2.2,np.array(s["n"])) for s in pieces]
    for i, part in enumerate(parts[:4]):
        mk.bl_render([part],os.path.join(rb.OUT,"hot%d"%i),[("x",(-3,1.55,-1.4),(0,0,-.21),1.5)],size=(500,420))
    mk.bl_render(parts[4:],os.path.join(rb.OUT,"rail"),[("x",(-2,.7,-6),(0,-.8,0),4.54)],size=(840,500))
    customer = person(body[3],*rb.LOOK["curvy"][:2],"relaxed","curvy","towel")
    p,t,c,n = parts[3]
    # +Y out at the face. Move only along the separating normal.
    R = np.array([[1,0,0],[0,0,-1],[0,1,0]])
    face = customer[-2][0]
    p = p@R + [.31,2.94,face[:,2].min()-.155]
    assert p[:,2].max() < face[:,2].min()-.03
    mk.bl_render(customer+[(p,t,c,n@R)],os.path.join(rb.OUT,"press"),
                 [("x",(6,3.7,-4),(.2,2.44,-.24),5.82)],size=(840,500))


def main():
    import luau_body
    from PIL import Image, ImageDraw, ImageFont, ImageEnhance
    os.makedirs(rb.OUT,exist_ok=True)
    rb.SHEETS["press"]=("",1,[("", "curvy", "regular", "stool", "towel", "relaxed", rb.Q)])
    with open(FILE,"w") as f:
        json.dump([rb.dump(["press"]),luau_body.dump(EXPORT)],f)
    subprocess.run([rb.BLENDER,"-b","--factory-startup","--python-exit-code","1","-P",os.path.abspath(__file__)],check=True)
    sheet = Image.new("RGB",(1680,954),"#fff9ec")
    draw = ImageDraw.Draw(sheet)
    font = ImageFont.truetype("arialbd.ttf",23)
    for i, (id, text) in enumerate(zip(["hot0","hot1","hot2","hot3","press","rail"],
                                      ["Rest","Wave up","Reverse","Press","Head clearance","Corner Shop"])):
        image = Image.open(os.path.join(rb.OUT,id+"_x.png")).convert("RGB")
        x,y = (i*420,0) if i<4 else ((i-4)*840,407)
        if i<4:
            image = image.resize((420,353), Image.LANCZOS)
        sheet.paste(ImageEnhance.Brightness(image).enhance(1.32),(x,y+48))
        draw.text((x+16,y+10),text,font=font,fill="#153e36")
    sheet.save(os.path.join(rb.ROOT,"design","png","art","cloth_and_chairs","linens.jpg"), quality=92)


if __name__ == "__main__":
    try:
        import bpy
    except ImportError:
        main()
    else:
        pictures()
