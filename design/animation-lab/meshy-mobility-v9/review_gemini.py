"""Audit actual native renders. API credential is supplied only in the process environment."""
import argparse
import base64
import hashlib
import json
import os
import urllib.error
import urllib.request
from io import BytesIO
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

FOLDER = Path(__file__).resolve().parent
LABELS = [
    ('01_caminar', 'Caminar — Stage Walk'), ('02_correr', 'Carrera — Run'),
    ('03_runfast', 'Aceleración — RunFast'), ('04_sprint', 'Sprint terrestre'),
    ('05_frenar', 'Detenerse después de correr'), ('06_planear', 'Planeo'),
    ('07_sprint_aereo', 'Sprint aéreo'),
]


def create_sheet(detail: bool):
    w, h = 640, 360
    result = Image.new('RGB', (w*2, (h+35)*4), '#101820')
    draw = ImageDraw.Draw(result)
    try:
        font = ImageFont.truetype('C:/Windows/Fonts/segoeui.ttf', 20)
    except OSError:
        font = ImageFont.load_default()
    for i, (name, label) in enumerate(LABELS):
        source = FOLDER / (name + ('_detalle' if detail else '') + '.png')
        im = Image.open(source).convert('RGB').resize((w, h), Image.Resampling.LANCZOS)
        x, y = (i % 2)*w, (i // 2)*(h+35)
        result.paste(im, (x, y))
        draw.text((x+12, y+h+5), label, font=font, fill='#eaf7ff')
    path = FOLDER / ('movimientos-detalle.jpg' if detail else 'movimientos-en-partida.jpg')
    result.save(path, quality=93, optimize=True)
    return path


def audit(args):
    files = [create_sheet(False), create_sheet(True)]
    if args.sheets_only:
        return
    # Full individual captures preserve details that contact sheets necessarily lose.
    files.extend(FOLDER / f'{n}_detalle.png' for n, _ in LABELS)
    prompt = '''Actúa como director de arte independiente de NostOnline, un RPG 3D isométrico original.
Las imágenes que recibes son capturas reales del juego ejecutado; representan el paquete de animaciones
Meshy que entregó el usuario: caminar, correr, RunFast, sprint, detenerse, planear y sprint aéreo.
El objetivo es que se vean espectaculares, orgánicas, coherentes con la velocidad y la escala del personaje.
Examina individualmente las siete fases y la hoja a la escala habitual del juego. Valora la claridad de
la silueta, apoyo aparente de pies y peso, jerarquía visual según velocidad, integración con el suelo,
organicidad (nada de círculos rígidos o láminas artificiales), calidad del color y nivel de espectacularidad.
No inventes pruebas de movimiento ni asumas blending perfecto: son fotogramas estáticos; no prueban
por sí solos continuidad temporal, velocidad real ni ausencia de clipping. Distingue las marcas decorativas
circulares del escenario de los efectos del personaje. Califica cada etapa 0-10, nota global 0-10, e indica
dos o tres correcciones visuales prioritarias concretas y accionables, referenciando los archivos visibles.
Sé exigente y honesto. No sugieras copiar arte o movimientos de otro videojuego. Responde en español.'''
    if args.iteration > 1:
        prompt += '\nEsta es una reevaluación tras implementar correcciones de la primera revisión: postura, integración del apoyo, transición de frenado y VFX. Evalúa de cero las imágenes nuevas. Las hojas secuencia contienen varias muestras temporales del gameplay real, no son una animación interpolada; valora cambios de pose, sin afirmar que demuestran toda la continuidad entre fotogramas.'
        files.extend(p for p in [FOLDER / 'secuencia-1.jpg', FOLDER / 'secuencia-2.jpg'] if p.exists())
    parts = [{'text': prompt}]
    evidence = []
    for path in files:
        raw = path.read_bytes()
        im = Image.open(BytesIO(raw)).convert('RGB')
        im.thumbnail((1280, 1280), Image.Resampling.LANCZOS)
        buf = BytesIO()
        im.save(buf, 'JPEG', quality=90, optimize=True)
        parts += [{'text': f'Archivo: {path.name}'}, {'inlineData': {'mimeType': 'image/jpeg', 'data': base64.b64encode(buf.getvalue()).decode('ascii')}}]
        evidence.append({'file': path.name, 'sha256': hashlib.sha256(raw).hexdigest(), 'resolution_sent': im.size})
    model = args.model
    body = json.dumps({'contents': [{'role': 'user', 'parts': parts}], 'generationConfig': {'temperature': .2, 'maxOutputTokens': 2800}}).encode()
    req = urllib.request.Request(f'https://generativelanguage.googleapis.com/v1beta/models/{model}:generateContent', data=body, headers={'Content-Type': 'application/json', 'x-goog-api-key': os.environ['NOST_GEMINI_RUNTIME_KEY']}, method='POST')
    try:
        with urllib.request.urlopen(req, timeout=100) as conn:
            result = json.load(conn)
    except urllib.error.HTTPError as exc:
        raise SystemExit(f'Gemini HTTP {exc.code}') from None
    review = '\n'.join(p.get('text', '') for c in result.get('candidates', []) for p in c.get('content', {}).get('parts', []) if not p.get('thought')).strip()
    assert review, 'No se recibió revisión de Gemini'
    stem = f'gemini-review-v{args.iteration}'
    (FOLDER / f'{stem}.json').write_text(json.dumps({'model': model, 'evidence': evidence, 'usage': result.get('usageMetadata', {}), 'review': review}, ensure_ascii=False, indent=2), encoding='utf-8')
    (FOLDER / f'{stem}.md').write_text(f'# Gemini — revisión visual de movilidad V9 ({model})\n\n{review}\n', encoding='utf-8')
    print(f'Gemini: saved {stem}, {len(evidence)} real captures', flush=True)


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('--model', default='gemini-3.1-flash-lite')
    parser.add_argument('--iteration', type=int, default=1)
    parser.add_argument('--sheets-only', action='store_true')
    audit(parser.parse_args())
