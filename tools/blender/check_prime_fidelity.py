"""Actual Blender reimport acceptance for the differentiated Prime preview parts."""
import argparse
import math
from pathlib import Path
import sys

import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from validate_part import socket_positions
from everward_build import REFERENCE_FINISH

MODULES = {
    "optical_telescope": (2.70, 0.60, ("boom_stage", "objective_shroud", "lens")),
    "front_instrument_head": (0.90, 1.05, ("sensor_face", "arm_bearing", "instrument_panel")),
    "computation_core": (2.10, 1.10, ("compute_panel", "access_latch", "panel_fastener")),
    "reactor_module": (2.30, 1.10, ("thermal_tile", "heat_exchanger", "coolant_manifold")),
    "material_storage": (2.40, 1.05, ("storage_canister", "canister_band", "storage_latch")),
    "propulsion_module": (2.80, 1.05, ("propellant_tank", "feed_manifold", "injector_collar")),
}


def load(path):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(path))
    bpy.context.view_layer.update()
    return list(bpy.context.scene.objects)


def check_module(parts, name, length, radius, required):
    objects = load(parts / (name + ".glb"))
    meshes = [o for o in objects if o.type == "MESH"]
    names = {o.name for o in meshes}
    for prefix in required:
        assert any(n.startswith(prefix) for n in names), (name, "missing detail", prefix)
    nodes = {o.name: o for o in objects}
    for socket, position in (("socket_fwd", (0, 0, 0)), ("socket_aft", (0, -length, 0))):
        assert (nodes[socket].matrix_world.translation - Vector(position)).length < 1e-4, (name, socket)
    points = [o.matrix_world @ v.co for o in meshes for v in o.data.vertices]
    assert min(p.y for p in points) >= -length - .035, name
    assert max(p.y for p in points) <= .035, name
    assert max(math.hypot(p.x, p.z) for p in points) <= radius + .055, name
    materials = {slot.material.name for o in meshes for slot in o.material_slots if slot.material}
    assert len(materials) >= 3, (name, materials)
    for mat in {slot.material for o in meshes for slot in o.material_slots if slot.material}:
        expected = REFERENCE_FINISH.get(mat.name.split(".")[0])
        if expected is not None:
            color = mat.node_tree.nodes.get("Principled BSDF").inputs["Base Color"].default_value
            assert all(abs(color[i] - expected[i]) < 1e-4 for i in range(3)), (name, mat.name, tuple(color))
    tris = sum(len(o.data.polygons) for o in meshes)
    assert 0 < tris <= 40000
    print("PRIME_MODULE_PASS", name, tris, len(meshes), sorted(materials))


def check_arm(parts):
    objects = load(parts / "manipulator_arm.glb")
    nodes = {o.name: o for o in objects}
    shoulder, elbow, wrist = [nodes[n] for n in ("joint_shoulder", "joint_elbow", "joint_wrist")]
    mount, tool = nodes["socket_mount"], nodes["socket_tool"]
    assert elbow.parent == shoulder and wrist.parent == elbow and tool.parent == wrist
    before = tool.matrix_world.translation.copy()
    base = mount.matrix_world.copy()
    assert (before - Vector((2.7, 0, -.13))).length < 1e-4
    assert socket_positions([mount, tool])["socket_tool"] == [2.7, 0.0, -.13]
    elbow.matrix_basis = elbow.matrix_basis @ Matrix.Rotation(.4, 4, "Y")
    bpy.context.view_layer.update()
    assert (tool.matrix_world.translation - before).length > .2
    assert (mount.matrix_world.translation - base.translation).length < 1e-5
    assert all(abs(mount.matrix_world[i][j]-base[i][j]) < 1e-5 for i in range(4) for j in range(4))
    print("PRIME_ARM_ARTICULATION_PASS", len([o for o in objects if o.type == "MESH"]))


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--parts", type=Path, required=True)
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:])
    for name, (length, radius, required) in MODULES.items():
        check_module(args.parts, name, length, radius, required)
    check_arm(args.parts)


if __name__ == "__main__":
    main()
