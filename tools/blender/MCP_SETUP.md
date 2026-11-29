# Blender MCP

Owner direction, 2026-11-29: install it alongside the headless pipeline.

This gives an agent an **interactive** Blender session — inspect the live scene, run code in it, move
objects, take viewport screenshots — as opposed to the headless generators, which build an asset from
source and exit. The two serve different jobs and neither replaces the other.

## State: addon installed, server registration left to you

| Step | State |
|---|---|
| Blender addon installed | **done** — see below |
| External asset services audited | **done** — all eight default to off |
| MCP server package identified and pinned | **done** — `mcp-for-blender@2.3.4` |
| Server launched and connected | **not done — needs your action.** See "Why" below. |

### Why I stopped short of launching it

Starting a third-party MCP server adds tools to the agent's own surface, and the sandbox correctly refused
to let me execute `uvx mcp-for-blender` on my own say-so. That is the oversight boundary working as
intended, and it is not something to route around: a model installing its own new capabilities without the
owner seeing it is exactly the case the rule exists for.

So the addon is in place, the package is identified and pinned, and the one command that changes your
tooling is left for you to run deliberately.

## What is installed

**Blender addon** — `blender_mcp_addon.py`, 340,865 bytes, MIT licensed, from
`github.com/ahujasid/mcp-for-blender` (Siddharth Ahuja; not affiliated with the Blender Foundation),
placed at:

```
C:/IronGod/Tools/blender-4.5.17-windows-x64/4.5/scripts/addons/blender_mcp_addon.py
```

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

**1. Enable the addon.** Launch Blender, `Edit > Preferences > Add-ons`, search `BlenderMCP`, tick it.
Then in the 3D viewport press `N` for the sidebar, open the **BlenderMCP** tab, leave every external
service unticked, and press **Connect to MCP server**. It listens on `localhost:9876`.

**2. Register the server with Claude Code:**

```powershell
claude mcp add blender -- uvx mcp-for-blender@2.3.4
```

Pin the version. An unpinned `uvx` fetches whatever is newest at launch, which means the tools available to
an agent can change under it without any change in this repository.

**3. Check it.** With Blender open and connected, ask for the scene contents. If it answers, it is working;
if it times out, Blender is not running, the addon is not connected, or the port is taken.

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

Delete `blender_mcp_addon.py` from the addons directory and run `claude mcp remove blender`. Nothing else
was installed; `uvx` caches the package under its own cache directory and never writes to the Blender tree.
