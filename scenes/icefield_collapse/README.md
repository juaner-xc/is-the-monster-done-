# 第一章冰原崩塌原型

在 Godot 4.7 中打开 `res://scenes/icefield_collapse/collapse_demo.tscn`，按 **F6** 运行当前场景。按 **F** 或 **空格**开始，播放完可用同一按键重播，按 **R** 随时重置。演示复用雪山山口几何、第三人称镜头震动采样和第一章音效。场景内的雪坡、轨道和洞口用作取景。

| 时间 | 演出 |
| --- | --- |
| 0–4 秒 | 阵风改变落雪方向，出现短震 |
| 4–8 秒 | 冰裂沿地面延伸，冰霜扩散，冰晶依次升起 |
| 8–14 秒 | 雪脊碎块沿坡滑落，雪尘和短暂白幕压过视野 |
| 14–20 秒 | 雪尘回落，镜头沿轨道靠近暖灯，提示撤离方向 |

## 文件和接口

- `collapse_demo.tscn` 和 `collapse_demo.gd` 提供独立取景、按键、字幕和音效。
- `collapse_sequence.tscn` 和 `collapse_sequence.gd` 提供可实例化的特效、定位标记和统一的 20 秒 `AnimationPlayer`。在宿主场景里将模块局部地面 Y=0 对齐雪面，用 `AvalancheOrigin` 定位雪脊、`ExitAnchor` 定位撤离方向。冰裂沿模块局部坐标布置，正式地形接入时需校准。
- `start() -> bool` 开始演出，播放中重复调用返回 `false`。`reset_sequence()` 取消并恢复初始效果，取消时不触发交接。
- `phase_changed(phase)` 可接字幕或音乐，阶段值依次为 0、1、2、3。`shake_requested(strength, duration)` 在章节里可连到 `game.gd` 已有的 `_on_camera_shake_requested`。若结尾仍使用独立 `ending_camera`，应把震动消费端接到当时的活动镜头。
- `escape_ready(exit_transform, duration_seconds)` 在第 20 秒触发一次，传入出口的世界变换和 60–100 秒目标时长，默认 80 秒。宿主可据此启动逃亡关卡，并在逃亡结束时释放特效实例。模块中的白幕可用 `show_whiteout` 关闭。
- `scripts/game.gd` 和 `scripts/third_person_camera.gd` 复用同一段震动采样计算。第一章震动请求、衰减、跟随顺序和随机数调用保持原有行为。

## 正式接入点

在 `furnace_aftermath.gd` 的 `_advance_ending()` 中，玩家看完旧运输道最后一段字幕并确认前往火山工坊时，现有代码会设置 `snow_tunnel_seen`，保存并调用 `_complete()`。正式接入可在此处、`_complete()` 之前启动崩塌，等待 `escape_ready` 交接给逃亡玩法，再由逃亡的完成事件接回原有存档和切章流程。旧线允许玩家沿运输道离开，即便跳过可选的炉芯处理。接入时应保留这条分支。正式流程需要宿主处理锁输入、活动相机、重复确认以及退出或失败时的清理。

本地演示未接到章节剧情。碎块、冰裂和雪尘都是视觉效果。60–100 秒逃亡的移动、碰撞、失败和检查点仍由后续关卡实现。

## 来源和许可证

两个上游均为 MIT。许可证全文及 Ice Spike VFX 的第三方声明位于 `third_party/`。

**TCA Weather System** · 保留雪粒的渐变贴图、发射配置以及阵风、扰动和风速平滑的核心思路。改为有固定粒子预算的 `CPUParticles3D`，按时间轴调整重力方向与下落速度。风力仅作用于模块自己的雪粒。

- [snow_particles.tscn](https://github.com/kS222138/TCA_Weather_System/blob/main/addons/TCA_Weather_System/particles/snow_particles.tscn) · blob `27fb56563dc58fd1ce4a41f6a0b5761707536535`
- [wind_controller.gd](https://github.com/kS222138/TCA_Weather_System/blob/main/addons/TCA_Weather_System/scripts/wind_controller.gd) · blob `60b2f84c3f612c8cc450e93a2ca9638d27219644`

**Godot Ice Spike VFX** · 移植 CPU 晶体几何、冰晶材质和地面冰霜着色器。晶体材质从 MultiMesh 自定义数据改为适用于普通 MeshInstance3D 的位置种子，两个材质减少了噪声采样次数。

- [CrystalGeometryBuilder.gd](https://github.com/358100557/godot-ice-spike-vfx/blob/main/scripts/CrystalGeometryBuilder.gd) · blob `af75e04b9a216db1e1bda4412c8607d616549b10`
- [ice_crystal.gdshader](https://github.com/358100557/godot-ice-spike-vfx/blob/main/shaders/ice_crystal.gdshader) · blob `9e2488a7a8ad6ae2b6c309dd3025c3d13c703b2c`
- [frost_ground.gdshader](https://github.com/358100557/godot-ice-spike-vfx/blob/main/shaders/frost_ground.gdshader) · blob `838cc191e7da2a99c0e8d5ae86770be305092ff2`

## 验证
使用本机 Godot 4.7.1。演示通过 headless 和桌面 OpenGL Compatibility 播放检查，覆盖四个特效阶段、震动事件、重播、重置和单次交接。第一章 `main.tscn` 通过 headless 启动检查。整项目编辑器扫描仍会报告原有工具 `tools/build_detailed_furnace.gd:70` 的混合缩进错误。移动设备尚未实测。

## 回滚

修改前的两个脚本备份位于 A 盘外层工程目录下的 `icefield_collapse_backup_20261210`。删除整个 `scenes/icefield_collapse/`，再把两个脚本还原到 `scripts/` 就能回滚本次变更。若备份后又编辑过这两个脚本，请只撤销 `sample_shake()` 的定义及调用，保留后续编辑和原工作区改动。
