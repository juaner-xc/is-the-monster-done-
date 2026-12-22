# Chapter 1 performance pass

2026-12-18. Changes only to chapter-one weather, added winter pine visuals, town static imported detail and the snow map sun.

Default Medium: 852 allocated weather particles (was 1928); 20 Hz particle simulation, about 15 Hz material/atmosphere updates; near-camera shelter mask; GPU collision kept on High only, shader masking active at all tiers. Ground drift remains on Medium/High. Weather Toolkit and footprint burial remain.

Tevy: full source mesh up to 16 m, actual baked source LOD (6776 triangles) to 49 m, far matching lightweight snow-pine silhouette to 245 m. Cheap shadow silhouette to 35 m. Original tree root, position, bounds, and collider retained. Town small imported detail has distance visibility limits; no scene objects or collision relocated. Sun uses 2 splits to 38 m.

Chapter-specific 3D resolution scale: Low 0.70, Medium 0.82, High 1.0 (or existing lower resolution). Storm far-plane reduction fades in only in heavy snow; original camera/viewport settings restored on exit. 2D UI remains full resolution. Inspector on SnowWeatherController exposes quality, optimize_3d_resolution, medium_3d_scale and storm_distance_culling.

Fixed camera benchmark, 960x540, Godot 4.7.2 Compatibility, RTX 4060 Laptop GPU, short samples (not long-session FPS guarantees):
| View | Before FPS | After FPS | Before draw calls | After draw calls | Before triangles | After triangles |
|---|---:|---:|---:|---:|---:|---:|
| Lake | 57.17 | 62.97 | 5065 | 3157 | 7369017 | 3945033 |
| Town | 67.44 | 73.77 | 2469 | 1595 | 1211244 | 618652 |

Reproduce with `tools/benchmark_ch01_weather.gd`. Benchmark confirmed 56 LOD-equipped pine models, 111 strike-tree trunk colliders, three snow layers, 14 shelters and the actual toolkit controller. Godot's shader cache write warnings remain in the restricted test environment. Results do not establish sustained performance at all resolutions.


## Special pass: storm + combat frame spikes

* Esc > Settings exposes Low/Medium/High and independent native 3D resolution. F3 exposes frame times, render calls, triangles, physics/process costs and batch statistics.
* The shared distant winter tree visuals are instanced per 96m cell with hysteresis; individual tree state, collisions, lightning targets and white trees are untouched. Unique holiday trees are excluded. Shadow range on low/medium/high is 25/38/70m. Boundary mist uses a perimeter mesh instead of a full 800x800 plane.
* The chapter-one combat budget reuses 16 shader-based hit flash meshes; primary fire rings allocate particle capacity once before emitting. Small secondary sparks use tiered particle counts, cosmetic shadow disabled and a limited number of auxiliary lights. Damage, hit detection, cooking, burn and slow remain unchanged. Ice FX scenes are cached after first load. When combat overlaps severe snow, only distant/mid flakes and ground drift reduce visual emission smoothly, returning to normal after the burst. Near flakes, fog, wind and footprint burial are not reduced by this budget.
* A 64x64 isolated SubViewport briefly renders cosmetic shader variants on chapter entry. It does not cast a gameplay attack or produce sound.
* Test: `tools/benchmark_ch01_special.gd`. Two visual-only simultaneous bursts (3 enhanced fire rings + 12 hit flashes) in storm; no damage to actual enemies. Test validates 115 batch candidates, 111 trunk colliders, 56 Tevy LOD trees, 3 snow layers, 14 shelters, 128 perimeter triangles and quality settings UI.
* Initial cold/warm repeated burst before isolated viewport warmup: peak 154.95ms / 26.28ms respectively, warm p95 16.34ms. Test environment cannot write the shader cache; initial graphics shader compilation may differ on a normal launch. Short fixed camera tests are not long-session or gameplay FPS guarantees.

Final warmup run (960x540, Medium, RTX 4060 Laptop GPU): Lake 59.88 FPS, town 72.86 FPS. First burst 61.99 FPS, p95 17.88ms, max 91.92ms; second burst 69.05 FPS, p95 16.22ms, max 26.75ms. Cold peak was reduced from 154.95ms in the preceding run, but is still observable. All structural checks passed (SPECIAL_TEST=true). Shader-cache write errors from the restricted runtime still occurred. Log: backups/ch01_performance_special_20261218/benchmark_warm.log.

## Clear snowfall revision (supersedes earlier weather defaults)
User requested no snowy haze, only visible snowflakes and distant scenery. Weather Atmosphere Toolkit runtime, environment/volumetric fog, ground drift, boundary fog/glass meshes, automatic blizzards and storm camera-distance reduction are disabled by default. Native snow retains three layers and shelter masking; explicitly triggered storms still affect snowfall and footprint burial but do not stretch snowflakes into streaks or introduce fog. Low/Medium/High allocate 300/538/1014 flakes, with cosmetic GPU collision disabled. Existing map geometry, collision and LOD remain.
Render regression at 960x540 on RTX 4060 Laptop GPU: Lake 61.16 FPS, Town 71.04 FPS; first/second forced battle burst 61.90/66.23 FPS. All tests passed. Fog density 0, toolkit and drift absent, camera far=420 (original benchmark), 111 tree colliders and 14 shelters retained. Frame rate is comparable to prior build; distant scenery remaining visible can counteract some savings. Log: backups/ch01_clear_snow_20261218/benchmark.log.
