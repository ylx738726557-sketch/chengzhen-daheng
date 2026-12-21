# Town Tycoon — Mobile Performance and Feature Roadmap

Baseline: the uploaded Godot 4.3 project in `town-tycoon-3d/` is the intended visual/gameplay foundation. Do not replace its 3D city presentation with primitive block placeholders.

## Performance work (Reno14 / Android 16–17)

### P0 — Measure before tuning
- Add a repeatable benchmark scene/save with fixed camera, city population, road count, building count and traffic count.
- Record median and 1% low frame time, draw calls, visible objects, triangles, CPU time, GPU time and peak memory.
- Run on Android hardware. Headless/dummy-renderer logs are not valid FPS evidence.
- Targets: stable 30 FPS minimum on the Reno14 balanced preset; 45–60 FPS where thermal/GPU headroom permits; no sustained frame-time spikes during camera movement or road placement.

### P1 — Rendering and world streaming
- Keep the 512×512 logical build map, but render terrain/vegetation/buildings in camera-centered chunks; do not instantiate full-detail content for the entire map.
- Add distance LOD tiers for vegetation, building facade details, street furniture, service props and road markings.
- Use MultiMesh for repeated static props and merge static geometry by chunk/material where it reduces draw calls.
- Keep near-field building silhouettes and road geometry detailed; fade/cull distant small details instead of flattening the whole city.
- Reduce shadow distance/resolution and disable small-object shadows on mobile balanced/performance presets.
- Use mobile texture compression, mipmaps, shared materials and sensible texture limits.

### P2 — Simulation and rebuild scheduling
- Separate simulation ticks from render frames. Traffic, pedestrians, ambient audio, labels, service coverage and economy must update at different fixed intervals.
- Update active vehicles/pedestrians near the camera; use simplified off-screen simulation for the rest.
- Rebuild only dirty chunks after road/terrain/building edits; never rebuild the entire vegetation or terrain map for a local edit.
- Spread expensive generation across frames with a loading/progress state; avoid one-frame spikes.
- Pool reusable traffic/particle/temporary preview objects and avoid repeated node creation/deletion in hot loops.

### P3 — Device quality profiles
- Performance: low shadow cost, short detail distance, reduced active traffic/pedestrians, lower 3D render scale.
- Balanced: default target for Reno14; retain recognizable building facades, trees and road markings.
- Quality: longer detail distance and better shadows, only when measured frame time allows.
- Dynamic scaling must use a rolling frame-time window with hysteresis; never use desktop dummy-renderer measurements to select a device preset.

## Feature inventory from the reference source

Already represented in the source and to be retained/refined: 3D terrain and map types, continuous curved roads, zoning/buildings, traffic, pedestrians, custom intersection/signal controls, bus routes, public services, education/labor, disasters, seasons/weather, day/night, save slots, tunnels, water-crossing bridges, elevated roads and rail/metro-related systems.

## Planned additions and completion criteria

1. **Road and terrain integration** — stable road drawing/undo/redo, terrain grading, slopes, retaining walls, elevated sections, manual tunnel portals and collision-safe intersections.
2. **Bridge system** — expand from existing automatic water-crossing bridge geometry to a catalog of about ten selectable bridge types; each has distinct deck, pier, clearance, cost and build constraints.
3. **Coastal reclamation** — selectable fill boundary, staged cost/material calculation, shoreline retaining structures, terrain/water update, undo and save/load.
4. **Intersection editor** — arbitrary approach geometry, lane connections, turn restrictions, pedestrian crossings, signal phases and per-phase durations; validate no conflicting green movements.
5. **Traffic and transit** — road-aware routing, congestion feedback, bus lines/stops/depot capacity, later rail/metro route editing and transfer behavior.
6. **City services** — coverage, capacity, staffing, operating costs and response vehicles for education, health, fire, police, sanitation, utilities and administration.
7. **City economy** — zoning demand, jobs, household growth, tax policy, budgets, land value, satisfaction and industry supply chains.
8. **World and long-term simulation** — map generation, seasons/weather, disasters, landmarks/tourism, larger infrastructure projects and multi-city saves.
9. **Android delivery** — touch-first UI, landscape layout, pause/resume, safe autosave, thermal-aware quality settings, signed APK and on-device regression tests.
10. **Community website** — game introduction, version history, APK download, moderated feedback and comments (with a real backend; no fake local-only comment form).

## Release gates
- Do not mark a feature complete based only on a UI button or a self-test log from an old build.
- Each feature needs functional tests, save/load compatibility tests and a visual/runtime check.
- Each Android release needs a successful signed APK export and an actual Reno14 install/play test.
