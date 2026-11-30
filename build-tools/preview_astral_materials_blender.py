"""Studio-light render of the original PBR maps (local Blender, no HDRI).

Run:
  blender -b --python build-tools/preview_astral_materials_blender.py

Both materials use their authored tangent normal and packed ORM, without
post-painted shading, a texture service, or a photographic environment.
"""
from pathlib import Path
import bpy
from mathutils import Vector
import math

ROOT = Path(__file__).resolve().parent.parent
MAPS = ROOT / "assets/art/astral-sanctuary-v2/materials"
REVIEW = ROOT / "design/animation-lab/isometric-pilot/astral-materials-v2"


def rgb(hexstr):
    """Convert a display-sRGB hex swatch into scene-linear Blender RGB."""
    vals = [int(hexstr[i:i+2], 16) / 255 for i in (0, 2, 4)]
    return [v / 12.92 if v <= .04045 else ((v+.055)/1.055)**2.4 for v in vals]


def tex(nodes, name, colorspace, loc):
    node = nodes.new("ShaderNodeTexImage")
    node.image = bpy.data.images.load(str(MAPS/name), check_existing=True)
    node.image.colorspace_settings.name = colorspace
    node.extension = 'REPEAT'
    node.interpolation = 'Linear'
    node.location = loc
    return node


def pbr(prefix, repeat):
    mat = bpy.data.materials.new(prefix+" | "+str(repeat))
    mat.use_nodes = True
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    nodes.clear()
    out = nodes.new("ShaderNodeOutputMaterial"); out.location = (540,0)
    shader = nodes.new("ShaderNodeBsdfPrincipled"); shader.location = (245,0)
    uv = nodes.new("ShaderNodeTexCoord"); uv.location = (-900,10)
    mapping = nodes.new("ShaderNodeMapping"); mapping.location = (-700,10)
    mapping.inputs["Scale"].default_value = (repeat[0],repeat[1],1)
    albedo = tex(nodes, prefix+"_albedo.png", "sRGB", (-440,230))
    orm = tex(nodes, prefix+"_orm.png", "Non-Color", (-440,-50))
    normal = tex(nodes, prefix+"_normal.png", "Non-Color", (-440,-330))
    split = nodes.new("ShaderNodeSeparateColor"); split.mode = 'RGB'; split.location = (-180,-30)
    unpack_normal = nodes.new("ShaderNodeNormalMap"); unpack_normal.space = 'TANGENT'; unpack_normal.location = (-165,-310)
    unpack_normal.inputs["Strength"].default_value = 1.0
    links.new(uv.outputs["UV"], mapping.inputs["Vector"])
    for node in (albedo,orm,normal): links.new(mapping.outputs["Vector"],node.inputs["Vector"])
    links.new(albedo.outputs["Color"],shader.inputs["Base Color"])
    links.new(orm.outputs["Color"],split.inputs[0])
    links.new(split.outputs["Green"],shader.inputs["Roughness"])
    links.new(split.outputs["Blue"],shader.inputs["Metallic"])
    # Physical lighting handles large-scale occlusion; do not multiply the
    # supplied optional cavity map into the albedo or bake studio shadows.
    links.new(normal.outputs["Color"],unpack_normal.inputs["Color"])
    links.new(unpack_normal.outputs["Normal"],shader.inputs["Normal"])
    links.new(shader.outputs[0],out.inputs["Surface"])
    return mat


def solid(name, color, roughness=.85):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    node = mat.node_tree.nodes.get("Principled BSDF")
    node.inputs["Base Color"].default_value = (*rgb(color),1)
    node.inputs["Roughness"].default_value = roughness
    return mat


def ball(name, prefix, x, tile):
    radius = .89
    bpy.ops.mesh.primitive_uv_sphere_add(segments=96, ring_count=64, radius=radius, location=(x,.55,radius+.14))
    obj = bpy.context.object; obj.name = name
    # Place UV singularities on silhouette edges, not on the visible face.
    obj.rotation_euler.y=math.pi/2
    repeat = (round(2*math.pi*radius/tile),round(math.pi*radius/tile))
    obj.data.materials.append(pbr(prefix,repeat))
    for face in obj.data.polygons: face.use_smooth = True
    return obj


def plaque(name,prefix,x,tile):
    width,depth,thickness = 1.95,1.62,.18
    # Each physical face is planar-mapped in metres, avoiding the stretched
    # side UVs typical of solidifying a single flat plane.
    bpy.ops.mesh.primitive_cube_add(size=2,location=(x,-.88,.10))
    obj = bpy.context.object; obj.name = name
    obj.scale = (width/2,depth/2,thickness/2)
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    uv = obj.data.uv_layers.active.data
    for face in obj.data.polygons:
        axis=max(range(3),key=lambda a: abs(face.normal[a]))
        for loop_idx in face.loop_indices:
            vertex=obj.data.vertices[obj.data.loops[loop_idx].vertex_index].co
            if axis==2: u,v=vertex.x,vertex.y
            elif axis==1: u,v=vertex.x,vertex.z
            else: u,v=vertex.y,vertex.z
            uv[loop_idx].uv=(u/tile,v/tile)
    obj.data.materials.append(pbr(prefix,(1,1)))
    bevel = obj.modifiers.new("Hand-worked edge","BEVEL")
    bevel.width = .028; bevel.segments = 4
    normal = obj.modifiers.new("Weighted corner normals","WEIGHTED_NORMAL")
    normal.keep_sharp = True


def area(name, loc, target, size, energy, color):
    data = bpy.data.lights.new(name, 'AREA')
    data.energy = energy
    data.color = color
    data.shape = 'DISK'
    data.size = size
    obj = bpy.data.objects.new(name,data)
    bpy.context.collection.objects.link(obj)
    obj.location = loc
    obj.rotation_euler = (Vector(target)-obj.location).to_track_quat('-Z','Y').to_euler()


def main():
    REVIEW.mkdir(parents=True, exist_ok=True)
    bpy.ops.object.select_all(action='SELECT')
    bpy.ops.object.delete(use_global=False)
    scene = bpy.context.scene
    for mat in list(bpy.data.materials):
        if not mat.users: bpy.data.materials.remove(mat)
    ground = solid("Studio charcoal","202b36",.82)
    bpy.ops.mesh.primitive_plane_add(size=200,location=(0,0,-.04))
    bpy.context.object.data.materials.append(ground)
    ball("Sanctuary slate","slate",-1.53,1.25)
    ball("Ancient bronze","ancient_metal",1.53,.75)
    plaque("Slate sample panel","slate",-1.53,1.25)
    plaque("Bronze sample panel","ancient_metal",1.53,.75)
    area("Soft warm key",(-3.6,-4.2,5.4),(0,0,.6),4.6,475,(1.0,.91,.78))
    area("Broad neutral fill",(4.4,-1.9,3.6),(0,0,.7),3.1,285,(.83,.91,1.0))
    area("Cool silhouette light",(0.5,3.8,4.3),(0,0,1),3.5,600,(.70,.84,1.0))
    world = bpy.data.worlds.new("Procedural studio world")
    world.use_nodes = True
    world.node_tree.nodes.get("Background").inputs[0].default_value = (*rgb("738395"),1)
    world.node_tree.nodes.get("Background").inputs[1].default_value = .18
    scene.world = world
    bpy.ops.object.camera_add(location=(0,-7.8,5.9))
    camera=bpy.context.object
    camera.rotation_euler=(Vector((0,-.1,.92))-camera.location).to_track_quat('-Z','Y').to_euler()
    camera.data.type='ORTHO';camera.data.ortho_scale=6.2
    scene.camera=camera
    scene.render.engine='BLENDER_EEVEE'
    scene.render.resolution_x=1600;scene.render.resolution_y=1040
    scene.render.resolution_percentage=100
    scene.view_settings.view_transform='AgX'
    scene.view_settings.exposure=-.25
    scene.render.image_settings.file_format='PNG'
    scene.render.filepath=str(REVIEW/"materiales-estudio-3d.png")
    bpy.ops.render.render(write_still=True)
    print("ASTRAL PBR BLENDER PREVIEW COMPLETE",scene.render.filepath)


if __name__=="__main__":
    main()
