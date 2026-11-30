import bpy, math
from mathutils import Vector
from pathlib import Path
"""Original visual-only refinement of the existing NostOnline astral echo.
No animation, target, collider or other game asset is altered."""

ROOT=Path(__file__).resolve().parents[1]
OUT=ROOT/'assets/art/astral-sanctuary-v2'
OUT.mkdir(parents=True,exist_ok=True)
bpy.ops.object.select_all(action='SELECT')
bpy.ops.object.delete(use_global=False)
for mat in bpy.data.materials:
    if mat.users==0:bpy.data.materials.remove(mat)
bpy.context.scene.unit_settings.system='METRIC'
bpy.context.scene.unit_settings.scale_length=1

def material(name,color,rough,metal=0,emission=None,strength=0):
    m=bpy.data.materials.new(name);m.diffuse_color=(*color,1);m.use_nodes=True
    b=m.node_tree.nodes.get('Principled BSDF')
    b.inputs['Base Color'].default_value=(*color,1)
    b.inputs['Roughness'].default_value=rough
    b.inputs['Metallic'].default_value=metal
    if emission:
        b.inputs['Emission Color'].default_value=(*emission,1)
        b.inputs['Emission Strength'].default_value=strength
    return m
# Original materials; linear color values in Blender's physically based shader.
stone=material('01_Obsidian_slate',(0.050,0.092,0.115),0.73,0.06)
steel=material('02_Astral_blue_alloy',(0.105,0.205,0.245),0.38,0.59)
bronze=material('03_Aged_bronze',(0.28,0.145,0.066),0.50,0.60)
gold=material('04_Etched_gold_trim',(0.66,0.39,0.11),0.32,0.69)
dark=material('05_Deep_recess',(0.021,0.035,0.055),0.77,0.18)
gem=material('06_Aether_crystal',(0.035,0.46,0.50),0.22,0.13,(0.05,0.76,0.82),2.4)
pearl=material('07_Celestial_ivory',(0.55,0.52,0.37),0.52,0.18)
parts=[]
def finish(obj,name,mat,smooth=True,bevel=0):
    obj.name=name;obj.data.materials.append(mat)
    bpy.context.view_layer.objects.active=obj
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    if bevel:
        mod=obj.modifiers.new('Stone and metal bevel','BEVEL');mod.width=bevel;mod.segments=3;mod.limit_method='ANGLE'
        for p in obj.data.polygons:p.use_smooth=False
        n=obj.modifiers.new('Custom shaded bevel','WEIGHTED_NORMAL')
        n.keep_sharp=True
    elif smooth:
        for p in obj.data.polygons:p.use_smooth=True
    parts.append(obj);return obj

def orb(name,loc,scale,mat,segments=20,rings=12):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segments,ring_count=rings,location=loc)
    o=bpy.context.object;o.scale=scale
    return finish(o,name,mat)

def block(name,loc,scale,mat,bevel=.028,rot=(0,0,0)):
    bpy.ops.mesh.primitive_cube_add(size=1,location=loc,rotation=rot)
    o=bpy.context.object;o.scale=scale
    return finish(o,name,mat,False,bevel)

def lathe(name,loc,profile,mat,sides=20,rotation=None):
    verts=[];faces=[]
    for z,rx,ry in profile:
        for i in range(sides):
            a=2*math.pi*i/sides
            verts.append((math.cos(a)*rx,math.sin(a)*ry,z))
    for j in range(len(profile)-1):
        for i in range(sides):
            a=j*sides+i;b=j*sides+(i+1)%sides;faces.append((a,b,b+sides,a+sides))
    faces.append(tuple(i for i in reversed(range(sides))))
    faces.append(tuple((len(profile)-1)*sides+i for i in range(sides)))
    mesh=bpy.data.meshes.new(name);mesh.from_pydata(verts,[],faces);mesh.update()
    obj=bpy.data.objects.new(name,mesh);bpy.context.collection.objects.link(obj)
    obj.location=loc
    if rotation is not None:obj.rotation_euler=rotation
    # UVs for optional PBR maps; ring coordinate follows each sculpted surface.
    uv=mesh.uv_layers.new(name='UVMap')
    maxz=max(x[0] for x in profile);minz=min(x[0] for x in profile)
    for poly in mesh.polygons:
        for li in poly.loop_indices:
            idx=mesh.loops[li].vertex_index
            uv.data[li].uv=(float(idx%sides)/sides,(verts[idx][2]-minz)/max(maxz-minz,.001))
    return finish(obj,name,mat,True,0)

def ring(name,loc,major,minor,mat,rotation=(0,0,0)):
    bpy.ops.mesh.primitive_torus_add(major_segments=32,minor_segments=8,location=loc,rotation=rotation,major_radius=major,minor_radius=minor)
    return finish(bpy.context.object,name,mat)

def connector(name,pa,pb,rad,mat):
    a=Vector(pa);b=Vector(pb);vec=b-a
    bpy.ops.mesh.primitive_cylinder_add(vertices=16,radius=rad,depth=vec.length,location=(a+b)*.5)
    obj=bpy.context.object;obj.rotation_euler=vec.to_track_quat('Z','Y').to_euler()
    return finish(obj,name,mat)

def boot_loft(name,x,profile,mat):
    """Tapered elliptical shoe with a flat grounded underside and rolled toe.
    profile entries are longitudinal sections (y, radius, bottom, top)."""
    verts=[];faces=[]
    for y,w,b,t in profile:
        h=t-b
        section=[(-w*.68,b),(w*.68,b),(w,b+h*.21),(w*.90,b+h*.63),
                 (w*.50,t),(-w*.50,t),(-w*.90,b+h*.63),(-w,b+h*.21)]
        verts.extend((x+u,y,z) for u,z in section)
    sides=8
    for j in range(len(profile)-1):
        for k in range(sides):
            a=j*sides+k;b=j*sides+(k+1)%sides
            faces.append((a,b,b+sides,a+sides))
    faces.extend((tuple(reversed(range(sides))),tuple((len(profile)-1)*sides+k for k in range(sides))))
    mesh=bpy.data.meshes.new(name);mesh.from_pydata(verts,[],faces);mesh.update()
    obj=bpy.data.objects.new(name,mesh);bpy.context.collection.objects.link(obj)
    return finish(obj,name,mat,True,.006)

def carved_panel(name,outline,y_edge,y_center,mat):
    """Faceted original shield-like ornament with a central carved ridge."""
    verts=[(x,y_edge,z) for x,z in outline]
    verts.append((sum(x for x,z in outline)/len(outline),y_center,
                  sum(z for x,z in outline)/len(outline)))
    center=len(outline)
    faces=[(center,(i+1)%center,i) for i in range(center)]
    mesh=bpy.data.meshes.new(name);mesh.from_pydata(verts,[],faces);mesh.update()
    obj=bpy.data.objects.new(name,mesh);bpy.context.collection.objects.link(obj)
    return finish(obj,name,mat,False,.004)

# Sculpted shoes and tapered layered greaves, grounded on a flat sole.
for side in [-1,1]:
    x=.17*side
    boot_loft('Tapered dark sole',x,[(.125,.069,.008,.045),(.071,.106,0,.045),(-.092,.114,0,.043),(-.23,.100,0,.037),(-.275,.061,.018,.043)],dark)
    boot_loft('Sculpted ankle and toe armor',x,[(.108,.070,.041,.144),(.055,.100,.042,.187),(-.060,.111,.039,.135),(-.184,.099,.038,.090),(-.258,.055,.040,.067)],steel)
    boot_loft('Raised bronze instep',x,[(.066,.075,.119,.176),(.023,.081,.113,.171),(-.059,.083,.094,.132),(-.122,.068,.075,.096)],bronze)
    boot_loft('Slender toe cheek trim',x,[(-.172,.094,.047,.088),(-.193,.095,.046,.084),(-.207,.084,.043,.079)],gold)
    orb('Ankle gimbal',(x,.011,.185),(.085,.083,.075),dark,16,8)
    lathe('Lower bronze greave',(x,0,0),[(.15,.10,.10),(.20,.135,.115),(.30,.12,.105),(.43,.10,.095),(.48,.115,.10)],bronze)
    lathe('Slate shin armor',(x,0,0),[(.19,.087,.107),(.24,.116,.12),(.38,.103,.112),(.47,.083,.088)],steel,16)
    for z in [.225,.44]:ring('Greave filigree',(x,0,z),.108,.011,gold)
    orb('Rounded knee joint',(x,-.005,.53),(.117,.12,.105),dark)
    orb('Knee gold crest',(x,-.105,.54),(.083,.035,.079),gold,16,8)
    lathe('Upper leg',(x,.012,0),[(.55,.095,.10),(.60,.13,.125),(.74,.13,.115),(.84,.09,.095)],stone,16)
    block('Thigh filigree',(x,-.107,.71),(.115,.028,.16),bronze,.02)
# Curved pelvis, waist and belted torso with sculpted overlapping rings.
lathe('Lower chassis',(0,0,0),[(.76,.20,.15),(.82,.29,.17),(.90,.25,.165),(.96,.20,.14)],bronze)
lathe('Inner ribbed waist',(0,0,0),[(.88,.19,.14),(.95,.21,.16),(1.01,.23,.18),(1.045,.21,.16)],dark)
for z in [.91,.955,1.005]:ring('Waist sealing fillet',(0,0,z),.21,.018,gold)
lathe('Main breastplate',(0,0,0),[(.96,.185,.135),(1.01,.245,.17),(1.13,.30,.19),(1.26,.328,.201),(1.40,.275,.16),(1.46,.205,.13)],steel,24)
lathe('Chest upper collar',(0,0,0),[(1.40,.235,.14),(1.44,.28,.18),(1.47,.245,.145)],bronze,24)
# Ornamental shield facings, not weaponry.
for side in [-1,1]:
    x=.19*side
    carved_panel('Tapered chest lamella',[(x,1.43),(x+.07,1.33),(x+.045,1.17),(x,1.11),(x-.045,1.17),(x-.07,1.33)],-.184,-.223,bronze)
    carved_panel('Engraved narrow chest trim',[(x,1.40),(x+.017,1.32),(x,1.16),(x-.017,1.32)],-.226,-.240,gold)
    orb('Shoulder chassis',(side*.36,0,1.36),(.16,.15,.14),dark)
    orb('Layered shoulder pauldron',(side*.37,-.01,1.39),(.173,.151,.14),bronze)
    orb('Curved upper shoulder plate',(side*.38,-.047,1.46),(.154,.107,.070),steel)
    carved_panel('Pauldron crest',[(side*.37,1.50),(side*.47,1.415),(side*.37,1.355),(side*.28,1.415)],-.146,-.169,gold)
    connector('Upper arm internal joint',(side*.40,0,1.29),(side*.45,0,1.065),.095,dark)
    lathe('Arm armor',(side*.43,0,0),[(1.04,.085,.08),(1.10,.115,.105),(1.22,.115,.11),(1.29,.10,.095)],steel,16)
    orb('Elbow joint',(side*.46,-.015,1.025),(.103,.103,.095),bronze)
    lathe('Sculpted forearm shell',(side*.47,-.035,0),[(.79,.10,.085),(.83,.13,.115),(.94,.125,.105),(1.0,.095,.09)],bronze)
    block('Forearm gold line',(side*.47,-.148,.90),(.10,.017,.15),gold,.013)
    ring('Wrist seal',(side*.47,-.035,.81),.10,.009,gold)
    orb('Curved hand-like chassis',(side*.47,-.038,.73),(.095,.09,.094),dark)
    for i in range(3):
        block('Small ornamental digit',(side*.47+(.042*(i-1)),-.076,.68),(.033,.07,.08),bronze,.012)
# Crystal reactor and embossed housing on front of chest.
orb('Recessed chest socket',(0,-.197,1.235),(.18,.08,.18),dark)
rot=(math.pi/2,0,0)
ring('Outer bronze seal',(0,-.252,1.235),.165,.021,bronze,rot)
ring('Fine engraved gold ring',(0,-.279,1.235),.142,.013,gold,rot)
bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2,radius=1,location=(0,-.275,1.235))
o=bpy.context.object;o.scale=(.105,.067,.105);finish(o,'Luminous astral core',gem,False)
for i in range(8):
    a=2*math.pi*i/8
    orb('Seal stud',(math.cos(a)*.157,-.264,1.235+math.sin(a)*.157),(.018,.016,.018),pearl,12,6)
# Slim carved mask and ridged crown. No round drum or horizontal crown hoop.
lathe('Neck gimbal',(0,0,0),[(1.43,.13,.12),(1.49,.15,.13),(1.53,.12,.11)],dark,20)
ring('Narrow neck collar',(0,0,1.485),.121,.010,gold)
lathe('Tapered carved helmet',(0,0,0),[(1.49,.073,.08),(1.535,.103,.104),(1.61,.144,.132),(1.68,.139,.126),(1.75,.105,.091),(1.80,.045,.045),(1.83,.014,.017)],steel,24)
carved_panel('Chiseled bronze mask',[(0,1.785),(.110,1.725),(.126,1.648),(.084,1.566),(0,1.523),(-.084,1.566),(-.126,1.648),(-.110,1.725)],-.135,-.204,bronze)
carved_panel('Narrow central forehead inlay',[(0,1.801),(.025,1.734),(0,1.692),(-.025,1.734)],-.148,-.180,gold)
for side in [-1,1]:
    # Deliberately small, angular luminous cutouts inside dark recesses.
    s=side
    carved_panel('Recessed visor facet',[(s*.012,1.668),(s*.102,1.694),(s*.103,1.655),(s*.031,1.635)],-.182,-.209,dark)
    carved_panel('Astral slit',[(s*.025,1.667),(s*.089,1.686),(s*.087,1.667),(s*.034,1.650)],-.207,-.216,gem)
    carved_panel('Angular cheek trim',[(s*.094,1.650),(s*.112,1.628),(s*.045,1.551),(s*.030,1.565)],-.143,-.170,gold)
    orb('Small helm hinge',(side*.142,0,1.625),(.024,.044,.042),bronze,16,8)
# Apply all modifiers and batch by material; no rig modifies target's own animation.
for obj in parts:
    bpy.context.view_layer.objects.active=obj
    for mod in list(obj.modifiers):
        bpy.ops.object.modifier_apply(modifier=mod.name)
groups=[[o for o in parts if o.data.materials[0]==mat] for mat in [stone,steel,bronze,gold,dark,gem,pearl]]
for mat,members in zip([stone,steel,bronze,gold,dark,gem,pearl],groups):
    if not members:continue
    bpy.ops.object.select_all(action='DESELECT')
    for o in members:o.select_set(True)
    bpy.context.view_layer.objects.active=members[0]
    bpy.ops.object.join()
    merged=bpy.context.object;merged.name='EcoAstral_'+mat.name
bpy.ops.object.select_all(action='SELECT')
bpy.context.view_layer.objects.active=bpy.context.selected_objects[0]
bpy.ops.object.origin_set(type='ORIGIN_CURSOR')
(OUT/'source').mkdir(exist_ok=True)
(OUT/'source'/'.gdignore').touch()
bpy.ops.wm.save_as_mainfile(filepath=str(OUT/'source'/'eco_astral_refined_v3.blend'))
bpy.ops.export_scene.gltf(filepath=str(OUT/'eco_astral_refined_v3.glb'),export_format='GLB',export_yup=True,export_animations=False,export_apply=True)
objects=[o for o in bpy.context.scene.objects if o.type=='MESH']
print('ASTRAL ECHO BUILT',len(objects),'mesh batches',sum(len(o.data.polygons) for o in objects),'polygons')
