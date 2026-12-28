# Sustained slow-frame recovery (December 27 playtest)

## Why

A private F6 playtest report on the Windows Intel Iris Xe laptop recorded 1 FPS in Power at High, 2560x1494, and another recorded 6 FPS during hull shedding. The owner later observed Vulkan device loss after the repaired main engine milestone. This change is **not** a verified fix for the Vulkan device loss; that independent incident is tracked in #776. Private report ZIPs/saves are not checked into the public repository.

`steady_frames.gd` previously discarded every frame whose delta exceeded 250 ms, so a machine stuck at 1 FPS would never downscale its render resolution. The controller also applied only to the optical SubViewport; while the optical image was 384x216 the main 3D root viewport could still draw at the full 2560x1494 display resolution.

## Change

- Ignore the first >250 ms frame (loading/window movement), but after two **consecutive** long frames lower 3D resolution one bounded step, then another after two additional long frames. A normal frame resets the streak.
- Apply a separate controller to the full-size root viewport while active and not running accelerated work. The optical SubViewport keeps its own controller and does not lose resolution when its width is below 900 pixels. UI pixels, simulation state, save state, research and resource accounting are unchanged.
- This retains the existing 1.00 -> 0.85 -> 0.72 -> 0.60 limits and gradual restoration after sustained healthy frame rates. It does not modify any hardware presets or render pipeline selection.

- When a viewport shrinks below 900 pixels, restore a matching controller-owned downscale and reset its adaptive history; leave an independently configured narrow viewport's scale alone.

## Acceptance and limitations

Godot 4.7.2 headless `test_steady_frames.gd` covers the one-off pause, two-to-six sustained 1 FPS frames, reset, bounded recovery, and high-res vs tiny optical Viewport separation. **GPU testing on Intel Iris Xe is still required.** A lower resolution cannot resolve a CPU simulation bottleneck, invalid Vulkan shader or driver defect; compare GPU and CPU frame time on the original reported saves before claiming overall performance or crash stability.
