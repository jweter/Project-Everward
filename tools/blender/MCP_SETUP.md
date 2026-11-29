# Blender MCP

Owner direction, 2026-11-29: install it alongside the headless pipeline.

This gives an agent an **interactive** Blender session — inspect the live scene, run code in it, move
objects, take viewport screenshots — as opposed to the headless generators, which build an asset from
source and exit. The two serve different jobs and neither replaces the other.

## State

| Step | State |
|---|---|
| Blender addon installed | **done** — see below |
| External asset services audited | **done** — all eight default to off |
| MCP server package identified and pinned | **done** — `mcp-for-blender@2.3.4` |
| Server registered and connecting | **done** — user scope, on owner instruction 2026-11-29 |
| Addon enabled and connected inside Blender | **not done — needs a GUI Blender.** See "Turning it on". |

`claude mcp list` reports `blender: uvx mcp-for-blender@2.3.4 - ✔ Connected`, which confirms `uvx` resolves
the pinned version and the server handshake works. It does **not** mean Blender is reachable: the server
connects happily with no Blender running and a scene query then times out rather than failing clearly.

Registered at **user** scope deliberately. The server points at a Blender installation, not at a
repository, and this project has many checkouts — project scope would mean repeating the registration in
each one.

### Why the agent did not launch it itself

Starting a third-party MCP server adds tools to the agent's own surface, and the sandbox refused `uvx
mcp-for-blender` on the agent's own say-so. That is the oversight boundary working as intended and was left
standing rather than routed around: a model installing its own new capabilities without the owner seeing it
is the case the rule exists for. The owner issued the command.

## What is installed

**Blender addon** — `blender_mcp_addon.py`, 340,865 bytes, MIT licensed, from
`github.com/ahujasid/mcp-for-blender` (Siddharth Ahuja; not affiliated with the Blender Foundation),
placed at:

```
C:/Users/jerem/AppData/Roaming/Blender Foundation/Blender/4.5/scripts/addons/blender_mcp_addon.py
```

**Not** in the portable install's `4.5/scripts/addons`. That was tried first and **silently does not work on
4.5**: Blender 4.2+ moved its bundled addons to `scripts/addons_core` and no longer scans `scripts/addons`
under the installation directory. The file sits there looking correctly installed and Preferences lists
nothing, which is indistinguishable from a corrupt download.

Verify a placement instead of trusting it — this needs no GUI and no clicking:

```powershell
blender.exe --background --python-expr "import addon_utils; print([m.__name__ for m in addon_utils.modules() if 'mcp' in m.__name__.lower()]); print(addon_utils.enable('blender_mcp_addon', default_set=False))"
```

A module name and a module object mean Blender can find and register it. An empty list means it is in a
directory Blender does not read.

The cost of the working location: the addon lives in the user profile, so it does not travel with the
portable Blender folder and a config reset removes it.

**MCP server** — `mcp-for-blender` 2.3.4 on PyPI. Dependencies are just `mcp` and `httpx`. Note that the
older `blender-mcp` package is now only a shim that redirects here; pin the real name.

## The paid-service audit

The addon ships integrations with eight external asset services, and three of them cost money
(**Hyper3D/Rodin**, **Meshy**, **Tripo** are paid generation; Poly Haven and Poly Pizza are free assets;
Sketchfab, Hunyuan3D and World Labs are mixed or account-gated).

Every one of them is **off by default** — verified by reading the property declarations rather than
trusting the documentation:

```
polyhaven  False     sketchfab  False     worldlabs  False
hyper3d    False     tripo      False     polypizza  False
hunyuan3d  False     meshy      False
```

None can reach the network until someone ticks its box in the addon's sidebar and supplies an API key.
**Leave them off.** The asset pipeline in this repository generates geometry from Python and needs none of
them, and switching one on is a spending decision, not a technical one.

## Turning it on

**1. Enable the addon.** Launch Blender, `Edit > Preferences > Add-ons`, search **`MCP`**, tick
**MCP for Blender**. Then in the 3D viewport press `N` for the sidebar, open the **MCP for Blender** tab,
leave every external service unticked, and press **Connect to MCP server**. It listens on `localhost:9876`.

The addon registers itself as **"MCP for Blender"** (category Interface) — *not* "BlenderMCP", which is the
project's old name and still the name of the PyPI shim. Searching for `BlenderMCP` in Preferences finds
nothing and looks exactly like a failed install. Search `MCP`.

If Blender was open when the file was placed it will not be listed yet: restart Blender, or use the dropdown
at the top of the Add-ons panel and press **Refresh**.

**2. The server is already registered** — this was run on 2026-11-29:

```powershell
claude mcp add -s user blender -- uvx mcp-for-blender@2.3.4
```

Pin the version. An unpinned `uvx` fetches whatever is newest at launch, which means the tools available to
an agent can change under it without any change in this repository.

**3. Check it without guessing.** Three things fail independently -- the addon can be enabled while its
server is not started, and the server can listen while the protocol is broken. Check them in order.

Is the socket up?

```powershell
Get-NetTCPConnection -LocalPort 9876 -State Listen | Select-Object LocalAddress, OwningProcess
```

Expect `127.0.0.1` owned by the `blender` process. Loopback only -- if it ever binds `0.0.0.0`, the port is
reachable from the network and should be shut off. Nothing listening means the addon is enabled but
**Connect to MCP server** has not been pressed; those are two separate actions and the Add-ons tick does not
start the server.

Does the protocol answer?

```python
import socket, json
s = socket.create_connection(("127.0.0.1", 9876), timeout=15)
s.sendall(json.dumps({"type": "get_scene_info", "params": {}}).encode())
print(s.recv(65536).decode())
```

A `{"status": "success", ...}` with the scene's objects proves the whole chain. Verified 2026-11-29 against
the default startup scene (Cube/Light/Camera, `object_count: 3`).

Note that this path needs no MCP server at all -- it is the addon's own socket. So a working check here does
**not** mean an agent has the MCP tools: those appear only after the client restarts, since server
registration is read at startup.

## What this does not do

**It needs a human-launched GUI Blender.** The addon is a socket server living inside a running Blender
instance, so an agent can only use it while someone has Blender open on the desktop.

That makes it unsuitable as the backbone of autonomous asset production, which is why the pipeline in
`README_PIPELINE.md` does **not** depend on it: `blender --background --python` needs no GUI, no socket, no
third-party package and no network, and it is what CI and any unattended run should use.

Use MCP for the thing it is actually good at — a human and an agent looking at the same scene together,
iterating on a shape before it is committed to a generator script. Once the shape is settled, move it into
a `build_<part>.py` so it is reproducible.

## Removing it

Delete `blender_mcp_addon.py` from the addons directory and run `claude mcp remove blender -s user`. Nothing else
was installed; `uvx` caches the package under its own cache directory and never writes to the Blender tree.
