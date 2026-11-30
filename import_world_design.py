import csv, json, re
from pathlib import Path
root=Path(__file__).resolve().parent
src=root/'design/gemini-world'
rows=list(csv.DictReader((src/'02_mundo_y_mapas/tabla_mapas_25_nodos.csv').open(encoding='utf-8-sig')))
ids={r['ID'] for r in rows}
assert len(ids)==len(rows)==25
config=json.loads((src/'04_prototipo_godot_meshy/vertical_slice_y_prompts.json').read_text(encoding='utf-8-sig'))
vs={m['id']:m for m in config['vertical_slice_maps']}
maps=[]
for r in rows:
    mid=r['ID']; urban=r['Tipo'] not in ('Campo','Dungeon')
    links=sorted(set(re.findall(r'\b(?:P|F|D|M|R)\d{2}\b',r['Accesos']))-{mid})
    assert all(x in ids for x in links),(mid,links)
    assert r['Inmutable'].startswith('0' if urban else '1'),mid
    lo,hi=map(int,r['Niveles'].split('-'))
    mobs=re.findall(r'\bC\d{2}\b',r['Trio_Mobs'])
    assert len(mobs)==(0 if urban else 3),mid
    m=dict(id=mid,name=r['Nombre'],type='city' if urban else ('field' if r['Tipo']=='Campo' else 'dungeon'),world_position=[int(r['Coord_X']),int(r['Coord_Y'])],altitude_m=int(r['Altitud_Z_m']),biome=r['Bioma'],level_range=[lo,hi],neighbors=links,landmark=r['Landmark_Isometrico'],creatures=mobs,boss=None if urban else r['Jefe_Provisional'],inmutables=0 if urban else 1,resources=r['Recursos'],music=r['Musica_Ambiental'])
    if mid in vs: m['prototype']=vs[mid]
    maps.append(m)
lookup={m['id']:m for m in maps}
for m in maps:
    for neighbor in m['neighbors']:
        assert m['id'] in lookup[neighbor]['neighbors'],(m['id'],neighbor)
seen={'P01'}; stack=['P01']
while stack:
    for n in lookup[stack.pop()]['neighbors']:
        if n not in seen:seen.add(n);stack.append(n)
assert seen==ids
out=root/'world';out.mkdir(exist_ok=True)
(out/'catalog.json').write_text(json.dumps({'continent':'Aurelia-Vesper','starting_map':'P01','vertical_slice':list(vs),'maps':maps,'priority_creatures':config['priority_creatures_meshy_prompts']},ensure_ascii=False,indent=2),encoding='utf-8')
print('Verified',len(maps),'maps;',sum(m['type']=='city' for m in maps),'urban;',sum(m['inmutables'] for m in maps),'Inmutables; all connected.')
