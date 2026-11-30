"""Generate original periodic PBR materials for NostOnline.

No photographic input, downloaded atlas, external texture, or image-generation
service is used. Periodic band-limited random fields and toroidally wrapped
micro-scratches create the material in a reproducible way.

Usage (from repository): python build-tools/generate_astral_materials.py
Requires Pillow and NumPy. If NumPy isn't installed in the system Python,
the existing Blender 5.3 Windows NumPy package is used (matching Python 3.13).
"""
from __future__ import annotations

import argparse
import hashlib
import json
import math
from pathlib import Path
import sys

try:
    import numpy as np
except ImportError:
    blender_numpy = Path("C:/Program Files/Blender Foundation/Blender 5.3/5.3/python/Lib/site-packages")
    if not blender_numpy.exists():
        raise
    sys.path.append(str(blender_numpy))
    import numpy as np

from PIL import Image, ImageDraw, ImageFont, PngImagePlugin

REPO = Path(__file__).resolve().parent.parent
ASSETS = REPO / "assets/art/astral-sanctuary-v2/materials"
REVIEW = REPO / "design/animation-lab/isometric-pilot/astral-materials-v2"


def smoother(a: float, b: float, x: np.ndarray) -> np.ndarray:
    z = np.clip((x-a)/(b-a), 0, 1)
    return z*z*(3-2*z)


def band(rng: np.random.Generator, n: int, low: float, high: float,
         stretch: float = 1.0, angle: float = 0.0) -> np.ndarray:
    """Noise on an exact square torus, with elliptical spectral filtering.

    low/high are cycles per tile, not frequency in absolute pixels. Rotation
    of the frequency-domain filter gives organic elongation without breaking
    periodicity (rotating a final image would break the seams).
    """
    y = np.fft.fftfreq(n, d=1/n).astype(np.float32)[:, None]
    x = np.fft.rfftfreq(n, d=1/n).astype(np.float32)[None, :]
    rad = math.radians(angle)
    u = (x*math.cos(rad) + y*math.sin(rad))*stretch
    v = -x*math.sin(rad) + y*math.cos(rad)
    f2 = u*u+v*v
    filt = np.exp(-0.5*f2/(high*high))*(1-np.exp(-0.5*f2/(low*low)))
    field = np.fft.irfft2(np.fft.rfft2(rng.standard_normal((n, n), dtype=np.float32))*filt, s=(n, n), axes=(0,1))
    field = field.astype(np.float32)
    field -= field.mean()
    field /= max(float(field.std()), 1e-8)
    return field


def rgb_mix(a, b, t):
    a = np.asarray(a, dtype=np.float32)
    b = np.asarray(b, dtype=np.float32)
    return a + (b-a)*t[..., None]


def rgb_add(base, field, amount):
    return base + field[..., None]*np.asarray(amount, dtype=np.float32)


def scratches(rng: np.random.Generator, n: int) -> np.ndarray:
    """Sparse rounded micro-scratches, all with true wrap-around coordinates."""
    result = np.zeros((n, n), np.float32)
    for _ in range(102):
        center_x, center_y = rng.integers(0, n, 2)
        length = rng.uniform(0.012, 0.083)*n
        width = rng.uniform(0.00040, 0.0014)*n
        angle = rng.normal(0.17, 0.58)
        cx, sx = math.cos(angle), math.sin(angle)
        half = int(length*0.5+width*4+3)
        offsets = np.arange(-half, half+1, dtype=np.float32)
        yy, xx = offsets[:, None], offsets[None, :]
        along = xx*cx+yy*sx
        across = -xx*sx+yy*cx
        curve = rng.uniform(-0.075, 0.075)*length*(along/(length*0.5))**2
        weight = np.exp(-0.5*((across-curve)/width)**2)
        weight *= 1-smoother(length*0.36, length*0.51, np.abs(along))
        weight *= rng.uniform(.35, 1.0)
        ys = (int(center_y)+offsets.astype(np.int64)) % n
        xs = (int(center_x)+offsets.astype(np.int64)) % n
        indices = np.ix_(ys, xs)
        result[indices] = np.maximum(result[indices], weight)
    return result


def slate(n: int) -> dict:
    rng = np.random.default_rng(529731)
    macro = band(rng, n, .60, 4.30)
    lamina = band(rng, n, 2.4, 19.0, 4.35, -22)
    ribbons = band(rng, n, 15.0, 58.0, 6.0, -16)
    grain = band(rng, n, 26, 125, 1.35, -25)
    micro = band(rng, n, 115, 390)
    pit_field = grain*.55+micro*.55
    pits = smoother(1.25, 2.65, -pit_field)
    # Irregular low-contrast silvered lamination, not a drawn marble pattern.
    veins = np.exp(-((lamina+.20*macro+.10*ribbons)/.115)**2)
    veins *= smoother(-.7, 1.15, macro+.28*ribbons)*.65
    coloration = .61*macro+.29*lamina+.13*ribbons+.11*grain
    shade = .5+.5*np.tanh(coloration*.83)
    color = rgb_mix([59, 74, 80], [109, 123, 126], shade)
    color = rgb_add(color, grain, [1.8, 2.1, 2.2])
    color = rgb_add(color, micro, [.52, .60, .61])
    color = rgb_add(color, ribbons, [1.0, .9, .6])
    color = rgb_mix(color, [132, 137, 134], veins*.28)
    color = rgb_mix(color, [48, 60, 63], pits*.20)
    color = np.clip(color, 0, 255)

    # True height in millimetres. The stone's walkable bevels remain a
    # separate world-geometry effect in Godot, not a baked joint atlas here.
    height_mm = (.45*macro+.52*lamina+.15*ribbons+.11*grain+
                 .030*micro-.24*pits+.13*veins).astype(np.float32)
    rough = np.clip(.845+.035*np.tanh(macro)+.028*np.tanh(lamina)+.018*np.tanh(grain)+.075*pits-.075*veins, .68, .98)
    ao = np.clip(1-.075*pits-.022*smoother(.45, 1.8, -grain), .85, 1)
    return {"albedo":color, "roughness":rough, "metallic":np.zeros_like(rough), "ao":ao,
            "height_mm":height_mm, "tile_metres":1.25, "seed":529731,
            "description":"Muted cleaved sanctuary slate; no baked grout, lighting, shadow or slab boundary."}


def ancient_metal(n: int) -> dict:
    rng = np.random.default_rng(839217)
    macro = band(rng, n, .68, 5.20)
    oxidation = band(rng, n, 2.8, 19.0, 1.22, 40)
    corrosion = band(rng, n, 11.0, 70.0, 1.22, -18)
    casting = band(rng, n, 28, 145)
    brushing = band(rng, n, 26, 150, 7.0, 14)
    micro = band(rng, n, 130, 430)
    abrasion = scratches(rng, n)
    # A contiguous oxidation field is interrupted by small worn pores.
    # It does not draw a repeating grid or force patina onto UV edges.
    patina_field = .58*macro+.79*oxidation+.20*corrosion
    patina = smoother(.40, 1.03, patina_field)
    patina = np.clip(patina*(.88+.12*smoother(-.8, .8, casting)), 0, 1)
    tarnish = smoother(.20, 1.56, corrosion*.65+macro*.40)*(1-patina)
    pits = smoother(1.48, 2.55, -(casting*.68+micro*.45))
    base_color = rgb_mix([125, 87, 47], [190, 152, 88], .5+.5*np.tanh(macro*.62+.25*corrosion))
    base_color = rgb_add(base_color, brushing, [1.25, 1.1, .85])
    base_color = rgb_add(base_color, casting, [1.75, 1.2, .78])
    base_color = rgb_add(base_color, micro, [.8, .65, .5])
    base_color = rgb_mix(base_color, [105, 77, 43], .36*tarnish)
    oxide_color = rgb_mix([43, 75, 68], [93, 123, 103], .5+.5*np.tanh(oxidation*.43+.56*corrosion+.20*casting))
    color = rgb_mix(base_color, oxide_color, patina)
    color = rgb_mix(color, [85, 65, 41], pits*.19*(1-patina))
    color = rgb_mix(color, [188, 150, 88], abrasion*.26*(1-patina*.75))
    color = np.clip(color, 0, 255)
    height_mm = (.14*macro+.10*corrosion+.052*casting+.019*brushing+.012*micro
                 +.095*patina-.12*pits-.040*abrasion).astype(np.float32)
    rough_base = .47+.064*np.tanh(corrosion)+.026*np.tanh(casting)+.06*tarnish-.07*abrasion
    rough_oxide = .81+.05*np.tanh(casting)+.055*pits
    rough = np.clip(rough_base*(1-patina)+rough_oxide*patina+.035*pits, .32, .97)
    # The exposed alloy is conducting; corrosion/verdigris is dielectric.
    metallic = np.clip((.96-.12*tarnish)*(1-patina)+.035*patina-.025*pits, 0, 1)
    ao = np.clip(1-.10*pits-.028*smoother(.25, 1.8, -corrosion)*patina, .84, 1)
    return {"albedo":color, "roughness":rough, "metallic":metallic, "ao":ao,
            "height_mm":height_mm, "tile_metres":.75, "seed":839217,
            "patina_coverage_gt_half":float(np.mean(patina>.5)),
            "description":"Cast antique bronze with quiet brushed wear, warm exposed alloy, muted teal oxide, and dielectric verdigris."}


def normal_map(height_mm: np.ndarray, tile_metres: float):
    n = height_mm.shape[0]
    # Central differences are periodic and based on actual metre/texel scale.
    # OpenGL tangent convention: +X points toward increasing U, +Y up in the
    # image/UV. Image rows increase down, so the row derivative changes sign.
    h = height_mm*.001
    dhdu = (np.roll(h, -1, axis=1)-np.roll(h, 1, axis=1))*(.5*n/tile_metres)
    dhdrow = (np.roll(h, -1, axis=0)-np.roll(h, 1, axis=0))*(.5*n/tile_metres)
    norm = np.sqrt(1+dhdu*dhdu+dhdrow*dhdrow)
    result = np.stack((-dhdu/norm, dhdrow/norm, 1/norm), axis=-1)
    tilt = np.degrees(np.arccos(np.clip(result[..., 2], -1, 1)))
    return result, {"mean_tilt_deg":float(tilt.mean()),"p95_tilt_deg":float(np.percentile(tilt,95)),
                    "max_tilt_deg":float(tilt.max()),"convention":"OpenGL tangent +Y, no color-space transform"}


def u8(a):
    return np.rint(np.clip(a, 0, 1)*255).astype(np.uint8)


def seam_check(a: np.ndarray) -> dict:
    if a.ndim == 2:
        a = a[..., None]
    n = a.shape[0]
    out = {}
    for name, axis in (("x",1),("y",0)):
        oriented = a if axis==1 else a.transpose(1,0,2)
        edge = np.abs(oriented[:, 0].astype(np.float32)-oriented[:, -1].astype(np.float32))
        interior = np.abs(oriented[::12,1:].astype(np.float32)-oriented[::12,:-1].astype(np.float32))
        edge_mean, internal_mean = float(edge.mean()), float(interior.mean())
        ratio = edge_mean/internal_mean if internal_mean>1e-8 else (0.0 if edge_mean<1e-8 else float("inf"))
        edge95, inner95 = float(np.percentile(edge,95)), float(np.percentile(interior,95))
        threshold = max(2.5*inner95, 2.0 if a.dtype==np.uint8 else 75.0)
        good = bool(ratio<=2.5 and edge95<=threshold)
        out[name] = {"wrap_adjacent_mean":edge_mean,"interior_adjacent_mean":internal_mean,
                     "ratio":ratio,"wrap_p95":edge95,"interior_p95":inner95,"pass":good}
        if not good:
            raise RuntimeError(f"Seam discontinuity detected: {name} {out[name]}")
    return out


def save_map(prefix: str, name: str, a: np.ndarray, dest: Path):
    path = dest / f"{prefix}_{name}.png"
    img = Image.fromarray(a)
    if name == "albedo":
        png = PngImagePlugin.PngInfo()
        png.add(b"sRGB", b"\x00")
        img.save(path, pnginfo=png, compress_level=6)
    else:
        img.save(path, compress_level=6)
    reread = np.array(Image.open(path))
    assert reread.shape==a.shape and np.array_equal(reread,a)
    return {"file":path.name,"mode":img.mode,"size":[img.width,img.height],"bytes":path.stat().st_size,
            "sha256": hashlib.sha256(path.read_bytes()).hexdigest(),"min":float(a.min()),"max":float(a.max()),
            "mean":float(a.mean()),"seam":seam_check(a)}


def export(prefix: str, material: dict, dest: Path, n: int) -> dict:
    normal, normal_info = normal_map(material["height_mm"], material["tile_metres"])
    normals_rgb = u8(normal*.5+.5)
    decoded = normals_rgb.astype(np.float32)*2/255-1
    normal_length_error = np.abs(np.linalg.norm(decoded,axis=2)-1)
    normal_info.update({"encoded_mean_unit_error":float(normal_length_error.mean()),"encoded_max_unit_error":float(normal_length_error.max())})
    assert normal_info["encoded_max_unit_error"]<.012 and float(decoded[...,2].min())>0
    hmin, hmax = float(material["height_mm"].min()), float(material["height_mm"].max())
    height_u16 = np.rint((material["height_mm"]-hmin)/max(hmax-hmin,1e-9)*65535).astype(np.uint16)
    maps = {
        "albedo":np.rint(material["albedo"]).astype(np.uint8),
        "normal":normals_rgb,
        "roughness":u8(material["roughness"]),
        "ao":u8(material["ao"]),
        "metallic":u8(material["metallic"]),
        "orm":u8(np.stack((material["ao"],material["roughness"],material["metallic"]),axis=-1)),
        "height16":height_u16,
    }
    del normal, decoded, normal_length_error
    file_info = {name:save_map(prefix, name, a, dest) for name,a in maps.items()}
    return {**{key:material[key] for key in material if key not in ["albedo","roughness","metallic","ao","height_mm"]},
            "resolution":n,"height_min_mm":hmin,"height_max_mm":hmax,
            "normal":normal_info,"maps":file_info}


def contact_sheet(dest: Path, review: Path):
    resolution = Image.open(dest/"slate_albedo.png").width
    font_path = Path("C:/Windows/Fonts/segoeui.ttf")
    bold_path = Path("C:/Windows/Fonts/segoeuib.ttf")
    def font(size, bold=False):
        try:
            return ImageFont.truetype(str(bold_path if bold else font_path), size)
        except OSError:
            return ImageFont.load_default(size=size)
    canvas = Image.new("RGB",(1800,1562),"#141c26")
    draw = ImageDraw.Draw(canvas)
    draw.text((40,23),"NostOnline | Materiales del santuario astral",font=font(43,True),fill="#f0e3c9")
    draw.text((43,83),f"Texturas PBR originales {resolution}² · mapas separados · detalle orgánico continuo",font=font(25),fill="#adc5cd")
    materials=(("slate","PIZARRA DEL SANTUARIO","1,25 m / tile"),("ancient_metal","BRONCE ANTIGUO","0,75 m / tile"))
    for row,(prefix,name,scale) in enumerate(materials):
        top=147+row*687
        draw.rounded_rectangle((35,top,1766,top+662),radius=13,fill="#263343")
        draw.text((52,top+12),f"{name}   |   {scale}",font=font(32,True),fill="#e9d6b1")
        base=Image.open(dest/f"{prefix}_albedo.png").convert("RGB")
        canvas.paste(base.resize((560,560),Image.Resampling.LANCZOS),(55,top+76))
        draw.text((60,top+49),"ALBEDO · color intrínseco",font=font(17,True),fill="#b4cbcf")
        for i,(name,label) in enumerate((("normal","NORMAL  +Y"),("roughness","RUGOSIDAD"),("metallic","METALICIDAD"),("ao","OCLUSIÓN"),("orm","ORM  (R/G/B)"),("height16","ALTURA (16 bits)"))):
            x=642+(i%3)*369
            y=top+76+(i//3)*294
            source=Image.open(dest/f"{prefix}_{name}.png")
            if name=="height16":
                source=Image.fromarray((np.array(source)/257).astype(np.uint8))
            canvas.paste(source.convert("RGB").resize((270,270),Image.Resampling.LANCZOS),(x,y))
            draw.text((x,y-26),label,font=font(17,True),fill="#b4cbcf")
    draw.text((43,1524),"Procedural, sin fotografías. Los mapas de datos no llevan gamma ni iluminación horneada.",font=font(16),fill="#adc5cd")
    canvas.save(review/"materiales-pbr.png")

    # A true 2x2 preview shows the wrap seams with no hidden cropping.
    repeats=Image.new("RGB",(1450,792),"#141c26");draw=ImageDraw.Draw(repeats)
    draw.text((30,22),"Continuidad de repetición 2×2",font=font(37,True),fill="#f0e3c9")
    for i,(prefix,label,_) in enumerate(materials):
        x=30+i*710;y=102
        tile=Image.open(dest/f"{prefix}_albedo.png").convert("RGB").resize((335,335),Image.Resampling.LANCZOS)
        for dy in range(2):
            for dx in range(2):repeats.paste(tile,(x+335*dx,y+335*dy))
        draw.text((x,y-27),label,font=font(19,True),fill="#b4cbcf")
    repeats.save(review/"repeticion-seamless.png")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--size", type=int, choices=(1024,2048), default=2048)
    parser.add_argument("--output", type=Path, default=ASSETS)
    parser.add_argument("--review-dir", type=Path, default=REVIEW)
    args = parser.parse_args()
    dest=args.output.resolve()
    review=args.review_dir.resolve()
    dest.mkdir(parents=True,exist_ok=True)
    review.mkdir(parents=True,exist_ok=True)
    report={}
    for prefix, maker in (("slate",slate),("ancient_metal",ancient_metal)):
        print("Generating",prefix,args.size,flush=True)
        data=maker(args.size)
        report[prefix]=export(prefix,data,dest,args.size)
        print(prefix,"maps validated; normal",report[prefix]["normal"],flush=True)
        del data
    manifest={"algorithm":"Periodic spectral fields + wrapped cast-wear scratches; original procedural data.",
              "size":args.size,"numpy":np.__version__,"color_space":"sRGB albedo; raw linear data maps; ORM = R AO / G roughness / B metallic",
              "seam_metric":"Neighbor differences across wrapped texels are compared to ordinary interior texel-neighbor differences. Periodic fields, not duplicated border pixels.",
              "materials":report}
    (review/"qa-materiales.json").write_text(json.dumps(manifest,indent=2,ensure_ascii=False),encoding="utf-8")
    contact_sheet(dest,review)
    print("All maps round-tripped, periodic seam statistics passed, contact sheets complete.",flush=True)


if __name__=="__main__":
    main()
