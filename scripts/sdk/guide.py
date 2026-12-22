"""Format the three checked-in offline quickstarts without external dependencies."""
from html import escape
from pathlib import Path
import re

STYLE = """
:root{color-scheme:dark;--ink:#101a22;--sheet:#172630;--sea:#84e4d1;--gold:#f2c57d;--paper:#e4eceb}
*{box-sizing:border-box}
body{margin:0;background:var(--ink);color:var(--paper);font:17px/1.62 'Segoe UI',system-ui,sans-serif}
main{max-width:1060px;margin:auto;padding:clamp(20px,5vw,68px)}
nav,header,.top{display:flex;align-items:center;justify-content:space-between;gap:12px 24px;flex-wrap:wrap}
header{font-size:.81rem;letter-spacing:.15em;text-transform:uppercase;padding-bottom:18px;border-bottom:1px solid #436570}
.label{color:var(--gold);font:600 .86rem/1.6 Consolas,monospace;letter-spacing:.13em}
a{color:var(--sea);text-underline-offset:4px}a:hover{color:white}a:focus-visible{outline:3px solid var(--gold)}
h1,h2,h3{line-height:1.16;letter-spacing:-.025em;text-wrap:balance}
h1{font-size:clamp(2.3rem,6vw,4.5rem);margin:.7em 0 .24em}
h2{color:var(--sea);font-size:clamp(1.9rem,4vw,2.8rem);margin:0}
h3{margin:1.75em 0 .6em;color:var(--gold);font-size:1.45rem}
.intro{font-size:1.24rem;max-width:44rem;color:#bfd4dd}
section{margin:60px auto 0;padding-top:24px;border-top:1px solid #52717b}
.cards{display:grid;grid-template-columns:repeat(auto-fit,minmax(min(245px,100%),1fr));gap:14px;margin:36px 0}
article{padding:22px;background:var(--sheet);border-top:3px solid var(--sea)}
article h3{margin:10px 0 8px;color:white}article p{margin:0 0 1em;color:#c9dbde}
code,pre{font: .91em/1.55 Consolas,monospace;color:#b5e8e4;overflow-wrap:anywhere}
pre{overflow:auto;padding:16px;background:#0c151b}li{padding-left:6px;margin:.62em 0}
li::marker{color:var(--gold);font-weight:700}p,li,td{overflow-wrap:anywhere}
table{border-collapse:collapse;width:100%;font-size:.95rem;text-align:left}
th,td{border-bottom:1px solid #345360;padding:.6em .7em;vertical-align:top}th{background:var(--sheet);color:var(--sea)}
.scroll{overflow:auto}strong{color:white}footer{color:#a6bfc3;padding:32px 0}
@media print{body{background:white;color:#172630;font-size:10pt}main{padding:0}h2,h3,.label,article p,a,strong,code,pre,th{color:#172630}article,th,pre{background:white}section{break-before:page}nav,.top a{display:none}pre{white-space:pre-wrap}}
"""

OPEN = """<!doctype html><html lang="en"><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<meta http-equiv="Content-Security-Policy" content="default-src 'none'; style-src 'unsafe-inline'">
<title>USS Creator SDK · Field guide</title><style>""" + STYLE + """</style><main id="start">
<header><b>Ultimate Surveillance Survivor</b><span class="label">Creator SDK &nbsp; / &nbsp; 0.1 &nbsp; / &nbsp; Windows x64</span></header>
<h1>Build your first district.</h1>
<p class="intro">Move a pier, dress the courier and take the new route through Rain Harbor. Keep both programs and their matching PCK files together in the extracted Windows folder.</p>
<div class="cards">
<article><span class="label">01 &nbsp; / &nbsp; EXPLORE</span><h3>CivicPulse.exe</h3><p>Press <b>C</b> at the title. Import Rain Harbor from Kits, install and enable it. Choose Custom Quick under Play.</p><a href="#operations">Install and play →</a></article>
<article><span class="label">02 &nbsp; / &nbsp; CREATE</span><h3>CreatorStudio.exe</h3><p>Pick a starter, give it a new ID and save a copy. Use <b>F6</b> to validate and <b>F5</b> to playtest. Export with <b>Ctrl+E</b>.</p><a href="#studio">Make a city or a skin →</a></article>
<article><span class="label">03 &nbsp; / &nbsp; CUSTOMIZE</span><h3>Breakwater cap</h3><p>Try the supplied head accessory with the courier. Inspect the fit in Close up before switching to Gameplay.</p><a href="#characters">Prepare an accessory →</a></article>
</div>
<nav><a href="Templates/">6 editable projects</a><a href="Kits/">4 ready-to-play kits</a><a href="Blender/">Blender files</a><a href="SHA256SUMS.txt">Checksums</a></nav>
<p>Private, unsigned engineering candidate. No account or editor installation is required. Custom runs use separate local history. Keep old kits to replay old runs. Music is omitted in this build.</p>
"""

def inline(s):
    s = re.sub(r"\[([^\]]+)\]\((operations|studio|characters)\.md\)", r'<a href="#\2">\1</a>', escape(s))
    s = re.sub(r"\*\*([^*]+)\*\*", r"<strong>\1</strong>", s)
    return re.sub(r"\x60([^\x60]+)\x60", r"<code>\1</code>", s)

def chapter(key, content):
    rows = content.strip().splitlines()
    yield f'<section id="{key}"><div class="top"><h2>{escape(rows.pop(0)[2:])}</h2><a href="#start">Back to top ↑</a></div>'
    while rows:
        line = rows.pop(0)
        if not line:
            continue
        if line.startswith(chr(96)*3):
            code = []
            while not rows[0].startswith(chr(96)*3):
                code.append(escape(rows.pop(0)))
            rows.pop(0)
            yield "<pre>"+"\n".join(code)+"</pre>"
        elif line.startswith("#"):
            yield "<h3>"+inline(line.lstrip("# "))+"</h3>"
        elif line.startswith("|"):
            yield '<div class="scroll"><table>'
            for tag in ["th","td"]:
                while line.startswith("|"):
                    yield "<tr>"+"".join(f"<{tag}>{inline(x.strip())}</{tag}>" for x in line[1:-1].split("|"))+"</tr>"
                    if tag=="th":
                        rows.pop(0)
                    line = rows.pop(0) if rows else ""
                    if tag=="th":
                        break
            yield "</table></div>"
        elif re.match(r"(\d+\. |- )",line):
            kind = "ul" if line.startswith("-") else "ol"
            start = "" if kind=="ul" else ' start="'+line.partition(".")[0]+'"'
            yield f"<{kind}{start}>"
            while True:
                yield "<li>"+inline(line.partition(" ")[2])+"</li>"
                if not rows or not re.match(r"(\d+\. |- )",rows[0]):
                    break
                line = rows.pop(0)
            yield f"</{kind}>"
        else:
            yield "<p>"+inline(line)+"</p>"
    yield "</section>"

def write_guide(folder: Path):
    pieces = [OPEN]
    for key in ["studio","operations","characters"]:
        pieces.extend(chapter(key, (folder/"Manual"/(key+".md")).read_text(encoding="utf8")))
    pieces.append('<footer>Private review · <a href="Godot-notices.json">Godot and third-party notices</a> · <a href="Provenance.json">Origins and scope</a></footer></main></html>')
    (folder/"Start Here.html").write_bytes("\n".join(pieces).encode())
