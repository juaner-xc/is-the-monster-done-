# Lake Ice 材质（CC0）

- 来源：https://tevy.dev/materials/ice （v1，2026-10-27）
- 许可：CC0 1.0（公共领域，可商用、无需署名；页面元数据 `license: CC0-1.0`）
- 原始文件（直接下载，未改动内容）：
  - `lake_ice_color.ktx2` ← `/materials/ice/v1/color-2k.ktx2`（2048²，ETC1S，sRGB）
  - `lake_ice_normal.ktx2` ← `/materials/ice/v1/normal-2k.ktx2`（2048²，UASTC，OpenGL 法线）
  - `lake_ice_orm.ktx2` ← `/materials/ice/v1/orm-2k.ktx2`（2048²，UASTC；R=AO，G=粗糙度，B=金属度）
- 用途：第一章冰湖冰面 `assets/shaders/lake_ice.gdshader` 的底色 / 法线 / 粗糙度来源（3 m 一循环，贴图含透明冰、气泡、白色裂纹与霜斑）。
- 说明：Godot 4.7 直接 `ResourceLoader.load()` 读取 `.ktx2`（运行时会转码），因此目录内没有 `.import` 文件；请勿删除 `.uid`。
