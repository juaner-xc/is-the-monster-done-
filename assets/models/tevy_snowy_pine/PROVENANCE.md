# Tevy snowy pine
Source: https://tevy.dev/models/snowy-pine
User-provided file: snowy-pine-v1-lod0.glb
License metadata embedded in input GLB: CC0 1.0, https://tevy.dev.
Converted meshopt/quantized geometry to standard glTF; original materials, textures, and silhouette preserved. Combined source surfaces with root at ground level, generated Godot automatic mesh LODs. Static variant (source custom wind attribute not used).

Performance variant: `snowy_pine_mid_lod.res` uses the first existing imported LOD index buffer of each source surface (6,776 triangles total), saved without duplicate material textures. Runtime material overrides reuse the original surfaces. It is derived from the same original asset and follows the same license. Rebuild using `tools/bake_tevy_mid_lod.gd`.
