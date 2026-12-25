# EDGEFLUX Lite — 接入备忘

MIT。来自 https://github.com/kai777123/godot-4-free-sword-vfx（合集：https://github.com/kai777123/godot-4-free-vfx 的 `sword/`）。
版本 1.0.3（Lite）。`LICENSE` / `CREDITS.txt` 与上游一致，`README.md` 是上游原文。**这个目录是 vendored 第三方代码，不要改里面的文件**，要调参就在调用处设置属性。

## 里面有什么

| 类 | 文件 | 用途 |
|---|---|---|
| `EdgefluxWeaponTrail3D` | `nodes_3d/edgeflux_weapon_trail_3d.gd` | 世界空间采样的挥砍拖尾 |
| `EdgefluxSlash3D` | `nodes_3d/edgeflux_slash_3d.gd` | 一次性弧形刀光：`CRESCENT/WIDE/SPIN/CROSS/DOUBLE` |
| `EdgefluxHit3D` | `nodes_3d/edgeflux_hit_3d.gd` | 一次性命中：闪光、圆环、火星、光脉冲；`SPARK/CRITICAL/BLUNT/MAGIC` |
| `EdgefluxPalette` | `core/edgeflux_palette.gd` | 调色板资源，Lite 带 `palettes/steel.tres` 与 `azure.tres` |

Lite 里**没有** `Edgeflux` 静态辅助类（`Edgeflux.spawn()` 那句是全量版的），要自己 `new()` 再 `add_child`。

关键属性：

- 刀光：`shape`、`look`（`GLOW/SOLID`）、`arc_degrees`(150)、`radius`(1.6)、`band`(0.85)、`duration`(0.32)、`trail_length`、`thickness`、`edge_width`、`dissolve`、`streaks`、`flip`、`alternate`、`afterimage`、`sparks`、`spark_count`(14)
- 刀光的方法：`slash(reverse := false)`
- 命中：`style`、`size`(1.0)、`duration`(0.35)、`spark_count`(26)、`spark_speed`、`spark_gravity`；方法 `hit(at: Vector3, normal := Vector3.ZERO)`、`play()`
- 拖尾：`base_offset` / `tip_offset`、`base_node` / `tip_node`、`emitting`、`auto_emit_speed`、`lifetime`、`taper`、`coverage`、`style`；方法 `start()` / `burst(seconds)` / `clear()` / `get_tip_position()`
- 基类：`intensity`、`time_scale`、`autoplay`、`loop`、`free_when_finished`、`light_enabled`、`light_energy`、`light_range`；`play()` / `stop()` / **`is_active()`**；信号 `finished`

## 在本工程里的注意点

- **查询播放状态用 `is_active()`，Lite 里没有 `is_playing()`。**写错会直接 `Invalid call`。
- **`light_enabled` 默认 true。**本工程 `gl_compatibility` 全场只有 4 盏灯，刀光/命中这类高频特效一律显式关掉。
- 一次性的弧光和命中要 `free_when_finished = true`，否则会在命中点留一堆空节点。
- `slash()` / `hit()` 都要求节点已在场景树里（要先 `add_child`），它们靠 `_build()` 出来的内部网格。
- 类名靠全局类缓存注册；新拉进包之后要让编辑器扫一遍（`--headless --editor --path . --quit`）。
