"""Make a report self-contained: local images become data URIs, so the HTML can be sent as one file.
  python3 -I inline.py report/index.html out.html
Fonts, KaTeX and other CDN links stay as links (the reader needs network for them)."""
import base64, mimetypes, pathlib, re, sys

src, out = pathlib.Path(sys.argv[1]), pathlib.Path(sys.argv[2])
def data(m):
    f = src.parent / m.group(2)
    if not f.is_file(): return m.group(0)
    kind = mimetypes.guess_type(f.name)[0] or "application/octet-stream"
    return f'{m.group(1)}="data:{kind};base64,{base64.b64encode(f.read_bytes()).decode()}"'
html = re.sub(r'\b(src|href)="(?!https?:|data:|#|mailto:)([^"]+\.(?:svg|png|jpe?g|gif|webp))"', data, src.read_text())
out.write_text(html); print(out, len(html.encode()), "bytes")
