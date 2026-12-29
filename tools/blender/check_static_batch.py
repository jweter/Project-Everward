"""Run in background Blender: test exact static grouping and motion boundaries."""
from pathlib import Path
import sys
import bpy

sys.path.insert(0, str(Path(__file__).resolve().parent))
import batch_prime_assembly as batch


def empty(name):
    obj = bpy.data.objects.new(name, None)
    bpy.context.scene.collection.objects.link(obj)
    return obj


def cube(name, location, material, parent=None):
    bpy.ops.mesh.primitive_cube_add(size=1, location=location)
    obj = bpy.context.object
    obj.name = name
    obj.data.materials.append(material)
    if parent:
        obj.parent = parent
    return obj


def mesh_count():
    return sum(o.type == "MESH" for o in bpy.context.scene.objects)


bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
metal = bpy.data.materials.new("metal")
bronze = bpy.data.materials.new("bronze")
mount = empty("socket_mount")
mount.location = (1, 2, 3)
mount.rotation_euler.z = .5
cube("rim_a", (0, 0, 0), metal)
cube("rim_b", (1, 2, 3), metal)
cube("feed_a", (0, 0, 1), bronze)
cube("feed_b", (0, 2, 1), bronze)
before = batch.socket_snapshot(scene)
# Ordinary assembly mode never mixes loose meshes from unknown modules.
batch.batch_static(scene)
assert mesh_count() == 4
try:
    batch.batch_static(scene, standalone_part="manipulator_arm")
except ValueError:
    pass
else:
    raise AssertionError("articulated arm must not be eligible for standalone batching")
assert "computation_core" in batch.STATIC_PARTS
batch.batch_static(scene, standalone_part="radio_dish")
assert mesh_count() == 2
batch.verify_sockets(scene, before)
assert {o.data.materials[0].name for o in scene.objects if o.type == "MESH"} == {"metal", "bronze"}

# Assembly mode preserves module boundaries, arms and children of movable parts.
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
metal = bpy.data.materials.new("metal")
a = empty("module_a")
b = empty("module_b")
arm = empty("arm_0")
for parent in (a, b, arm):
    cube(parent.name + "_one", (0, 0, 0), metal, parent)
    cube(parent.name + "_two", (2, 0, 0), metal, parent)
moving = cube("joint_parent", (4, 0, 0), metal, a)
socket = empty("socket_tool")
socket.parent = moving
replaceable = cube("repair_slot", (6, 0, 0), metal, a)
replaceable["component_id"] = "repair-slot"
weighted = cube("weighted", (8, 0, 0), metal, a)
weighted.vertex_groups.new(name="articulation")
before = batch.socket_snapshot(scene)
batch.batch_static(scene)
assert mesh_count() == 7, mesh_count()
assert replaceable["component_id"] == "repair-slot"
assert weighted.vertex_groups.get("articulation") is not None
assert len([o for o in arm.children if o.type == "MESH"]) == 2
assert socket.parent == moving
batch.verify_sockets(scene, before)
print("STATIC_BATCH_REGRESSION_PASS")
