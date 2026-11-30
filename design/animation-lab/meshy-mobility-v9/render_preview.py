"""Assemble native gameplay frames; no synthetic animation or VFX is generated."""
import json
import subprocess
from pathlib import Path

import imageio_ffmpeg
from PIL import Image, ImageDraw, ImageFont

FOLDER = Path(__file__).resolve().parent
DATA = json.loads((FOLDER / 'gameplay-forward_plus.json').read_text(encoding='utf-8'))
RECORDS = DATA['video_frames']
assert RECORDS, 'No native recording available'
FPS = 20
LABELS = {'Idle': 'Reposo', 'style/walk': 'Caminar', 'style/normal': 'Correr',
          'style/fast_run': 'RunFast', 'style/sprint': 'Sprint terrestre',
          'style/glide': 'Planear', 'style/boost': 'Sprint aéreo',
          'style/step_start': 'Arranque'}


def name(state):
    if state.startswith('style/brake_'): return 'Detenerse'
    if state.startswith('style/takeoff'): return 'Despegue'
    if state.startswith('style/land'): return 'Aterrizaje'
    if state.startswith('style/boost_'): return 'Transición aérea'
    return LABELS.get(state, state.removeprefix('style/'))


def read(rec):
    return Image.open(FOLDER / 'frames' / f"frame-{rec['index']:04d}.png").convert('RGB')


font = ImageFont.truetype('C:/Windows/Fonts/segoeui.ttf', 21)
video_path = FOLDER / 'NostOnline-movilidad-v9.mp4'
with subprocess.Popen([imageio_ffmpeg.get_ffmpeg_exe(), '-hide_banner', '-loglevel', 'error', '-y', '-f', 'rawvideo', '-pixel_format', 'rgb24', '-video_size', '960x580', '-framerate', str(FPS), '-i', '-', '-c:v', 'libx264', '-preset', 'fast', '-crf', '20', '-pix_fmt', 'yuv420p', '-movflags', '+faststart', str(video_path)], stdin=subprocess.PIPE) as encoder:
    for rec in RECORDS:
        frame = Image.new('RGB', (960, 580), '#0c1720')
        frame.paste(read(rec), (0, 0))
        ImageDraw.Draw(frame).text((13, 545), f"{name(rec['state'])}  |  {rec['speed']:.1f} m/s", fill='#ecf7ff', font=font)
        encoder.stdin.write(frame.tobytes())
    encoder.stdin.close()
    assert encoder.wait() == 0

# Sample temporal progression rather than cherry-picking a single pose.
names = ['style/walk','style/normal','style/fast_run','style/sprint','style/brake_','style/glide','style/boost']
for offset in (0, 4):
    group = names[offset:offset+4]
    sheet = Image.new('RGB', (1280, len(group)*270), '#0c1720')
    draw = ImageDraw.Draw(sheet)
    for row, state in enumerate(group):
        records = [r for r in RECORDS if (r['state'].startswith(state) if state.endswith('_') else r['state'] == state)]
        assert records, state
        picks = [records[round((len(records)-1)*fraction)] for fraction in (.12,.37,.62,.87)]
        draw.text((10,row*270+4), name(state), font=font, fill='#dbeaff')
        for col, rec in enumerate(picks):
            frame = read(rec)
            # Center detail: game camera follows hero at near viewport center.
            crop = frame.crop((235,105,725,435)).resize((320,216), Image.Resampling.LANCZOS)
            sheet.paste(crop,(col*320,row*270+31))
            draw.text((col*320+6,row*270+246), f"t={rec['index']/FPS:.2f}s", font=font, fill='#dbeaff')
    sheet.save(FOLDER / f'secuencia-{offset//4+1}.jpg',quality=91,optimize=True)

print(f'Native video: {video_path.name}, {len(RECORDS)/FPS:.1f}s at {FPS}fps; {len(RECORDS)} rendered frames')
