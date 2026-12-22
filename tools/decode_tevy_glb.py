"""Decode CC0 Tevy GLB files (meshopt/quantized) into plain glTF for Godot's importer.

Usage: python tools/decode_tevy_glb.py <src.glb> <dst.glb>
Geometry buffers are expanded and quantized attributes normalized; original images,
materials, node transforms and KTX2 textures are kept.
"""
import ctypes
import json
import os
import struct
import sys
from pathlib import Path

DLL = Path(r"A:\MonsterDone_Godot(3平台看不见)\stage_work_tmp\spring_blender_runtime\meshoptimizer.dll")


def decode(src: Path, dst: Path) -> None:
    os.add_dll_directory(str(DLL.parent))
    lib = ctypes.CDLL(str(DLL))
    for name in ("meshopt_decodeVertexBuffer", "meshopt_decodeIndexBuffer", "meshopt_decodeIndexSequence"):
        f = getattr(lib, name)
        f.restype = ctypes.c_int
        f.argtypes = [ctypes.c_void_p, ctypes.c_size_t, ctypes.c_size_t, ctypes.c_void_p, ctypes.c_size_t]
    raw = src.read_bytes()
    length = struct.unpack_from("<I", raw, 12)[0]
    j = json.loads(raw[20:20 + length])
    data = raw[28 + length:]
    decoded = []
    for view in j["bufferViews"]:
        ext = view.get("extensions", {}).get("EXT_meshopt_compression")
        if ext is None:
            off = view.get("byteOffset", 0)
            decoded.append(data[off:off + view["byteLength"]])
            continue
        if ext.get("filter") and ext["filter"] != "NONE":
            raise RuntimeError("unsupported meshopt filter: " + str(ext["filter"]))
        off = ext.get("byteOffset", 0)
        comp = data[off:off + ext["byteLength"]]
        output = ctypes.create_string_buffer(ext["count"] * ext["byteStride"])
        fn = {
            "ATTRIBUTES": lib.meshopt_decodeVertexBuffer,
            "TRIANGLES": lib.meshopt_decodeIndexBuffer,
            "INDICES": lib.meshopt_decodeIndexSequence,
        }[ext["mode"]]
        ret = fn(output, ext["count"], ext["byteStride"], comp, len(comp))
        if ret != 0:
            raise RuntimeError(f"meshopt decoding failed {ret}")
        decoded.append(output.raw)

    def accessor(i):
        a = j["accessors"][i]
        v = j["bufferViews"][a["bufferView"]]
        fmt = {5120: "b", 5121: "B", 5122: "h", 5123: "H", 5125: "I", 5126: "f"}[a["componentType"]]
        n = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}[a["type"]]
        pattern = "<" + fmt * n
        size = struct.calcsize(pattern)
        stride = v.get("byteStride", size)
        start = a.get("byteOffset", 0)
        vals = [struct.unpack_from(pattern, decoded[a["bufferView"]], start + k * stride) for k in range(a["count"])]
        if a.get("normalized"):
            scale = {5120: 127, 5121: 255, 5122: 32767, 5123: 65535}[a["componentType"]]
            vals = [tuple(max(-1.0, x / scale) for x in row) for row in vals]
        return vals

    out = {k: j[k] for k in ("asset", "scene", "scenes", "nodes", "materials", "samplers", "textures", "images") if k in j}
    out.update({"meshes": [], "buffers": [{}], "bufferViews": [], "accessors": []})
    out["extensionsUsed"] = [e for e in j.get("extensionsUsed", [])
                             if e not in ("KHR_mesh_quantization", "EXT_meshopt_compression", "KHR_materials_specular")]
    out["extensionsRequired"] = [e for e in j.get("extensionsRequired", [])
                                 if e not in ("KHR_mesh_quantization", "EXT_meshopt_compression")]
    for mat in out.get("materials", []):
        mat.get("extensions", {}).pop("KHR_materials_specular", None)
    blob = bytearray()

    def view(buf, target=None):
        blob.extend(b"\0" * (-len(blob) % 4))
        start = len(blob)
        blob.extend(buf)
        v = {"buffer": 0, "byteOffset": start, "byteLength": len(buf)}
        if target:
            v["target"] = target
        out["bufferViews"].append(v)
        return len(out["bufferViews"]) - 1

    for im in out.get("images", []):
        im["bufferView"] = view(decoded[im["bufferView"]])

    def put(vals, t, is_index=False, position=False):
        pattern = "<" + ("I" if is_index else "f") * len(vals[0])
        buf = b"".join(struct.pack(pattern, *row) for row in vals)
        a = {"bufferView": view(buf, 34963 if is_index else 34962),
             "componentType": 5125 if is_index else 5126, "count": len(vals), "type": t}
        if position:
            a.update(min=[min(row[k] for row in vals) for k in range(3)],
                     max=[max(row[k] for row in vals) for k in range(3)])
        out["accessors"].append(a)
        return len(out["accessors"]) - 1

    for mesh in j["meshes"]:
        m = {"name": mesh.get("name"), "primitives": []}
        for p in mesh["primitives"]:
            attr = {}
            for key, i in p["attributes"].items():
                if key == "_WIND":
                    continue
                attr[key] = put(accessor(i), j["accessors"][i]["type"], position=key == "POSITION")
            inds = put(accessor(p["indices"]), "SCALAR", True)
            m["primitives"].append({"attributes": attr, "mode": 4, "material": p.get("material"), "indices": inds})
        out["meshes"].append(m)
    blob.extend(b"\0" * (-len(blob) % 4))
    out["buffers"][0]["byteLength"] = len(blob)
    js = json.dumps(out, separators=(",", ":")).encode()
    js += b" " * (-len(js) % 4)
    dst.parent.mkdir(parents=True, exist_ok=True)
    (dst.parent / ".gdignore").touch()
    dst.write_bytes(struct.pack("<III", 0x46546C67, 2, 12 + 8 + len(js) + 8 + len(blob))
                    + struct.pack("<II", len(js), 0x4E4F534A) + js
                    + struct.pack("<II", len(blob), 0x004E4942) + blob)
    print(f"decoded {src.name} -> {dst.name}: {len(blob)} bytes, {len(out['meshes'])} mesh(es)")


if __name__ == "__main__":
    decode(Path(sys.argv[1]), Path(sys.argv[2]))
