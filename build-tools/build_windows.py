"""Reproducible standalone Windows x64 release, no shell policy changes."""
import argparse,hashlib,json,os,struct,subprocess,sys,zipfile,shutil
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
BASE=ROOT/'windows_build'
parser=argparse.ArgumentParser()
parser.add_argument('--output',default='.',help='Subfolder of windows_build; use a versioned folder when the previous EXE is running.')
args=parser.parse_args()
OUT=(BASE/args.output).resolve()
assert OUT.is_relative_to(BASE.resolve()),'Output must remain inside windows_build'
OUT.mkdir(parents=True,exist_ok=True)
if OUT!=BASE:
    for name in ['JugarCompatible.cmd','LEEME.txt']:
        if not (OUT/name).is_file():
            shutil.copy2(BASE/name,OUT/name)
(OUT/'.gdignore').touch()
GODOT=Path(os.environ['LOCALAPPDATA'])/'NostOnlineTools'/'Godot'/'Godot_v4.7.2-stable_win64_console.exe'
TEMPLATE=Path(os.environ['APPDATA'])/'Godot'/'export_templates'/'4.7.2.stable'/'windows_release_x86_64.exe'
if not TEMPLATE.is_file():
    subprocess.run([sys.executable,str(ROOT/'build-tools/fetch_windows_template.py')],check=True)
assert TEMPLATE.is_file()
manifest=ROOT/'build-tools/windows-template.json'
def sha(p):
    with p.open('rb') as stream:return hashlib.file_digest(stream,'sha256').hexdigest()
if manifest.exists():assert sha(TEMPLATE)==json.loads(manifest.read_text())['file_sha256']
assert subprocess.check_output([str(GODOT),'--version'],text=True).strip().startswith('4.7.2.stable')
exe=OUT/'NostOnline.exe'
with (OUT/'export-final.log').open('wb') as log:
    result=subprocess.run([str(GODOT),'--headless','--path',str(ROOT),'--export-release','Windows',str(exe)],stdout=log,stderr=subprocess.STDOUT)
if result.returncode:raise RuntimeError('Export failed: see windows_build/export-final.log')
with exe.open('rb') as f:
    assert f.read(2)==b'MZ';f.seek(0x3c);pe=struct.unpack('<I',f.read(4))[0]
    f.seek(pe);assert f.read(4)==b'PE\0\0' and struct.unpack('<H',f.read(2))[0]==0x8664
    f.seek(-4,2);assert f.read(4)==b'GDPC'
assert exe.stat().st_size>TEMPLATE.stat().st_size+1024*1024
archive=OUT/'NostOnline-Windows-x64.zip'
temporary=OUT/'NostOnline-Windows-x64.partial.zip'
members=['NostOnline.exe','JugarCompatible.cmd','LEEME.txt']
with zipfile.ZipFile(temporary,'w',compression=zipfile.ZIP_DEFLATED,compresslevel=6) as z:
    for member in members:z.write(OUT/member,member)
with zipfile.ZipFile(temporary) as z:
    assert z.namelist()==members and z.testzip() is None
temporary.replace(archive)
record={'version':'4.7.2','exe':{'bytes':exe.stat().st_size,'sha256':sha(exe)},'zip':{'bytes':archive.stat().st_size,'sha256':sha(archive)},'members':members,'architecture':'Windows x86_64','embedded_pck':True}
(OUT/'release-manifest.json').write_text(json.dumps(record,indent=2),encoding='utf-8')
(BASE/'latest-release.json').write_text(json.dumps({'folder':str(OUT.relative_to(BASE)),'exe':str((OUT/'NostOnline.exe').relative_to(BASE)),'manifest':record},indent=2),encoding='utf-8')
print('WINDOWS EXPORT PASS:',record['exe']['bytes'],'bytes; ZIP',record['zip']['bytes'],'bytes; validated PE x64 and embedded PCK',flush=True)
