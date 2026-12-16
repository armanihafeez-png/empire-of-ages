"""Validate optional self-contained model and create a CI-only import fixture."""
import json, struct, pathlib, base64
ROOT=pathlib.Path(__file__).resolve().parents[1]
ASSET=ROOT/"first_contact/models/vanguard_mk1.glb"
FIXTURE=ROOT/"tests/fixture.glb"
def write_glb(path,doc,blob):
    raw=json.dumps(doc,separators=(",",":")).encode()
    raw+=b" "*((-len(raw))%4)
    blob+=b"\0"*((-len(blob))%4)
    data=struct.pack("<II",len(raw),0x4E4F534A)+raw+struct.pack("<II",len(blob),0x004E4942)+blob
    path.write_bytes(struct.pack("<III",0x46546C67,2,12+len(data))+data)
def fixture():
    # A cube used only to prove GLB loading and bounds normalization.
    points=[(-1,0,-1),(1,0,-1),(1,2,-1),(-1,2,-1),(-1,0,1),(1,0,1),(1,2,1),(-1,2,1)]
    indices=[0,2,1,0,3,2,4,5,6,4,6,7,0,4,7,0,7,3,1,2,6,1,6,5,0,1,5,0,5,4,3,7,6,3,6,2]
    blob=b"".join(struct.pack("<fff",*p) for p in points)+struct.pack("<36H",*indices)
    doc={"asset":{"version":"2.0"},"scene":0,"scenes":[{"nodes":[0]}],"nodes":[{"mesh":0}],
         "meshes":[{"primitives":[{"attributes":{"POSITION":0},"indices":1}]}],
         "buffers":[{"byteLength":len(blob)}],"bufferViews":[{"buffer":0,"byteOffset":0,"byteLength":96,"target":34962},{"buffer":0,"byteOffset":96,"byteLength":72,"target":34963}],
         "accessors":[{"bufferView":0,"componentType":5126,"count":8,"type":"VEC3","min":[-1,0,-1],"max":[1,2,1]},{"bufferView":1,"componentType":5123,"count":36,"type":"SCALAR"}]}
    write_glb(FIXTURE,doc,blob)
def check():
    if not ASSET.exists():
        print("VANGUARD_MISSING: import fixture only; real art not validated.")
        return
    data=ASSET.read_bytes()
    assert len(data)>=20, "Truncated GLB"
    magic,version,length=struct.unpack_from("<III",data)
    assert magic==0x46546C67 and version==2 and length==len(data),"Invalid GLB header"
    size,kind=struct.unpack_from("<II",data,12)
    assert kind==0x4E4F534A,"Missing JSON chunk"
    doc=json.loads(data[20:20+size])
    assert not any(b.get("uri") for b in doc.get("buffers",[])),"External buffer not allowed"
    assert doc.get("images") and all("bufferView" in i for i in doc["images"]),"Textures must be embedded"
    assert doc.get("textures") and doc.get("materials"),"Model must have textured materials"
    assert any(m.get("pbrMetallicRoughness",{}).get("baseColorTexture") for m in doc["materials"]),"Missing PBR base color texture"
    total=0
    for mesh in doc.get("meshes",[]):
        for primitive in mesh.get("primitives",[]):
            assert primitive.get("mode",4)==4,"Use triangle primitives"
            idx=primitive.get("indices",primitive["attributes"]["POSITION"])
            total+=doc["accessors"][idx]["count"]//3
    assert total>0,"Empty model"
    assert total<=60000,f"Triangle budget exceeded: {total}"
    assert len(data)<=15*1024*1024,"GLB exceeds 15 MB"
    print(f"VANGUARD_GLTF_VALID: {total} triangles, {len(data)/1024**2:.2f} MB, {len(doc.get('animations',[]))} animations")
    if not doc.get("skins"): print("WARNING: no skin/rig; visual test only")
fixture()
check()
