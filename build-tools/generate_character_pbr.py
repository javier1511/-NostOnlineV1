"""Original, rig-aware PBR companion maps for the existing NostOnline avatars.

Reads only project-owned GLB geometry, skin weights and albedo pixels. No new
external references, material asset downloads, identity or geometry changes.
The produced maps are material-role estimates, not reconstructed geometry or
claimed artist-authored scans. Each avatar retains its original albedo.
"""
from __future__ import annotations
import hashlib
import io
import json
import math
from pathlib import Path
import struct
import sys

try:
    import numpy as np
except ImportError:
    sys.path.append("C:/Program Files/Blender Foundation/Blender 5.3/5.3/python/Lib/site-packages")
    import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT=Path(__file__).resolve().parent.parent
DEST=ROOT/"assets/art/astral-sanctuary-v2/character-materials"
REVIEW=ROOT/"design/animation-lab/isometric-pilot/character-pbr-v2"
SIZE=1024
MODELS={
    "monk":ROOT/"assets/characters/eclipse-monk/locomotion/monk_mobility_digits_v2.glb",
    **{n:ROOT/f"assets/demo-almas/class_models/{n}.glb" for n in ("impulso","espectro","arcanista","centinela")}
}

def smooth(a,b,x):
    q=np.clip((x-a)/(b-a),0,1)
    return q*q*(3-2*q)

def read_glb(path):
    data=path.read_bytes()
    json_len,typ=struct.unpack_from("<II",data,12)
    assert typ==0x4E4F534A
    gltf=json.loads(data[20:20+json_len])
    b=20+json_len
    byte_len,typ=struct.unpack_from("<II",data,b)
    assert typ==0x004E4942
    return gltf,memoryview(data)[b+8:b+8+byte_len]

def accessor(g,buf,index):
    a=g["accessors"][index];v=g["bufferViews"][a["bufferView"]]
    dtype=np.dtype({5126:"<f4",5125:"<u4",5123:"<u2",5121:"u1",5122:"<i2",5120:"i1"}[a["componentType"]])
    n={"SCALAR":1,"VEC2":2,"VEC3":3,"VEC4":4,"MAT4":16}[a["type"]]
    start=v.get("byteOffset",0)+a.get("byteOffset",0)
    stride=v.get("byteStride",dtype.itemsize*n)
    result=np.ndarray((a["count"],n),dtype=dtype,buffer=buf,offset=start,strides=(stride,dtype.itemsize)).copy()
    if a.get("normalized",False) and dtype.kind in ("i","u"):
        result=np.maximum(result.astype(np.float32)/np.iinfo(dtype).max,-1)
    return result

def atlas_from_glb(g,buf):
    tex=g["materials"][0]["pbrMetallicRoughness"]["baseColorTexture"]["index"]
    src=g["textures"][tex]["source"]
    v=g["bufferViews"][g["images"][src]["bufferView"]]
    start=v.get("byteOffset",0)
    return Image.open(io.BytesIO(buf[start:start+v["byteLength"]])).convert("RGB")

def anatomy_atlas(name,g,buf,n):
    primitive=g["meshes"][0]["primitives"][0]
    attrs=primitive["attributes"]
    uv=accessor(g,buf,attrs["TEXCOORD_0"])
    pos=accessor(g,buf,attrs["POSITION"])
    joints=accessor(g,buf,attrs["JOINTS_0"]).astype(np.int32)
    weights=accessor(g,buf,attrs["WEIGHTS_0"]).astype(np.float32)
    weights/=np.maximum(weights.sum(axis=1,keepdims=True),1e-7)
    bone_names=[g["nodes"][i]["name"].lower() for i in g["skins"][0]["joints"]]
    def group(pred):
        b=np.array([float(pred(x)) for x in bone_names],np.float32)
        return (b[joints]*weights).sum(axis=1)
    head=group(lambda s:"head" in s or "neck" in s)
    hand=group(lambda s:"hand" in s)
    arms=group(lambda s:"arm" in s or "shoulder" in s)
    feet=group(lambda s:"foot" in s or "toe" in s)
    calves=group(lambda s: s.endswith("leg") and "up" not in s)
    torso=group(lambda s:"spine" in s or "hips" in s)
    front_vertices=pos[head>.55]
    y_low,y_high=np.percentile(front_vertices[:,1],[14,87]) if len(front_vertices)>5 else (1.3,1.7)
    z_mid=float(np.median(front_vertices[:,2])) if len(front_vertices)>5 else 0
    front=smooth(z_mid-.04,z_mid+.09,pos[:,2])
    face_height=1-smooth(y_low+(y_high-y_low)*.67,y_high,pos[:,1])
    head_skin=head*(.28+.72*front)*(.40+.60*face_height)
    skin_geo=np.maximum(head_skin,hand)
    skin_geo=np.clip(np.maximum(skin_geo,arms*(.64 if name=="monk" else .12)),0,1)
    boot=np.clip(feet+.38*calves,0,1)
    armor=np.clip(arms+torso+.75*calves+.82*feet,0,1)
    channels=np.stack((skin_geo,head,boot,armor),axis=1)
    tris=accessor(g,buf,primitive["indices"]).reshape(-1,3).astype(np.int32)
    xy=np.clip(uv*n,0,n-0.001)
    img=Image.new("RGBA",(n,n),(0,0,0,0));context=ImageDraw.Draw(img)
    occupied=Image.new("L",(n,n),0);occ=ImageDraw.Draw(occupied)
    for tri in tris:
        coords=[tuple(map(float,xy[v])) for v in tri]
        c=tuple(np.rint(np.clip(channels[tri].mean(axis=0),0,1)*255).astype(int))
        context.polygon(coords,fill=c)
        occ.polygon(coords,fill=255)
    # Small guard band on atlas islands prevents material-ID bleeding at mip
    # edges. Color criteria still gate the material assignments.
    expanded=[]
    for c in img.split():
        expanded.append(np.array(c.filter(ImageFilter.MaxFilter(5)).filter(ImageFilter.GaussianBlur(1.0)),dtype=np.float32)/255)
    return np.stack(expanded,axis=-1),np.array(occupied,dtype=np.float32)/255,len(tris)

def classify(name,albedo,anatomy,occupancy):
    px=np.array(albedo,dtype=np.float32)/255
    r,g,b=px[...,0],px[...,1],px[...,2]
    value=px.max(axis=2); minimum=px.min(axis=2); chroma=value-minimum
    skin_geo,head,boot,armor=np.moveaxis(anatomy,2,0)
    warm_skin=smooth(.011,.083,r-g)*smooth(.002,.052,g-b)*smooth(.27,.45,b)*smooth(.42,.65,r)
    # A softer neutral tone still covers pale skin in the ghostly class.
    pale_skin=smooth(.40,.66,value)*smooth(-.03,.035,r-b)*(1-smooth(.23,.39,chroma))
    skin_geo=np.maximum(skin_geo,.62*armor if name=="monk" else 0)
    skin=np.maximum(warm_skin,pale_skin*.75)*skin_geo
    if name=="monk":
        # Bare chest/arms of the base atlas may have spine or shoulder
        # weights rather than hand/head weights. Saturated orange is sash.
        skin=np.maximum(skin,warm_skin*.83*(1-boot))
    skin=np.clip(skin,0,.98)
    gold=smooth(.025,.10,g-b)*smooth(.065,.19,r-b)*smooth(.37,.62,value)
    orange=smooth(.18,.36,r-g)
    gold*=1-.73*skin
    gold*=1-.52*head*skin
    if name=="monk":metal=gold*(.31+.35*(1-orange))
    elif name=="centinela":
        # Dark neutral plated regions on this one authored armored model.
        # Gold filigree remains conducting; pale fabric cape stays matte.
        dark_neutral=(1-smooth(.095,.21,chroma))*smooth(.12,.27,value)*(1-smooth(.56,.79,value))
        metal=np.maximum(gold*.78,dark_neutral*armor*.78)
    elif name=="espectro":
        metal=gold*.53
    else:metal=gold*.80
    metal=np.clip(metal*(1-skin),0,.94)
    dark=1-smooth(.25,.48,value)
    warm_brown=smooth(.015,.073,r-b)*smooth(.006,.046,g-b)*(1-smooth(.20,.40,chroma))
    leather=np.clip(np.maximum(boot*.75,dark*warm_brown*.48)*(1-skin)*(1-metal),0,.92)
    # Hair and uncovered neutral details retain the residual dielectric role.
    hair=np.clip(head*(1-skin)*(1-metal)*(1-leather)*.78,0,1)
    cloth=np.maximum(0,1-skin-metal-leather-hair)
    # Strip conflicting weights; the residual remains a non-metal material.
    total=np.maximum(skin+metal+cloth+leather+hair,1)
    skin,metal,cloth,leather,hair=[v/total for v in (skin,metal,cloth,leather,hair)]
    role=np.stack((skin,cloth,metal),axis=-1)
    lum=.2126*r+.7152*g+.0722*b
    l8=Image.fromarray(np.rint(lum*255).astype(np.uint8))
    blur=np.array(l8.filter(ImageFilter.GaussianBlur(2.1)),dtype=np.float32)/255
    hp=np.clip(lum-blur,-.09,.09)
    interior=np.array(Image.fromarray(np.rint(occupancy*255).astype(np.uint8)).filter(ImageFilter.MinFilter(3)),dtype=np.float32)/255
    # No broad painted shadows are transformed into geometry; only tiny
    # local ornament/fibre texture accents survive high-pass and amplitude cap.
    rng=np.random.default_rng(67711+list(MODELS).index(name)*3253)
    grain=rng.standard_normal(lum.shape,dtype=np.float32)
    n=lum.shape[0]
    yy,xx=np.mgrid[0:n,0:n].astype(np.float32)/n
    warp=.25*np.sin(math.tau*(xx*3.7+yy*2.3))
    weave=np.sin(math.tau*(xx*116+warp))*np.sin(math.tau*(yy*121-warp))
    micro=(cloth*.062*weave+leather*.023*grain+metal*.019*grain+skin*.005*grain)
    micro+=(metal*.55+cloth*.27+leather*.34)*hp
    micro*=interior*(1.35 if name=="monk" else 2.75)
    dx=(np.roll(micro,-1,axis=1)-np.roll(micro,1,axis=1))*.5
    dy=(np.roll(micro,-1,axis=0)-np.roll(micro,1,axis=0))*.5
    norm=np.sqrt(1+dx*dx+dy*dy)
    normal=np.stack((-dx/norm,dy/norm,1/norm),axis=-1)
    residual=np.clip(1-skin-cloth-metal-leather,0,1)
    rough=np.clip(skin*(.57+.05*dark)+cloth*(.83+.035*dark)+metal*(.38+.11*dark)+leather*(.61+.07*dark)+residual*.64, .34,.95)
    metallic=np.clip(metal*(.78-.11*dark),0,.85)
    ao=np.clip(1-.055*smooth(.015,.085,-hp)*interior, .91,1)
    orm=np.stack((ao,rough,metallic),axis=-1)
    return role,orm,normal,{"skin_mean":float(skin.mean()),"textile_mean":float(cloth.mean()),"metal_role_mean":float(metal.mean()),"leather_mean":float(leather.mean()),"roughness_mean":float(rough.mean()),"metallic_mean":float(metallic.mean()),"covered_uv":float(occupancy.mean()),"detail_normal_tilt_p95":float(np.percentile(np.degrees(np.arccos(np.clip(normal[...,2],-1,1))),95))}

def save_rgb(name,array):
    data=np.rint(np.clip(array,0,1)*255).astype(np.uint8)
    path=DEST/name
    Image.fromarray(data).save(path,compress_level=7)
    assert np.array_equal(np.array(Image.open(path)),data)
    return {"file":name,"bytes":path.stat().st_size,"sha256":hashlib.sha256(path.read_bytes()).hexdigest(),
            "range":[float(data.min()),float(data.max())]}

def main():
    DEST.mkdir(parents=True,exist_ok=True)
    REVIEW.mkdir(parents=True,exist_ok=True)
    report={}
    contact=Image.new("RGB",(1510,1790),"#1b2736")
    draw=ImageDraw.Draw(contact)
    font=ImageFont.truetype("C:/Windows/Fonts/segoeui.ttf",23)
    bold=ImageFont.truetype("C:/Windows/Fonts/segoeuib.ttf",33)
    draw.text((30,18),"Materiales PBR por personaje · mapas originales de roles",font=bold,fill="#f6e7cc")
    draw.text((32,62),"Roles R = piel · G = tela · B = metal  |  ORM  |  normal de detalle",font=font,fill="#bacbd3")
    for i,(name,path) in enumerate(MODELS.items()):
        g,buf=read_glb(path)
        original=atlas_from_glb(g,buf)
        albedo=original.resize((SIZE,SIZE),Image.Resampling.LANCZOS)
        region,occupancy,triangles=anatomy_atlas(name,g,buf,SIZE)
        roles,orm,normal,stats=classify(name,albedo,region,occupancy)
        files={"roles":save_rgb(name+"_roles.png",roles),"orm":save_rgb(name+"_orm.png",orm),"detail_normal":save_rgb(name+"_detail_normal.png",normal*.5+.5)}
        decoded=np.array(Image.open(DEST/files["detail_normal"]["file"]),dtype=np.float32)*2/255-1
        err=float(np.max(np.abs(np.linalg.norm(decoded,axis=-1)-1)))
        assert err<.012 and float(decoded[...,2].min())>0
        report[name]={"source":str(path.relative_to(ROOT)),"source_sha256":hashlib.sha256(path.read_bytes()).hexdigest(),"source_size":original.size,"triangles":triangles,**stats,"normal_unit_error":err,"files":files}
        print(name,stats,flush=True)
        y=107+i*333
        draw.text((34,y),name.upper(),font=font,fill="#efdbb4")
        for j,img in enumerate([albedo,Image.fromarray(np.rint(roles*255).astype(np.uint8)),Image.fromarray(np.rint(orm*255).astype(np.uint8)),Image.fromarray(np.rint((normal*.5+.5)*255).astype(np.uint8))]):
            contact.paste(img.resize((300,300),Image.Resampling.LANCZOS),(35+j*368,y+30))
    contact.save(REVIEW/"pbr-mapas-por-avatar.jpg",quality=95)
    (REVIEW/"generated-material-qa.json").write_text(json.dumps(report,indent=2,ensure_ascii=False),encoding="utf8")
    print("15 original role/ORM/detail-normal maps, verified.")

if __name__=="__main__":
    main()
