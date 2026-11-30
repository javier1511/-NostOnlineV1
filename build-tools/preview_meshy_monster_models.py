"""Render actual downloaded Meshy GLBs in a repeatable neutral studio.

Blender usage: blender -b --python build-tools/preview_meshy_monster_models.py
-- --input <downloaded.glb> --output-dir <QA> [--views front quarter rear]
No source models or materials are modified. The images are evidence, not assets.
"""
from argparse import ArgumentParser
import json
import math
from pathlib import Path
import sys

import bpy
from mathutils import Vector


def setup_light(name, location, energy, size, color, target):
    data = bpy.data.lights.new(name, "AREA")
    data.energy = energy
    data.shape = "DISK"
    data.size = size
    data.color = color
    obj = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(obj)
    obj.location = location
    obj.rotation_euler = (target - obj.location).to_track_quat("-Z", "Y").to_euler()


def main():
    parser = ArgumentParser(description=__doc__)
    parser.add_argument("--input", required=True, type=Path)
    parser.add_argument("--output-dir", required=True, type=Path)
    parser.add_argument("--views", nargs="+", choices=("front", "quarter", "rear"), default=["front", "quarter", "rear"])
    parser.add_argument("--size", type=int, default=1000)
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:])
    out = args.output_dir.resolve()
    out.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(args.input.resolve()), import_pack_images=True, merge_vertices=False)
    # glTF rig import may create invisible Blender-only bone display shapes.
    # Do not let their AABBs shrink the actual subject or shift its feet.
    objects = [obj for obj in bpy.context.scene.objects if obj.type == "MESH" and obj.visible_get() and not obj.hide_render]
    if not objects:
        raise RuntimeError("No model geometry")
    bpy.context.view_layer.update()
    points = [mesh.matrix_world @ Vector(p) for mesh in objects for p in mesh.bound_box]
    lows = Vector(tuple(min(p[a] for p in points) for a in range(3)))
    highs = Vector(tuple(max(p[a] for p in points) for a in range(3)))
    size = highs - lows
    center = (lows + highs) * .5
    if size.z <= .001:
        raise RuntimeError("Invalid height")
    scale = 2.0 / size.z
    root = bpy.data.objects.new("Model normalized for studio", None)
    bpy.context.collection.objects.link(root)
    for obj in list(bpy.context.scene.objects):
        if obj != root and obj.parent is None:
            obj.parent = root
    root.scale = (scale,) * 3
    root.location = Vector((-center.x, -center.y, -lows.z)) * scale
    bpy.context.view_layer.update()
    scene = bpy.context.scene
    world = bpy.data.worlds.new("Neutral dark studio")
    world.use_nodes = True
    world.node_tree.nodes.get("Background").inputs[0].default_value = (.038, .041, .055, 1.0)
    world.node_tree.nodes.get("Background").inputs[1].default_value = .5
    scene.world = world
    target = Vector((0., 0., 1.1))
    setup_light("Key", (-2.4, -3.2, 4.), 660, 3.2, (1., .92, .78), target)
    setup_light("Fill", (2.3, -2.4, 2.45), 420, 2.4, (.80, .9, 1.), target)
    setup_light("Rim", (1.9, 2.0, 3.45), 520, 2.5, (.92, .88, 1.), target)
    setup_light("Rear fill", (-1.8, 2.5, 2.1), 310, 2.4, (.95, .9, .80), target)
    bpy.ops.mesh.primitive_plane_add(size=200, location=(0, 0, -.002))
    floor = bpy.data.materials.new("Studio floor")
    floor.diffuse_color = (.035, .035, .045, 1)
    floor.use_nodes = True
    p = floor.node_tree.nodes.get("Principled BSDF")
    p.inputs["Base Color"].default_value = (.035, .035, .045, 1)
    p.inputs["Roughness"].default_value = .9
    bpy.context.object.data.materials.append(floor)
    bpy.ops.object.camera_add()
    camera = bpy.context.object
    camera.data.type = "ORTHO"
    camera.data.ortho_scale = max(2.33, size.x * scale * 1.17)
    scene.camera = camera
    scene.render.engine = "BLENDER_EEVEE"
    scene.view_settings.view_transform = "AgX"
    scene.view_settings.exposure = .10
    scene.render.image_settings.file_format = "PNG"
    scene.render.resolution_x = args.size
    scene.render.resolution_y = args.size
    scene.render.resolution_percentage = 100
    for view in args.views:
        angle = {"front": 0, "quarter": 39, "rear": 180}[view]
        az = math.radians(angle)
        camera.location = (5.0*math.sin(az), -5.0*math.cos(az), 1.42)
        camera.rotation_euler = (Vector((0, 0, 1.0)) - camera.location).to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = str(out / f"{args.input.stem}_{view}.png")
        bpy.ops.render.render(write_still=True)
    count = 0
    for obj in objects:
        obj.data.calc_loop_triangles()
        count += len(obj.data.loop_triangles)
    material_count = len(set(mat.name for mesh in objects for mat in mesh.data.materials if mat))
    print(json.dumps({"source": args.input.name, "mesh_count": len(objects), "triangles": count,
                      "material_count": material_count, "bounds_size": list(size), "views": args.views}), flush=True)


if __name__ == "__main__":
    main()
