"""Stable, geometry-independent contract for replaceable Prime probe hardware.

All visible source meshes map to persistent hardware slots. Slots survive when a
piece is removed or replaced; upgrade implementations can attach at the same
socket without rebuilding the parent assembly. This does not itself implement
gameplay inventory, save/load or articulated kinematics.
"""
from __future__ import annotations

from collections import Counter
from hashlib import sha256
import re

SCHEMA_VERSION = "prime-component-v1"

_KINDS = (
    ("finger", "end_effector"),
    ("yoke", "joint"),
    ("elbow", "joint"),
    ("wrist", "joint"),
    ("upper", "actuated_link"),
    ("fore", "actuated_link"),
    ("ram", "actuator"),
    ("hinge", "joint"),
    ("servo", "actuator"),
    ("boom", "sensor_support"),
    ("sensor", "sensor"),
    ("aperture", "optic"),
    ("shroud", "optic"),
    ("feed", "communication"),
    ("dish", "communication"),
    ("sail", "radiator_panel"),
    ("hub", "mount"),
    ("spar", "structural_frame"),
    ("rim", "structural_frame"),
    ("rib", "structural_frame"),
    ("brace", "structural_frame"),
    ("run", "conduit"),
    ("pipe", "conduit"),
    ("tank", "storage"),
    ("panel", "access_panel"),
    ("hatch", "access_panel"),
    ("collar", "coupling"),
    ("flange", "coupling"),
    ("ring", "coupling"),
    ("seam", "skin"),
    ("boss", "fastener"),
    ("box", "equipment"),
    ("bell", "engine"),
    ("throat", "engine"),
    ("engine", "engine"),
)


def slot_key(module_name: str, mesh_name: str) -> str:
    if not module_name or not mesh_name:
        raise ValueError("Module/mesh identifiers must be nonempty")
    if any(ord(c) < 32 for c in module_name + mesh_name):
        raise ValueError("Identifiers cannot contain control characters")
    return f"prime/{module_name}/{mesh_name}"


def stable_token(slot_id: str) -> str:
    return sha256(slot_id.encode("utf-8")).hexdigest()[:16]


def kind_for(mesh_name: str) -> str:
    normalized = mesh_name.lower().replace("+", "_").replace("-", "_")
    for keyword, family in _KINDS:
        if re.search(r"(?:^|_)" + re.escape(keyword) + r"(?:$|_)", normalized):
            return family
    return "structural_or_surface_component"


def make_component_manifest(module_name: str, mesh_names: list[str]) -> dict:
    if len(set(mesh_names)) != len(mesh_names):
        raise ValueError("Duplicate source mesh name inside module")
    parts = []
    token_counts = Counter()
    for name in sorted(mesh_names):
        slot_id = slot_key(module_name, name)
        token = stable_token(slot_id)
        token_counts[token] += 1
        parts.append({
            "component_id": slot_id,
            "parent_module": f"prime/{module_name}",
            "source_mesh": name,
            "kind": kind_for(name),
            "socket": f"socket_component_{token}",
            "node": f"component_{token}",
            "replaceable": True,
            "upgradeable": True,
            "compatible_slot": slot_id,
        })
    if any(n != 1 for n in token_counts.values()):
        raise ValueError("Stable hardware slot hash collision")
    return {
        "schema_version": SCHEMA_VERSION,
        "module": module_name,
        "module_id": f"prime/{module_name}",
        "replaceable": True,
        "upgradeable": True,
        "component_count": len(parts),
        "components": parts,
    }
