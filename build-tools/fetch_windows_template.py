"""Fetch only the official Windows x64 release template from the matching TPZ.
The complete archive is 1.28 GB; HTTP Range and ZIP CRC select only one member.
No editor binary is distributed, and nothing is installed system-wide.
"""
from __future__ import annotations
import collections, hashlib, io, json, os, shutil, urllib.request, zipfile
from pathlib import Path

VERSION="4.7.2"
URL=f"https://github.com/godotengine/godot-builds/releases/download/{VERSION}-stable/Godot_v{VERSION}-stable_export_templates.tpz"
ARCHIVE_SIZE=1281349702
BLOCK=8*1024*1024
DEST=Path(os.environ["APPDATA"])/"Godot"/"export_templates"/f"{VERSION}.stable"
LOCAL=Path(__file__).resolve().parent
NAME="windows_release_x86_64.exe"

class RemoteZip(io.RawIOBase):
    def __init__(self):
        self.pos=0
        self.cache=collections.OrderedDict()
        self.bytes_fetched=0
        req=urllib.request.Request(URL,headers={"User-Agent":"NostOnline-local-build","Range":f"bytes={ARCHIVE_SIZE-1}-{ARCHIVE_SIZE-1}","Accept-Encoding":"identity"})
        with urllib.request.urlopen(req,timeout=25) as res:
            if res.status != 206 or res.headers.get("Content-Range")!=f"bytes {ARCHIVE_SIZE-1}-{ARCHIVE_SIZE-1}/{ARCHIVE_SIZE}":
                raise RuntimeError("Official server did not honor the expected archive range")
            self.final_url=res.geturl()
    def readable(self): return True
    def seekable(self): return True
    def tell(self): return self.pos
    def seek(self,offset,whence=0):
        self.pos = offset if whence==0 else self.pos+offset if whence==1 else ARCHIVE_SIZE+offset
        if self.pos<0: raise ValueError("Seek before archive")
        return self.pos
    def block(self,index):
        if index in self.cache:
            self.cache.move_to_end(index)
            return self.cache[index]
        start=index*BLOCK; end=min(start+BLOCK,ARCHIVE_SIZE)-1
        req=urllib.request.Request(self.final_url,headers={"User-Agent":"NostOnline-local-build","Range":f"bytes={start}-{end}","Accept-Encoding":"identity"})
        with urllib.request.urlopen(req,timeout=45) as res:
            if res.status!=206 or res.headers.get("Content-Range")!=f"bytes {start}-{end}/{ARCHIVE_SIZE}":
                raise RuntimeError("Unexpected archive response; refusing full download")
            data=res.read(end-start+2)
        if len(data)!=end-start+1:raise IOError("Incomplete ZIP range")
        self.bytes_fetched+=len(data)
        self.cache[index]=data
        while len(self.cache)>3:self.cache.popitem(last=False)
        print(f"Official archive bytes fetched: {self.bytes_fetched/1048576:.1f} MiB",flush=True)
        return data
    def read(self,n=-1):
        if n<0:n=ARCHIVE_SIZE-self.pos
        n=min(n,ARCHIVE_SIZE-self.pos)
        output=bytearray()
        while n>0:
            index=self.pos//BLOCK
            offset=self.pos%BLOCK
            block=self.block(index)
            take=min(n,len(block)-offset)
            if take<=0:raise EOFError("Invalid range read")
            output+=block[offset:offset+take]
            self.pos+=take;n-=take
        return bytes(output)

def main():
    DEST.mkdir(parents=True,exist_ok=True)
    target=DEST/NAME
    if target.is_file() and target.stat().st_size>20*1048576:
        print(f"Template already present: {target.name} ({target.stat().st_size} bytes)")
        return
    remote=RemoteZip()
    with zipfile.ZipFile(remote) as archive:
        members=[i for i in archive.infolist() if i.filename.split("/")[-1]==NAME]
        if len(members)!=1:raise RuntimeError("Unexpected official Windows member count")
        item=members[0]
        print(f"Selected {item.filename} | compressed {item.compress_size} | uncompressed {item.file_size}",flush=True)
        partial=DEST/(NAME+".download")
        with archive.open(item) as source, partial.open("wb") as out:
            shutil.copyfileobj(source,out,1024*1024)
        if partial.stat().st_size!=item.file_size:raise IOError("Length mismatch")
        with partial.open("rb") as pe:
            if pe.read(2)!=b"MZ":raise IOError("Not a Windows executable")
        digest=hashlib.file_digest(partial.open("rb"),"sha256").hexdigest()
        partial.replace(target)
        (LOCAL/"windows-template.json").write_text(json.dumps({"official_release":URL,"version":VERSION,"archive_size":ARCHIVE_SIZE,"member":item.filename,"zip_member_crc32":f"{item.CRC:08x}","file_size":item.file_size,"file_sha256":digest,"archive_bytes_fetched":remote.bytes_fetched},indent=2),encoding="utf-8")
        print(f"WINDOWS TEMPLATE READY | {item.file_size} bytes | CRC validated",flush=True)
if __name__=="__main__":main()
