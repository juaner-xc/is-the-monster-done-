"""Decode the user's CC0 Tevy pine GLB for Godot's glTF importer."""
import ctypes, os, json, struct
from pathlib import Path
src=Path(r"C:\Users\27215\Downloads\snowy-pine-v1-lod0.glb")
dllpath=Path(r"A:\MonsterDone_Godot(3平台看不见)\stage_work_tmp\spring_blender_runtime\meshoptimizer.dll")
dll_dir=os.add_dll_directory(str(dllpath.parent))
lib=ctypes.CDLL(str(dllpath))
for name in ("meshopt_decodeVertexBuffer","meshopt_decodeIndexBuffer","meshopt_decodeIndexSequence"):
 f=getattr(lib,name);f.restype=ctypes.c_int;f.argtypes=[ctypes.c_void_p,ctypes.c_size_t,ctypes.c_size_t,ctypes.c_void_p,ctypes.c_size_t]
raw=src.read_bytes(); length=struct.unpack_from("<I",raw,12)[0]; j=json.loads(raw[20:20+length]); data=raw[28+length:]
decoded=[]
for view in j["bufferViews"]:
 ext=view.get("extensions",{}).get("EXT_meshopt_compression")
 if ext is None:
  off=view.get("byteOffset",0); decoded.append(data[off:off+view["byteLength"]]); continue
 assert not ext.get("filter") or ext["filter"]=="NONE"
 off=ext.get("byteOffset",0); comp=data[off:off+ext["byteLength"]]
 output=ctypes.create_string_buffer(ext["count"]*ext["byteStride"])
 fn={"ATTRIBUTES":lib.meshopt_decodeVertexBuffer,"TRIANGLES":lib.meshopt_decodeIndexBuffer,"INDICES":lib.meshopt_decodeIndexSequence}[ext["mode"]]
 ret=fn(output,ext["count"],ext["byteStride"],comp,len(comp))
 if ret!=0: raise RuntimeError(f"meshopt decoding failed {ret}")
 decoded.append(output.raw)
print("Decoded",len(decoded),"buffer views")
def accessor(i):
 a=j["accessors"][i]; v=j["bufferViews"][a["bufferView"]]
 fmt={5120:"b",5121:"B",5122:"h",5123:"H",5125:"I",5126:"f"}[a["componentType"]]
 n={"SCALAR":1,"VEC2":2,"VEC3":3,"VEC4":4}[a["type"]]
 pattern="<"+fmt*n; size=struct.calcsize(pattern); stride=v.get("byteStride",size); start=a.get("byteOffset",0)
 vals=[struct.unpack_from(pattern,decoded[a["bufferView"]],start+k*stride) for k in range(a["count"])]
 if a.get("normalized"):
  scale={5120:127,5121:255,5122:32767,5123:65535}[a["componentType"]]
  vals=[tuple(max(-1.0,x/scale) for x in row) for row in vals]
 return vals
# Keep original textures/materials and node transforms; expand indices and quantized attributes.
out={k:j[k] for k in ("asset","scene","scenes","nodes","materials","samplers","textures","images") if k in j}
out.update({"meshes":[],"buffers":[{}],"bufferViews":[],"accessors":[]})
out["extensionsUsed"]=[e for e in j["extensionsUsed"] if e not in ("KHR_mesh_quantization","EXT_meshopt_compression","KHR_materials_specular")]
out["extensionsRequired"]=[e for e in j["extensionsRequired"] if e not in ("KHR_mesh_quantization","EXT_meshopt_compression")]
for mat in out["materials"]:
 mat.get("extensions",{}).pop("KHR_materials_specular",None)
blob=bytearray()
def view(data,target=None):
 blob.extend(b"\0"*(-len(blob)%4)); start=len(blob); blob.extend(data)
 v={"buffer":0,"byteOffset":start,"byteLength":len(data)}
 if target: v["target"]=target
 idx=len(out["bufferViews"]); out["bufferViews"].append(v); return idx
for im in out["images"]: im["bufferView"]=view(decoded[im["bufferView"]])
def put(vals,t,is_index=False,position=False):
 pattern="<"+("I" if is_index else "f")*len(vals[0])
 data=b"".join(struct.pack(pattern,*row) for row in vals)
 a={"bufferView":view(data,34963 if is_index else 34962),"componentType":5125 if is_index else 5126,"count":len(vals),"type":t}
 if position: a.update(min=[min(row[k] for row in vals) for k in range(3)],max=[max(row[k] for row in vals) for k in range(3)])
 idx=len(out["accessors"]);out["accessors"].append(a);return idx
for mesh in j["meshes"]:
 m={"name":mesh.get("name"),"primitives":[]}
 for p in mesh["primitives"]:
  attr={}
  for key,i in p["attributes"].items():
   if key=="_WIND": continue
   attr[key]=put(accessor(i),j["accessors"][i]["type"],position=key=="POSITION")
  inds=put(accessor(p["indices"]),"SCALAR",True)
  m["primitives"].append({"attributes":attr,"mode":4,"material":p["material"],"indices":inds})
 out["meshes"].append(m)
blob.extend(b"\0"*(-len(blob)%4));out["buffers"][0]["byteLength"]=len(blob)
js=json.dumps(out,separators=(",",":")).encode();js+=b" "*(-len(js)%4)
d=Path("backups/ch01_tevy_pines_20261218/converted");d.mkdir(exist_ok=True);(d/".gdignore").touch()
(d/"snowy_pine_decoded.glb").write_bytes(struct.pack("<III",0x46546c67,2,12+8+len(js)+8+len(blob))+struct.pack("<II",len(js),0x4e4f534a)+js+struct.pack("<II",len(blob),0x004e4942)+blob)
print("Converted geometry and original textures:",len(blob),"bytes")