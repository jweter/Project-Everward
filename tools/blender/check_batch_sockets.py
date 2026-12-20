"""Run with factory-startup Blender in background mode."""
import sys
from pathlib import Path
import bpy

sys.path.insert(0, str(Path(__file__).resolve().parent))
from batch_prime_assembly import socket_snapshot, verify_sockets


def reject(fn):
    try:
        fn()
    except RuntimeError:
        return
    raise AssertionError("Unexpected acceptance")


scene = bpy.context.scene
reject(lambda: socket_snapshot(scene))
obj = bpy.data.objects.new("socket_mount", None)
scene.collection.objects.link(obj)
before = socket_snapshot(scene)
verify_sockets(scene, before)
obj.rotation_euler.z = 1.57
reject(lambda: verify_sockets(scene, before))
obj.rotation_euler.z = 0
verify_sockets(scene, before)
scene.collection.objects.unlink(obj)
reject(lambda: verify_sockets(scene, before))
obj.name = "old"
scene.collection.objects.link(bpy.data.objects.new("socket_mount", None))
reject(lambda: verify_sockets(scene, before))
print("SOCKET_PASS")
