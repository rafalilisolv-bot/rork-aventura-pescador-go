#!/usr/bin/env python3
"""Reduz texturas de USDZ (lado máx. em px) e regrava sem compressão, alinhado em 64 bytes."""
import io, sys, zipfile
from PIL import Image

def shrink(path, side=1024):
    with zipfile.ZipFile(path) as z:
        items = [(i.filename, z.read(i)) for i in z.infolist()]
    out = io.BytesIO()
    with zipfile.ZipFile(out, "w", zipfile.ZIP_STORED) as z:
        for name, data in items:
            if name.lower().endswith((".png", ".jpg")):
                img = Image.open(io.BytesIO(data))
                if max(img.size) > side:
                    fmt = img.format
                    img.thumbnail((side, side), Image.LANCZOS)
                    b = io.BytesIO()
                    img.save(b, fmt, **({"quality": 88} if fmt == "JPEG" else {"optimize": True}))
                    data = b.getvalue()
            info = zipfile.ZipInfo(name)
            start = out.tell() + 30 + len(name.encode())
            pad = (64 - (start + 4) % 64) % 64
            info.extra = b"\x86\x19" + pad.to_bytes(2, "little") + bytes(pad)
            z.writestr(info, data)
    open(path, "wb").write(out.getvalue())

for p in sys.argv[1:]:
    shrink(p)
    with zipfile.ZipFile(p) as z:
        bad = [i.filename for i in z.infolist() if (i.header_offset + 30 + len(i.filename.encode()) + len(i.extra)) % 64]
    print(p, round(len(open(p, "rb").read()) / 1e6, 1), "MB", "desalinhado: %s" % bad if bad else "")
