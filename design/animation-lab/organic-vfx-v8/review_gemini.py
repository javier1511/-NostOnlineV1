"""Fresh independent review of NostOnline's *own* V8 visuals. No game-reference footage."""
from pathlib import Path
from PIL import Image
from io import BytesIO
import hashlib, base64, json, os, urllib.request, urllib.error, sys
folder=Path(__file__).resolve().parent
root=folder.parents[2]
key=os.environ['NOST_GEMINI_RUNTIME_KEY']
model='gemini-3.1-flash-lite'
files=[folder/'luna/luna_en_juego.png',folder/'luna/habilidad_luna_editor.png',folder/'combate/ocho-impactos-organicos.jpg',folder/'combate/estados-de-energia-organica.jpg',folder/'movilidad_compara_sprint.jpg',folder/'combos-contact.jpg']
files=[p for p in files if p.is_file()]
assert len(files)>=4, 'Falta evidencia de render propia antes de revisar'
prompt='''Eres el revisor visual independiente de NostOnline, un RPG 3D isométrico original. Evalúa únicamente las imágenes reales del propio juego que te adjunto; NO son arte ni grabaciones de otro juego. El usuario detectaba efectos muy geométricos. Antigravity encontró que las motas de Luna II ocultaban el torso por escala incorrecta, el halo central saturaba mucho y el HUD podía superponerse. Ahora hemos rediseñado estelas irregulares, niebla, energía fluida y capas de partículas. Examina las imágenes sin asumir que las pruebas funcionales pasan por el aspecto; no inventes información que no se vea. Califica 0-10: organicidad (evitar anillos/planos rígidos); espectacularidad y jerarquía; silueta y contraste; diversidad de familias de efectos; integración espacial/hud; legibilidad a escala isométrica. Da veredicto, nota global y por eje, mejoras concretas prioritarias basadas en archivos visibles. Señala impulsos demasiado tenues o saturados y dónde. Distingue las marcas circulares propias del suelo de las estelas de movilidad. La comparación de movilidad contiene modelos de versiones distintas, no una comparación idéntica A/B. No reconstruyas animaciones ajenas, ni coreografías, ni técnicas físicas: solo evaluación artística del proyecto propio. Responde en español.'''
prompt += '\nSegunda evaluacion: el radio de Luna se redujo 17%, el HUD superior se hizo mas opaco y se sustituyeron los aros rigidos del eco por estelas espectrales. El remate tiene un destello organico mas intenso. Revisa las capturas finales de Luna y combos; no asumas que todo quedo perfecto. Las capturas de combo usan perfiles temporales con ranuras aisladas, no prueban la configuracion habitual del usuario.'
parts=[{'text':prompt}]; evidence=[]
for p in files:
    raw=p.read_bytes(); im=Image.open(BytesIO(raw)).convert('RGB');im.thumbnail((1200,1200),Image.Resampling.LANCZOS)
    buf=BytesIO();im.save(buf,format='JPEG',quality=88,optimize=True)
    relative=str(p.relative_to(folder));parts.append({'text':'Archivo: '+relative});parts.append({'inlineData':{'mimeType':'image/jpeg','data':base64.b64encode(buf.getvalue()).decode('ascii')}})
    evidence.append({'file':relative,'sha256':hashlib.sha256(raw).hexdigest(),'sent_size':im.size})
body=json.dumps({'contents':[{'role':'user','parts':parts}],'generationConfig':{'temperature':0.2,'maxOutputTokens':2600}}).encode('utf-8')
req=urllib.request.Request('https://generativelanguage.googleapis.com/v1beta/models/'+model+':generateContent',data=body,headers={'Content-Type':'application/json','x-goog-api-key':key},method='POST')
try:
    with urllib.request.urlopen(req, timeout=75) as r: result=json.load(r)
except urllib.error.HTTPError as e:
    print('Gemini HTTP',e.code, file=sys.stderr); raise SystemExit(2)
texts=[x.get('text','') for candidate in result.get('candidates',[]) for x in candidate.get('content',{}).get('parts',[]) if not x.get('thought',False)]
review='\n'.join(texts).strip();assert review,'Gemini no devolvió evaluación'
record={'model':model,'evidence':evidence,'usage':result.get('usageMetadata',{}),'review':review}
(folder/'gemini-review.json').write_text(json.dumps(record,ensure_ascii=False,indent=2),encoding='utf-8');(folder/'gemini-review.md').write_text('# Gemini — revisión visual independiente V8\n\n'+review+'\n',encoding='utf-8')
print('Gemini review saved:',len(evidence),'images; model',model)
