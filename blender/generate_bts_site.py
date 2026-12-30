"""Generate the original Red Dwarf communications relay; Blender Z-up, metres.
Run: blender -b -t 4 -P blender/generate_bts_site.py
Separate, centred GLB exports + editable assembled Blender source.
"""
import bpy
import math
import sys
from mathutils import Vector, Quaternion
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "assets/models"
TEX = ROOT / "assets/textures"
bpy.ops.wm.read_factory_settings(use_empty=True)

def material(name, color, metallic=0.0, roughness=.65, tex=None, emission=0):
    m = bpy.data.materials.new(name); m.use_nodes = True
    m.diffuse_color = (*color, 1)
    p = m.node_tree.nodes.get("Principled BSDF")
    p.inputs["Base Color"].default_value = (*color, 1)
    p.inputs["Metallic"].default_value = metallic
    p.inputs["Roughness"].default_value = roughness
    if tex:
        for key, suffix in [("Base Color", "albedo"), ("Roughness", "rough"), ("Normal", "normal")]:
            path = TEX / f"{tex}_{suffix}.png"
            if not path.exists(): continue
            t = m.node_tree.nodes.new("ShaderNodeTexImage")
            t.image = bpy.data.images.load(str(path), check_existing=True)
            if key != "Base Color": t.image.colorspace_settings.name = "Non-Color"
            if key == "Normal":
                n = m.node_tree.nodes.new("ShaderNodeNormalMap"); n.inputs["Strength"].default_value = .6
                m.node_tree.links.new(t.outputs["Color"], n.inputs["Color"]); m.node_tree.links.new(n.outputs["Normal"], p.inputs[key])
            else: m.node_tree.links.new(t.outputs["Color"], p.inputs[key])
    if emission:
        p.inputs["Emission Color"].default_value = (*color, 1)
        p.inputs["Emission Strength"].default_value = emission
    return m

steel = material("Relay • weathered gunmetal",(.19,.22,.24),.65,.58,"outpost_frame")
red = material("Relay • oxide safety orange",(.48,.115,.045),.35,.65)
ivory = material("Relay • faded ivory paint",(.68,.65,.55),.28,.66)
dark = material("Relay • graphite",(.045,.055,.06),.45,.76,"prop_gunmetal")
concrete = material("Relay • dusty foundation",(.30,.28,.24),.02,.9,"outpost_wall")
teal = material("Relay • station panels",(.095,.25,.27),.28,.65,"outpost_teal")
alum = material("Relay • antenna ceramic",(.64,.71,.72),.15,.48)
rubber = material("Relay • cable jacket",(.026,.034,.038),.12,.8)
amber = material("Relay • amber indicator",(.95,.48,.09),.08,.36,emission=2.8)
beacon = material("Relay • obstruction light",(.95,.035,.012),.05,.3,emission=5.0)
cyan = material("Relay • equipment status",(.1,.8,.65),.08,.3,emission=1.8)
black = material("Relay • vent cavity",(.012,.016,.02),.05,.88)
letter = material("Relay • stencilled labels",(.86,.81,.63),.02,.65)

class Batch:
    def __init__(self, name):
        self.name=name; self.v=[]; self.faces=[]; self.mat=[]; self.uv=[]; self.materials=[]
    def poly(self, verts, material, faces):
        offset=len(self.v); self.v.extend([tuple(v) for v in verts])
        if material not in self.materials: self.materials.append(material)
        idx=self.materials.index(material)
        for face in faces:
            self.faces.append(tuple(offset+i for i in face)); self.mat.append(idx)
            self.uv.append([(0,0),(1,0),(1,1),(0,1)] if len(face)==4 else [(0.5+0.5*math.cos(2*math.pi*i/len(face)),.5+.5*math.sin(2*math.pi*i/len(face))) for i in range(len(face))])
    def box(self, center, size, mat, q=None):
        c=Vector(center); x,y,z=[k/2 for k in size]
        v=[Vector((a*x,b*y,d*z)) for a,b,d in [(-1,-1,-1),(1,-1,-1),(1,1,-1),(-1,1,-1),(-1,-1,1),(1,-1,1),(1,1,1),(-1,1,1)]]
        self.poly([c+(q@p if q else p) for p in v], mat, [(3,2,1,0),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)])
    def beam(self,a,b,w,mat,d=None):
        a,b=Vector(a),Vector(b); delta=b-a
        self.box((a+b)/2,(w,d or w,delta.length),mat,delta.to_track_quat('Z','Y'))
    def cyl(self,a,b,r,mat,n=12,r2=None):
        a,b=Vector(a),Vector(b); direction=b-a; q=direction.to_track_quat('Z','Y')
        verts=[]
        for c,rad in [(a,r),(b,r if r2 is None else r2)]:
            verts.extend([c+q@Vector((rad*math.cos(i*2*math.pi/n),rad*math.sin(i*2*math.pi/n),0)) for i in range(n)])
        faces=[tuple(reversed(range(n))),tuple(range(n,n*2))]
        faces.extend((i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n))
        self.poly(verts,mat,faces)
    def dish(self,center,direction,r):
        center=Vector(center); direction=Vector(direction).normalized(); q=direction.to_track_quat('Z','Y')
        # Parabolic antenna with a thick dark rim and radial ring structure.
        n=24; rings=5; vertices=[center]
        for j in range(1,rings+1):
            a=r*j/rings
            for i in range(n):
                theta=i*2*math.pi/n
                vertices.append(center+q@Vector((a*math.cos(theta),a*math.sin(theta),.31*(a/r)**2)))
        faces=[(0,1+i,1+(i+1)%n) for i in range(n)]
        for j in range(rings-1):
            for i in range(n):
                k=1+j*n+i; l=1+j*n+(i+1)%n
                faces.append((k,k+n,l+n,l))
        # Make double-sided dish via a solid second face layer.
        self.poly(vertices,alum,faces)
        self.poly([v-direction*.055 for v in vertices],steel,[tuple(reversed(f)) for f in faces])
        for i in range(n):
            a=vertices[1+(rings-1)*n+i]; b=vertices[1+(rings-1)*n+(i+1)%n]
            self.cyl(a,b,.035,dark,6)
        tip=center+direction*.79
        self.cyl(center,tip,.043,steel,8)
        self.cyl(tip-direction*.10,tip+direction*.12,.11,ivory,10)
        for i in [0,8,16]:
            self.beam(vertices[1+(rings-1)*n+i],tip,.035,steel)
    def make(self, collection):
        mesh=bpy.data.meshes.new(self.name); mesh.from_pydata(self.v,[],self.faces); mesh.update()
        for m in self.materials: mesh.materials.append(m)
        uv=mesh.uv_layers.new(name="UVMap")
        for p,mat,coords in zip(mesh.polygons,self.mat,self.uv):
            p.material_index=mat
            for i,coord in zip(p.loop_indices,coords): uv.data[i].uv=coord
        obj=bpy.data.objects.new(self.name,mesh); collection.objects.link(obj)
        return obj

def coll(name):
    c=bpy.data.collections.new(name); bpy.context.scene.collection.children.link(c); return c

def text_mesh(name, value, location, size, collection, mat, rotation=(math.pi/2,0,0)):
    curve=bpy.data.curves.new(name,"FONT"); curve.body=value; curve.size=size; curve.align_x='CENTER'; curve.extrude=.004
    ob=bpy.data.objects.new(name,curve); collection.objects.link(ob); ob.location=location; ob.rotation_euler=rotation
    ob.data.materials.append(mat); bpy.ops.object.select_all(action='DESELECT'); ob.select_set(True); bpy.context.view_layer.objects.active=ob; bpy.ops.object.convert(target='MESH')
    return bpy.context.object

tower=coll("BTS • lattice tower")
shelter=coll("BTS • equipment shelter")
frame=Batch("Lattice members")
detail=Batch("Tower foundations and cable ladder")
radio=Batch("Sector aerials and microwave dishes")

# 8 lattice bays, 32m truss plus antenna arrays and lightning mast.
levels=[.40,4.45,8.5,12.55,16.6,20.65,24.7,28.75,32.8]
def corner(i,z):
    spread=2.35-(2.35-.76)*(z-.40)/(32.8-.40)
    a,b=[(-1,-1),(1,-1),(1,1),(-1,1)][i]
    return Vector((a*spread,b*spread,z))
for j,z in enumerate(levels):
    for i in range(4):
        a=corner(i,z); b=corner((i+1)%4,z)
        frame.beam(a,b,.105,steel)
        if j<len(levels)-1:
            top=corner(i,levels[j+1]); top_next=corner((i+1)%4,levels[j+1])
            coating=red if j in [2,3,6,7] else ivory
            frame.beam(a,top,.21 if j<4 else .155,coating)
            frame.beam(a,top_next,.095 if j<4 else .075,coating)
            frame.beam(b,top,.095 if j<4 else .075,steel)
        if j==0:
            detail.box((a.x,a.y,.17),(1.10,1.10,.46),concrete)
            detail.box((a.x,a.y,.42),(.66,.66,.12),dark)
            for dx in [-.24,.24]:
                for dy in [-.24,.24]: detail.cyl((a.x+dx,a.y+dy,.42),(a.x+dx,a.y+dy,.54),.045,steel,6)
        else:
            detail.box(a,(.34,.34,.16),dark)
# Central service ladder and descending feeder lines, protected at ground.
for x in [-.27,.27]:
    detail.beam((x,-.85,.65),(x,-.85,32.85),.07,steel)
for i in range(104):
    z=.75+i*.306
    detail.beam((-.27,-.85,z),(.27,-.85,z),.048,ivory)
for x in [.43,.56,.69]:
    detail.cyl((x,-.64,.4),(x,-.64,33.65),.034,rubber,8)
for z in [4.45,12.55,20.65,28.75]:
    detail.box((0,-.85,z),(.9,.28,.12),dark)
# Move the ground control cabinet left of the service ladder, with its own plinth.
cabinet_x = -1.30
detail.box((cabinet_x,-.85,.14),(.98,.54,.28),concrete)
detail.box((cabinet_x,-.85,.87),(1.05,.48,1.18),teal)
detail.box((cabinet_x,-1.10,1.10),(.7,.035,.15),red)
# Upper technician platform with open-grid edge and guard rails.
detail.box((0,0,32.86),(2.65,2.65,.16),dark)
for i in range(-5,6):
    detail.beam((i*.235,-1.28,32.97),(i*.235,1.28,32.97),.045,steel)
for i in range(4):
    x,y=[(-1.25,-1.25),(1.25,-1.25),(1.25,1.25),(-1.25,1.25)][i]
    nx,ny=[(-1.25,-1.25),(1.25,-1.25),(1.25,1.25),(-1.25,1.25)][(i+1)%4]
    detail.beam((x,y,32.96),(x,y,34.0),.065,red)
    detail.beam((x,y,34.0),(nx,ny,34.0),.055,ivory)
    detail.beam((x,y,33.49),(nx,ny,33.49),.045,steel)
# Three sectors, twin rectangular directional panels each.
for i in range(3):
    angle=i*math.tau/3+math.pi/6; normal=Vector((math.cos(angle),math.sin(angle),0)); tangent=Vector((-normal.y,normal.x,0))
    q=Quaternion((0,0,1), angle-math.pi/2)
    for z in [33.3,35.1]:
        radio.beam(normal*.25+Vector((0,0,z)),normal*1.43+Vector((0,0,z)),.12,steel)
    for off in [-.37,.37]:
        pos=normal*1.54+tangent*off+Vector((0,0,34.55))
        radio.box(pos,(.47,.20,2.72),dark,q)
        radio.box(pos+normal*.12,(.42,.16,2.58),alum,q)
        for z in [-1.09,1.09]:
            radio.box(pos+Vector((0,0,z)),(.48,.25,.11),ivory,q)
        radio.cyl(pos-Vector((0,0,1.42)), normal*.75+tangent*off+Vector((0,0,32.95)),.035,rubber,8)
    # Radio box mounted on tower behind antennas.
    radio.box(normal*.75+Vector((0,0,33.4)),(.46,.31,.65),teal,q)
for ang,z,r in [(math.pi/2,26.7,.92),(math.pi*1.14,22.9,.69)]:
    norm=Vector((math.cos(ang),math.sin(ang),0)); p=norm*1.76+Vector((0,0,z))
    radio.beam(norm*.40+Vector((0,0,z)),p,.16,steel); radio.dish(p,norm,r)
radio.cyl((0,0,32.85),(0,0,36.77),.115,steel,12)
radio.cyl((0,0,36.77),(0,0,37.18),.26,dark,12)
radio.cyl((0,0,37.18),(0,0,37.46),.22,beacon,16)
radio.cyl((0,0,37.46),(0,0,37.60),.24,dark,12)
radio.cyl((0,0,37.60),(0,0,38.20),.035,ivory,8)
frame.make(tower); detail.make(tower); radio.make(tower)

shell=Batch("Shelter steel shell")
parts=Batch("Shelter fittings and equipment")
# 5.0x3.8m shelter, entry on -Y, with no wall across the 1.46m doorway.
shell.box((0,0,.07),(5.3,4.10,.24),concrete)
shell.box((0,-2.14,.06),(2.20,.53,.16),concrete)
shell.box((0,1.88,1.61),(5.0,.16,2.90),teal)
for x in [-2.42,2.42]:
    shell.box((x,0,1.61),(.16,3.76,2.90),teal)
for x in [-1.62,1.62]: shell.box((x,-1.88,1.61),(1.76,.16,2.90),teal)
shell.box((0,-1.88,2.77),(1.48,.16,.58),teal)
for x in [-2.48,2.48]:
    for y in [-1.90,1.90]: shell.box((x,y,1.64),(.23,.23,3.08),dark)
shell.box((0,0,3.14),(5.32,4.12,.19),dark)
shell.box((0,0,3.27),(5.15,3.98,.13),ivory)
# Panel ribs and roof edge band.
for x in [-2.43,2.43]:
    for y in [-1.35,-.65,.05,.75,1.42]:
        parts.box((x+(0.10 if x>0 else -.10),y,1.67),(.075,.065,2.55),steel)
for x in [-1.8,-.9,0,.9,1.8]: parts.box((x,1.98,1.63),(.07,.07,2.62),steel)
for x in [-2.48,2.48]:
    parts.box((x,0,.44),(.19,3.88,.19),red)
    parts.box((x,0,2.87),(.19,3.90,.15),steel)
for y in [-1.96,1.96]:
    parts.box((0,y,3.02),(5.0,.13,.13),red)
for x in [-.78,.78]: parts.box((x,-2.00,1.32),(.12,.17,2.35),steel)
parts.box((0,-2.00,2.54),(1.68,.17,.14),steel)
# Open sliding door parked on the left side, rail and recessed grip.
parts.box((-1.57,-2.07,1.34),(1.43,.13,2.35),dark)
parts.box((-1.57,-2.15,1.34),(1.28,.035,2.12),teal)
parts.box((-1.13,-2.185,1.22),(.08,.10,.34),steel)
parts.box((-.79,-2.09,2.56),(3.18,.22,.14),steel)
parts.box((0,-1.98,2.80),(1.63,.07,.16),black)
parts.box((0,-2.025,2.80),(1.22,.04,.065),amber)
# Exterior power/environment control cabinet and vent.
parts.box((1.68,-2.03,1.43),(.94,.27,1.38),dark)
parts.box((1.68,-2.19,1.43),(.80,.06,1.20),ivory)
parts.box((1.68,-2.23,1.72),(.49,.028,.27),black)
for i in range(6): parts.box((1.68,-2.25,1.60-i*.095),(.46,.025,.035),dark)
parts.box((1.61,-2.255,1.77),(.10,.02,.055),cyan)
parts.box((1.77,-2.255,1.77),(.10,.02,.055),amber)
# Outdoor HVAC box, twin circular fan grilles and pipe.
parts.box((2.72,.68,.97),(.54,1.66,1.25),steel)
for y in [.27,1.10]:
    parts.cyl((3.01,y,1.03),(3.07,y,1.03),.32,black,16)
    parts.cyl((3.07,y,1.03),(3.09,y,1.03),.075,steel,10)
    for i in range(-3,4):
        offset=i*.077
        parts.beam((3.09,y+offset,1.03-.25),(3.09,y+offset,1.03+.25),.028,steel)
parts.cyl((2.8,-.1,1.55),(2.8,-.1,2.87),.055,rubber,8)
parts.cyl((2.8,-.1,2.87),(2.44,-.1,2.87),.055,rubber,8)
# Three squat comms racks inside with panel switches, ventilation, and handles.
for x in [-1.62,0,1.62]:
    parts.box((x,1.28,1.23),(1.12,.82,2.08),dark)
    parts.box((x,.85,1.23),(1.02,.07,1.97),steel)
    for j in range(7):
        z=.42+j*.26
        parts.box((x,.797,z),(.91,.065,.205),black)
        parts.box((x-.28,.758,z),(.22,.025,.075),ivory)
        parts.box((x+.28,.752,z),(.09,.025,.062),cyan if j%3 else amber)
        for k in range(3): parts.box((x-.05+k*.078,.753,z-.045),(.055,.018,.027),steel)
    parts.box((x-.43,.72,1.27),(.055,.10,.85),steel)
# Feeders exit the shelter's back/left wall.
for y in [-.22,0,.22]:
    parts.cyl((-2.53,y,.58),(-2.92,y,.58),.055,rubber,8)
    parts.cyl((-2.92,y,.58),(-2.92,y,.22),.055,rubber,8)
parts.box((0,.30,2.99),(1.9,.21,.09),dark)
parts.box((0,.30,2.93),(1.72,.12,.035),amber)
shell.make(shelter); parts.make(shelter)
text_mesh("Station ID","RELAY", (1.60,-1.985,2.48), .29,shelter,letter)
text_mesh("Safety label","COMMS", (-1.57,-2.174,2.12),.20,shelter,letter)

# Assemble the editable blend at in-game positions. Export each collection
# with its local origin at zero: the Godot scene controls the offset.
def export_collection(collection, filename):
    bpy.ops.object.select_all(action="DESELECT")
    for ob in collection.objects: ob.select_set(True)
    bpy.context.view_layer.objects.active=next(iter(collection.objects))
    bpy.ops.export_scene.gltf(filepath=str(OUT/filename),export_format="GLB",use_selection=True,export_apply=True,export_yup=True)

# Pack linked texture sources so the editable Blender file is portable.
bpy.ops.file.pack_all()
export_collection(tower,"prop_bts_tower.glb")
if "--tower-only" not in sys.argv:
    export_collection(shelter,"prop_bts_shelter.glb")
for ob in tower.objects: ob.location.x-=3.6
for ob in shelter.objects: ob.location.x+=3.4
bpy.ops.object.select_all(action="DESELECT")
for ob in tower.objects: ob.select_set(True)
bpy.context.view_layer.objects.active=next(iter(tower.objects))
for screen in bpy.data.screens:
    for area in screen.areas:
        if area.type=="VIEW_3D":
            area.spaces.active.region_3d.view_distance=48
            area.spaces.active.region_3d.view_location=Vector((0,0,18))
            area.spaces.active.region_3d.view_rotation=Quaternion((0.792,0.494,0.188,0.295)).normalized()
            area.spaces.active.shading.color_type="MATERIAL"
bpy.context.preferences.filepaths.save_version = 0
bpy.ops.wm.save_as_mainfile(filepath=str(ROOT/"blender/bts_relay_site.blend"))
print("BTS assets exported:",len(tower.objects),len(shelter.objects))
