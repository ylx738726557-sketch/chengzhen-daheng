# Reference Source Performance Audit (2026-12-21)

Scope: static inspection of the uploaded `town-tycoon-3d/main.gd` (Godot 4.3). This is source-level analysis, not an Android benchmark. No claim is made that the changes below have already been implemented or measured on a Reno14.

## Confirmed existing optimizations

The reference source already contains several useful mobile-oriented measures:
- Vegetation is split into 512 m MultiMesh buckets in `_veg_multimesh()`, with visibility-range culling and shadows disabled for those instances.
- Terrain LOD is refreshed on a timer rather than every frame.
- Day/night material and lighting changes are throttled by `env_timer` to roughly 4 updates/second.
- Pedestrians are capped by quality tier, spawned on a timer, and reduced when the camera is far away.
- The dynamic quality controller uses a frame-time EMA and changes quality on a 2-second cadence.
- Dirty terrain/zones/vegetation work is coalesced behind a 0.35-second timer.

These systems should be preserved and measured before being rewritten.

## High-priority source hotspots

### 1. Vehicle following performs repeated nested scans

In `_update_cars()`, each car iterates the complete `cars` array to find a same-road/same-direction leader. The same relationship is scanned again in the signal-check branch and again during hard anti-overlap correction. This creates repeated O(C²) work per update even though the car population is capped by quality tier.

**Recommended correction:** build a per-road/per-direction list once per traffic update, sort by route distance, and calculate the nearest leader from adjacent entries. Reuse that leader result for speed control and overlap prevention. Preserve signal, toll and turn-selection rules. Add regression tests for headway, no overlap, red-light stopping and route transitions.

### 2. Road and intersection queries are linear scans inside vehicle updates

Vehicles repeatedly inspect intersections and search roads near route endpoints. This multiplies the cost of traffic updates as the city grows.

**Recommended correction:** maintain spatial buckets for intersections and road endpoints, updated only when road geometry changes. Query nearby buckets instead of scanning all intersections/roads. Keep the existing exact geometric checks after candidate filtering.

### 3. Terrain edits can trigger whole-map vegetation rebuilds

In `_process_rest()`, dirty terrain work calls both `_build_terrain()` and `_build_vegetation()`. Vegetation generation samples the 512×512 map at a two-cell interval (about 65,536 candidate positions before filters) and recreates its MultiMesh buckets. A local terrain edit can therefore cause global work.

**Recommended correction:** track dirty map chunks. Rebuild only affected terrain chunks and vegetation buckets; retain the existing MultiMesh batching within each chunk. Debounce edits, but do not postpone visible road/build feedback indefinitely.

### 4. Repeated environment material writes need profiling, not blanket removal

The environment update throttles to about 4 Hz, but iterates facade, glass, industrial and lit material arrays to update emission. This may be acceptable; measure its time before optimizing. Cache material groups and update only when the lamp factor changes enough to matter.

### 5. Dynamic quality currently reacts to frame time but needs device-aware validation

The source already has a frame-time EMA and quality adjustment. Its thresholds must be validated on Android with thermal warm-up, camera movement, dense cities and long sessions. A desktop or dummy-renderer self-test cannot establish mobile performance.

## Implementation sequence

1. Add a repeatable benchmark save and on-device telemetry: average/median frame time, 1% low, draw calls, visible objects, primitives, memory and temperature/thermal state where Android APIs expose it.
2. Optimize vehicle leader lookup and add traffic regression tests.
3. Add spatial buckets for intersection/endpoint candidate queries.
4. Convert terrain and vegetation dirty flags into chunk-level dirty sets; verify edits at chunk boundaries.
5. Profile material updates, shadow cost, lights and transparent effects; tune only measured hotspots.
6. Validate Performance/Balanced/Quality presets on the Reno14 after 15–20 minutes of continuous play.

## Acceptance gates

- No visual regression to the reference source's 3D roads, facades, terrain, bridges or vegetation.
- Traffic tests prove no same-lane overlap and preserve red-light/toll behavior.
- A local terrain edit does not rebuild unrelated chunks.
- Android performance reports include a warmed-up run and a dense-city save, not only an empty map.
- Release target: stable 30 FPS on the Reno14 balanced profile; higher frame rates are a bonus, not a promise until measured.
