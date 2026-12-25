# PYROLUX Lite — 接入备忘

MIT。来自 https://github.com/kai777123/godot-4-free-fire-vfx（合集：https://github.com/kai777123/godot-4-free-vfx 的 `fire/`）。
版本 1.1.2（Lite）。`LICENSE` / `CREDITS.txt` 与上游一致，`README.md` 是上游原文。**这个目录是 vendored 第三方代码，不要改里面的文件**，要调参就在调用处设置属性。

## 里面有什么

| 类 | 文件 | 用途 |
|---|---|---|
| `PyroluxFire3D` | `nodes_3d/pyrolux_fire_3d.gd` | 持续燃烧的火（营火 / 火把 / 火圈 / 火墙），循环播放 |
| `PyroluxExplosion3D` | `nodes_3d/pyrolux_explosion_3d.gd` | 一次性地面爆炸：火球、烟、火星、碎屑、尘环、冲击波、焦痕 |
| `Pyrolux` | `core/pyrolux.gd` | 全局设置与 `spawn()` 一行调用 |
| `PyroluxPalette` | `core/pyrolux_palette.gd` | 调色板资源，Lite 只带 `palettes/orange.tres` |

关键属性（其余见 `README.md` 与类里的 `@export`）：

- 火：`shape`（`POINT/DISK/LINE/RING/BOX`）、`size: Vector3`、`flame_height`、`flame_width`、`tongues`(7)、`puffs`(40)、`embers`(24)、`smoke`(16)、`heat`(0–1.5)、`lean`、`flicker_speed`
- 火的方法：`ignite()` / `extinguish()` / `is_burning()`
- 爆炸：`style`（`GROUND/AIR/MUSHROOM/NAPALM`）、`radius`(2.0)、`fireball`(36)、`smoke`(28)、`sparks`(60)、`debris`(24)、`dust`、`shockwave`、`scorch`、`scorch_time`(10)、`burn_time`(6)
- 爆炸的方法：`explode()` / `explode_at(point)` / `get_duration()`；`is_one_shot()` 恒 true

## 在本工程里的注意点

- **`light_enabled` 默认 true，会挂一盏 OmniLight3D。**本工程是 `gl_compatibility`，全场灯上限 4 盏（火山洞窟的炉火已经占位），凡是常驻或高频创建的特效都要 `light_enabled = false`，否则会把场景里的灯挤掉。
- 爆炸的 `duration` 由 `scorch_time` 决定，默认 **10 秒**；配合 `free_when_done` 时节点要留 10 秒。命中类特效要把 `scorch` 关掉或把 `scorch_time` 压到 0.5 秒以内。
- 特效全靠顶点着色器，Compatibility 下**第一次绘制时才编译 shader**，所以第一次放会掉一帧。想要预热就在加载画面里建一个扔到镜头外的实例。
- 类名靠全局类缓存注册；新拉进包之后要让编辑器扫一遍（`--headless --editor --path . --quit`），否则脚本里写 `PyroluxFire3D.new()` 会报「Identifier not declared」。
