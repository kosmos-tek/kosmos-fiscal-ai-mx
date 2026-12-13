"""Extrae entradas de un ZIP remoto con peticiones HTTP Range, sin bajar el archivo completo (los artefactos de BC pesan >1 GB).
Uso: zip_remoto.py URL CARPETA REGEX... | zip_remoto.py URL CARPETA --list"""
import sys, struct, zlib, urllib.request, re, os
url, out, pats = sys.argv[1], sys.argv[2], sys.argv[3:]
def rng(a, b):
    r = urllib.request.Request(url, headers={"Range": f"bytes={a}-{b}"})
    return urllib.request.urlopen(r, timeout=300).read()
size = int(urllib.request.urlopen(urllib.request.Request(url, method="HEAD"), timeout=60).headers["Content-Length"])
tail = rng(size - 70000, size - 1)
i = tail.rfind(b"PK\x06\x06")
if i >= 0:
    cd_size, cd_off = struct.unpack("<QQ", tail[i+40:i+56])
else:
    i = tail.rfind(b"PK\x05\x06"); cd_size, cd_off = struct.unpack("<II", tail[i+12:i+20])
cd = rng(cd_off, cd_off + cd_size - 1)
p = 0; ents = []
while p < len(cd) and cd[p:p+4] == b"PK\x01\x02":
    meth, = struct.unpack("<H", cd[p+10:p+12]); csz, usz = struct.unpack("<II", cd[p+20:p+28])
    nl, el, cl = struct.unpack("<HHH", cd[p+28:p+34]); off, = struct.unpack("<I", cd[p+42:p+46])
    name = cd[p+46:p+46+nl].decode("utf-8", "replace"); ex = cd[p+46+nl:p+46+nl+el]
    q = 0
    while q < len(ex):
        hid, hl = struct.unpack("<HH", ex[q:q+4]); d = ex[q+4:q+4+hl]
        if hid == 1:
            vals = []; k = 0
            for f in ("u", "c", "o"):
                cur = {"u": usz, "c": csz, "o": off}[f]
                if cur == 0xFFFFFFFF: vals.append(struct.unpack("<Q", d[k:k+8])[0]); k += 8
                else: vals.append(cur)
            usz, csz, off = vals
        q += 4 + hl
    ents.append((name, meth, csz, usz, off)); p += 46 + nl + el + cl
if pats == ["--list"]:
    [print(e[0], e[3]) for e in ents]; sys.exit()
for name, meth, csz, usz, off in ents:
    if any(re.search(x, name) for x in pats):
        h = rng(off, off + 29); nl, el = struct.unpack("<HH", h[26:30])
        data = rng(off + 30 + nl + el, off + 30 + nl + el + csz - 1)
        if meth == 8: data = zlib.decompress(data, -15)
        fn = os.path.join(out, re.split(r"[\\/]", name)[-1]); open(fn, "wb").write(data); print("ok", fn, len(data))
