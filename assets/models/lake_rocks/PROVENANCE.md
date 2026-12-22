# 湖岸岩石（Tevy CC0）

- 来源（均为 CC0 1.0，公共领域，可商用、无需署名）：
  - Snowy Granite Boulder — https://tevy.dev/models/snowy-boulder
  - Granite Boulder — https://tevy.dev/models/granite-boulder
  - Half-Buried Granite Boulder — https://tevy.dev/models/half-buried-boulder
  - Granite Erratic Boulder — https://tevy.dev/models/erratic-boulder
- 取用版本：每个模型的 `v1/lod1.glb`（约 1500–3000 三角面，含 KTX2 颜色 / 法线 / ORM 贴图）。
- 处理流程（仅解码几何压缩与量化，不改贴图、材质与轮廓）：
  1. `python tools/decode_tevy_glb.py <lod1.glb> backups/lake_ice_20261218/converted/<name>.glb` —— 用 meshoptimizer 解开 `EXT_meshopt_compression` 与 `KHR_mesh_quantization`，输出普通 glTF。
  2. `Godot_v4.7.2 --headless --path . -s res://tools/import_tevy_rocks.gd` —— 合并为单曲面 `ArrayMesh`（原点在模型底部），内嵌贴图并生成自动 LOD，保存为本目录的 `.res`。
- 运行时：`scripts/snow_lake_visual.gd` 用 `MultiMeshInstance3D` 批量摆放，材质统一走 `assets/shaders/lake_rock.gdshader`（冷色调 + 朝上表面覆雪）；只有较大的湖缘石块生成圆柱碰撞体。
