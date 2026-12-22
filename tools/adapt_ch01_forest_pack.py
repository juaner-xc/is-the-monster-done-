"""Adapt the user's Hooray4brains GLBs for the snowy chapter. No raw assets copied."""
from pathlib import Path
import json, struct, zipfile, math, sys
ZIP = Path(r"C:\Users\27215\Downloads\Free Forest Nature Pack Updated.zip")
OUT = Path("backups/ch01_forest_pack_20261218/converted")
OUT.mkdir(parents=True, exist_ok=True)
(OUT/".gdignore").touch()
MODELS = [
 ("Trees/Spruce/Flat_Tree_Spruce_medium.glb","blue_spruce",0.42,"#366b79"),
 ("Trees/Spruce/Flat_Tree_Spruce_large.glb","snow_spruce",0.21,"#315e73"),
 ("Trees/Pine/Flat_Tree_Pine_small.glb","blue_pine",0.62,"#477482"),
 ("Trees/Pine/Flat_Tree_Pine_medium.glb","snow_pine",0.13,"#345968"),
 ("Bushes/Flat_Bush_Clumps_small.glb","frost_bush",0.36,"#7599a5"),
 ("Bushes/Flat_Bush_medium.glb","snow_bush",0.25,"#698d9b"),
]
def linear(hex_):
 vals=[int(hex_[i:i+2],16)/255 for i in (1,3,5)]
 return [v/12.92 if v<=.04045 else ((v+.055)/1.055)**2.4 for v in vals]+[1]
def material(name,color):
 return {"name":name,"pbrMetallicRoughness":{"baseColorFactor":linear(color),"metallicFactor":0,"roughnessFactor":.95}}
def read_acc(j,buf,i):
 a=j["accessors"][i]; v=j["bufferViews"][a["bufferView"]]
 n={"SCALAR":1,"VEC2":2,"VEC3":3}[a["type"]]
 fmt={5126:"f",5125:"I",5123:"H",5121:"B"}[a["componentType"]]*n
 sz=struct.calcsize("<"+fmt); off=v.get("byteOffset",0)+a.get("byteOffset",0)
 return [struct.unpack_from("<"+fmt,buf,off+k*v.get("byteStride",sz)) for k in range(a["count"])]
def write_model(z,src,name,threshold,blue):
 raw=z.read("Free Forest Nature Pack/"+src)
 ln=struct.unpack_from("<I",raw,12)[0]; j=json.loads(raw[20:20+ln]); buf=raw[28+ln:]
 assert len(j["nodes"])==1 and len(j["meshes"])==1
 prims=j["meshes"][0]["primitives"]
 allpos=[p for prim in prims for p in read_acc(j,buf,prim["attributes"]["POSITION"])]
 ymin=min(p[1] for p in allpos); ymax=max(p[1] for p in allpos); h=ymax-ymin
 # Original trunk-centered pivot, raise model base to zero; bushes centered by AABB.
 is_bush=src.startswith("Bushes")
 cx=(max(p[0] for p in allpos)+min(p[0] for p in allpos))/2 if is_bush else 0
 cz=(max(p[2] for p in allpos)+min(p[2] for p in allpos))/2 if is_bush else 0
 groups=[([],[]) for _ in range(4)]
 counts=[0]*4
 for prim in prims:
  pos=read_acc(j,buf,prim["attributes"]["POSITION"])
  nor=read_acc(j,buf,prim["attributes"]["NORMAL"])
  inds=[x[0] for x in read_acc(j,buf,prim["indices"])]
  matname=j["materials"][prim["material"]].get("name","")
  for k in range(0,len(inds),3):
   tri=inds[k:k+3]
   ny=sum(nor[i][1] for i in tri)/3
   # Paint snow on upward-facing foliage surfaces; leave undersides teal.
   if "trunk" in matname: m=0
   elif ny>=threshold: m=2 if ny<.73 else 3
   else: m=1
   for i in tri:
    x,y,zp=pos[i]; groups[m][0].append(((x-cx)/h,(y-ymin)/h,(zp-cz)/h)); groups[m][1].append(nor[i])
   counts[m]+=1
 out={"asset":{"version":"2.0","generator":"MonsterDone winter adaptation","copyright":"Original geometry by hooray4brains; winter adaptation for MonsterDone."},"scene":0,"scenes":[{"nodes":[0]}],"nodes":[{"mesh":0,"name":name}],"meshes":[{"name":name,"primitives":[]}],"materials":[material("bark","#76584d"),material("winter_foliage",blue),material("frost","#bfdce5"),material("snow","#f1f7fd")],"buffers":[{}],"bufferViews":[],"accessors":[]}
 blob=bytearray()
 def put(vals,pos=False):
  start=len(blob); data=b"".join(struct.pack("<3f",*v) for v in vals); blob.extend(data)
  vi=len(out["bufferViews"]); out["bufferViews"].append({"buffer":0,"byteOffset":start,"byteLength":len(data),"target":34962})
  a={"bufferView":vi,"componentType":5126,"count":len(vals),"type":"VEC3"}
  if pos: a.update(min=[min(v[k] for v in vals) for k in range(3)],max=[max(v[k] for v in vals) for k in range(3)])
  i=len(out["accessors"]); out["accessors"].append(a); return i
 for m,(vs,ns) in enumerate(groups):
  if not vs: continue
  out["meshes"][0]["primitives"].append({"attributes":{"POSITION":put(vs,True),"NORMAL":put(ns)},"material":m,"mode":4})
 out["buffers"][0]["byteLength"]=len(blob)
 js=json.dumps(out,separators=(",",":")).encode(); js+=b" "*(-len(js)%4)
 glb=struct.pack("<III",0x46546c67,2,12+8+len(js)+8+len(blob))+struct.pack("<II",len(js),0x4e4f534a)+js+struct.pack("<II",len(blob),0x004e4942)+blob
 (OUT/(name+".glb")).write_bytes(glb)
 print(name,"triangles",sum(counts),"by material",counts)
with zipfile.ZipFile(ZIP) as z:
 for spec in MODELS: write_model(z,*spec)