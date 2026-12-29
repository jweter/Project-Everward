"""Batch static geometry within each assembly root, preserving editable original."""
import argparse
from collections import Counter
from pathlib import Path
import sys
import bpy

STATIC_PARTS = ("radio_dish", "optical_telescope", "front_instrument_head",
                "computation_core", "reactor_module", "instrument_payload",
                "material_storage", "propulsion_module", "engine_bell", "radiator_fan")

def socket_snapshot(scene):
    bpy.context.view_layer.update()
    result = {}
    for obj in scene.objects:
        if obj.type == "EMPTY" and obj.name.startswith("socket_"):
            result[obj.session_uid] = (obj.name, obj.matrix_world.copy())
    if not result:
        raise RuntimeError("Assembly has no sockets")
    return result


def verify_sockets(scene, before):
    after = socket_snapshot(scene)
    if before.keys() != after.keys():
        raise RuntimeError("Socket inventory changed during batching")
    for uid, (name, matrix) in before.items():
        current, world = after[uid]
        if current != name or not (world.translation - matrix.translation).length < 1e-5:
            raise RuntimeError(f"Socket renamed or moved: {name}")
        if not all(abs(world[i][j] - matrix[i][j]) < 1e-5
                   for i in range(4) for j in range(4)):
            raise RuntimeError(f"Socket transform changed: {name}")



def mesh_inventory(scene):
    return [obj for obj in scene.objects if obj.type == "MESH"]


def material_triangles(objects):
    counts = Counter()
    for obj in objects:
        obj.data.calc_loop_triangles()
        for tri in obj.data.loop_triangles:
            index = tri.material_index
            material = obj.material_slots[index].material if index < len(obj.material_slots) else None
            counts[material.name if material else None] += 1
    return counts


def world_bounds(objects):
    points = [obj.matrix_world @ vertex.co for obj in objects for vertex in obj.data.vertices]
    return tuple(fn(point[axis] for point in points)
                 for fn in (min, max) for axis in range(3))


def static_leaf(obj):
    # No joining a mesh that owns a child, has a rig, modifier, animation, or
    # independently editable transform/capability. Keep original assemblies intact.
    return (not obj.children and not obj.modifiers and not obj.constraints
            and not obj.animation_data and not obj.data.shape_keys
            and not obj.keys() and not obj.data.keys() and not obj.vertex_groups
            and not obj.hide_render and not obj.hide_viewport and not obj.hide_get()
            and len(obj.material_slots) == 1 and obj.material_slots[0].material is not None)


def batch_static(scene, standalone_part=None):
    """Join only static leaves sharing a module root, parent and material.

    Unparented geometry is ambiguous in an assembly. It can be grouped only
    by explicitly identifying a known standalone static module source.
    """
    if standalone_part is not None and standalone_part not in STATIC_PARTS:
        raise ValueError("Only listed standalone static modules may be batched")
    bpy.context.view_layer.update()
    meshes = mesh_inventory(scene)
    if not meshes:
        raise RuntimeError("No mesh geometry to batch")
    sockets = socket_snapshot(scene)
    before = material_triangles(meshes)
    bounds = world_bounds(meshes)
    original_count = len(meshes)
    groups = {}
    for obj in meshes:
        if not static_leaf(obj):
            continue
        root = obj
        while root.parent:
            root = root.parent
        if root.name.startswith("arm_"):
            continue
        if obj.parent is None:
            if standalone_part is None:
                continue
            module = standalone_part
        else:
            module = root.name
        # Sibling-only grouping retains joints, pivots and module hierarchy.
        material = obj.material_slots[0].material
        groups.setdefault((module, obj.parent, material), []).append(obj)

    for (module, parent, material), objects in groups.items():
        if len(objects) < 2:
            continue
        bpy.ops.object.select_all(action="DESELECT")
        for obj in objects:
            obj.select_set(True)
        bpy.context.view_layer.objects.active = objects[0]
        bpy.ops.object.join()
        bpy.context.object.name = module + "__" + material.name
    bpy.context.view_layer.update()
    final = mesh_inventory(scene)
    if material_triangles(final) != before:
        raise RuntimeError("Per-material triangle counts changed during batching")
    if any(abs(a - b) > 1e-5 for a, b in zip(bounds, world_bounds(final))):
        raise RuntimeError("World bounds changed during batching")
    verify_sockets(scene, sockets)
    return original_count, len(final), sum(before.values()), len(sockets)


def main():
    p = argparse.ArgumentParser()
    p.add_argument("--output", required=True, type=Path)
    p.add_argument("--standalone-part", choices=STATIC_PARTS,
                   help="Explicitly batch unparented static meshes in one named module source")
    args = p.parse_args(sys.argv[sys.argv.index("--")+1:])
    out = args.output.resolve()
    stem = args.standalone_part or "prime_batched"
    blend_path = out / (stem + ".blend")
    glb_path = out / (stem + ".glb")
    if args.standalone_part:
        source = Path(bpy.data.filepath).resolve()
        if source.name != stem + ".blend" or not source.is_file():
            raise RuntimeError(f"Open the unbatched {stem}.blend source first")
        if any(path.exists() for path in (blend_path, glb_path)):
            raise RuntimeError("Standalone output already exists; use a fresh isolated directory")
    out.mkdir(parents=True, exist_ok=True)
    result = batch_static(bpy.context.scene, args.standalone_part)
    bpy.ops.wm.save_as_mainfile(filepath=str(blend_path))
    bpy.ops.export_scene.gltf(filepath=str(glb_path), export_format="GLB", export_yup=True)
    print("BATCH_PASS", *result)


if __name__ == "__main__":
    main()
