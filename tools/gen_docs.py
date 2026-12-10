#!/usr/bin/env python3
"""Erzeugt die HTML-Dokumentation von Teufelswagen.

Quelle sind docs/CODE_DOKU.md (Handbuch) und die ##-Doku-Kommentare aller
GDScript-Dateien in scripts/ und tools/ (API-Referenz).
Ergebnis: docs/html/index.html (eine Datei, keine externen Abhängigkeiten).

Aufruf:  python3 tools/gen_docs.py
Benötigt das Python-Paket "markdown" (pip install markdown).
"""

import html
import re
from pathlib import Path

import markdown

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "docs" / "html" / "index.html"

FUNC_RE = re.compile(r"^(\s*)(static\s+)?func\s+(\w+)\s*\((.*?)\)\s*(->\s*([\w\[\]]+))?\s*:")
CONST_RE = re.compile(r"^(static\s+)?(const|var)\s+(\w+)\s*(:\s*[\w\[\]]+)?\s*(:?=\s*(.*))?$")
SIGNAL_RE = re.compile(r"^signal\s+(\w+)(\((.*)\))?")
CLASS_RE = re.compile(r"^class\s+(\w+)\s+extends\s+(\w+)\s*:")


def parse_gd(path: Path) -> dict:
    """Zerlegt ein Skript in Beschreibung, Signale, Konstanten, Variablen, Funktionen und innere Klassen."""
    lines = path.read_text(encoding="utf-8").split("\n")
    info = {"extends": "", "doc": [], "signals": [], "consts": [], "vars": [], "funcs": [], "classes": []}
    pending: list[str] = []
    cls = None  # aktuelle innere Klasse
    header_done = False
    for raw in lines:
        line = raw.rstrip()
        stripped = line.strip()
        if line.startswith("extends "):
            info["extends"] = line.split()[1]
            continue
        if stripped.startswith("##"):
            text = stripped[2:].strip()
            if not header_done and cls is None and not info["consts"] and not info["vars"] and not info["funcs"] and not info["signals"]:
                info["doc"].append(text)
            else:
                pending.append(text)
            continue
        if stripped == "":
            if info["doc"]:
                header_done = True
            if pending and not header_done:
                pending = []
            continue
        header_done = True
        indent = len(line) - len(line.lstrip("\t"))
        if indent == 0:
            cls = None
        m = CLASS_RE.match(line)
        if m:
            cls = {"name": m.group(1), "extends": m.group(2), "doc": pending, "funcs": [], "vars": []}
            info["classes"].append(cls)
            pending = []
            continue
        m = FUNC_RE.match(line)
        if m:
            entry = {
                "name": m.group(3), "static": bool(m.group(2)), "args": m.group(4).strip(),
                "ret": (m.group(6) or "").strip(), "doc": pending,
            }
            (cls["funcs"] if cls is not None and indent > 0 else info["funcs"]).append(entry)
            pending = []
            continue
        if indent == 0 or (cls is not None and indent == 1):
            m = SIGNAL_RE.match(stripped)
            if m and indent == 0:
                info["signals"].append({"name": m.group(1), "args": m.group(3) or "", "doc": pending})
                pending = []
                continue
            m = CONST_RE.match(stripped)
            if m:
                kind = m.group(2)
                value = (m.group(6) or "").strip()
                if len(value) > 70 or value.endswith(("[", "{")):
                    value = value[:60].rstrip() + " …" if value else ""
                entry = {"name": m.group(3), "type": (m.group(4) or "").lstrip(": ").strip(), "value": value,
                         "doc": pending, "static": bool(m.group(1))}
                if cls is not None and indent == 1:
                    cls["vars"].append(entry)
                elif kind == "const":
                    info["consts"].append(entry)
                elif pending or not entry["name"].startswith("_"):
                    info["vars"].append(entry)
                pending = []
                continue
        pending = []
    return info


def esc(s: str) -> str:
    return html.escape(s, quote=True)


def doc_html(lines: list[str]) -> str:
    """Doku-Zeilen als Absatz; `code` wird hervorgehoben."""
    if not lines:
        return ""
    text = esc(" ".join(lines))
    text = re.sub(r"`([^`]+)`", r"<code>\1</code>", text)
    return f'<p class="doc">{text}</p>'


def render_members(title: str, items: list[dict], kind: str, anchor: str) -> str:
    if not items:
        return ""
    out = [f'<h4>{title}</h4><dl class="members">']
    for it in items:
        if kind == "func":
            sig = f'{"static " if it["static"] else ""}func <b>{esc(it["name"])}</b>({esc(it["args"])})'
            if it["ret"]:
                sig += f' → {esc(it["ret"])}'
        elif kind == "signal":
            sig = f'signal <b>{esc(it["name"])}</b>({esc(it["args"])})'
        else:
            word = "const" if kind == "const" else "var"
            sig = f'{word} <b>{esc(it["name"])}</b>'
            if it.get("type"):
                sig += f': {esc(it["type"])}'
            if it.get("value"):
                sig += f' = <span class="val">{esc(it["value"])}</span>'
        out.append(f'<dt id="{anchor}-{esc(it["name"])}"><code>{sig}</code></dt><dd>{doc_html(it["doc"]) or "<p class=doc>–</p>"}</dd>')
    out.append("</dl>")
    return "\n".join(out)


def render_script(rel: str, info: dict) -> str:
    anchor = rel.replace("/", "-").replace(".", "-")
    parts = [f'<section class="script" id="{anchor}">',
             f'<h3><code>{esc(rel)}</code> <span class="ext">extends {esc(info["extends"])}</span></h3>',
             doc_html(info["doc"])]
    parts.append(render_members("Signale", info["signals"], "signal", anchor))
    parts.append(render_members("Konstanten", info["consts"], "const", anchor))
    parts.append(render_members("Eigenschaften", info["vars"], "var", anchor))
    parts.append(render_members("Funktionen", info["funcs"], "func", anchor))
    for c in info["classes"]:
        parts.append(f'<div class="inner"><h4>Innere Klasse <code>{esc(c["name"])}</code> '
                     f'<span class="ext">extends {esc(c["extends"])}</span></h4>{doc_html(c["doc"])}')
        parts.append(render_members("Eigenschaften", c["vars"], "var", anchor + "-" + c["name"]))
        parts.append(render_members("Funktionen", c["funcs"], "func", anchor + "-" + c["name"]))
        parts.append("</div>")
    parts.append("</section>")
    return "\n".join(p for p in parts if p)


CSS = """
:root { --bg:#1c140f; --panel:#2a1d15; --line:#5a3417; --txt:#eedbb3; --dim:#a89880; --or:#ff8c26; --gold:#ffd060; --blue:#7fa0ff; }
* { box-sizing: border-box; }
body { margin:0; background:var(--bg); color:var(--txt); font:16px/1.6 system-ui, "Segoe UI", sans-serif; }
a { color:var(--or); }
header { background:#140e0a; border-bottom:6px solid; border-image:repeating-linear-gradient(-45deg,#e6a619 0 18px,#141210 18px 36px) 6; padding:18px 28px; display:flex; gap:20px; align-items:center; }
header img { height:90px; }
header .meta { color:var(--dim); }
.wrap { display:flex; }
nav { width:270px; flex:none; position:sticky; top:0; height:100vh; overflow:auto; padding:18px; background:#170f0b; border-right:1px solid var(--line); font-size:14px; }
nav h2 { font-size:13px; text-transform:uppercase; letter-spacing:.1em; color:var(--dim); margin:18px 0 6px; }
nav a { display:block; text-decoration:none; padding:2px 0; color:var(--txt); }
nav a:hover { color:var(--or); }
main { padding:24px 40px 80px; max-width:1100px; min-width:0; }
h1,h2,h3 { color:var(--or); font-family:Impact, "Bebas Neue", "Oswald", system-ui, sans-serif; letter-spacing:.02em; font-weight:700; }
h1 { font-size:40px; margin:.2em 0; } h2 { font-size:30px; border-bottom:2px solid var(--line); padding-bottom:4px; margin-top:1.6em; }
h3 { font-size:22px; } h4 { color:var(--gold); margin:18px 0 6px; }
code, pre { font-family:"JetBrains Mono","DejaVu Sans Mono",monospace; font-size:.9em; }
:not(pre) > code { background:#120c08; padding:1px 5px; border-radius:3px; color:#ffcf99; }
pre { background:#120c08; border:1px solid var(--line); padding:12px 14px; overflow:auto; border-radius:4px; }
table { border-collapse:collapse; margin:10px 0; width:100%; }
th, td { border:1px solid var(--line); padding:6px 10px; text-align:left; vertical-align:top; }
th { background:var(--panel); color:var(--gold); }
.shots { display:grid; grid-template-columns:repeat(auto-fill,minmax(300px,1fr)); gap:10px; }
.shots img { width:100%; border:1px solid var(--line); border-radius:4px; }
.script { background:var(--panel); border:1px solid var(--line); border-radius:6px; padding:6px 20px 14px; margin:18px 0; }
.script h3 { margin:.6em 0 .2em; } .ext { color:var(--dim); font-size:15px; font-family:system-ui,sans-serif; font-weight:400; }
dl.members dt { margin-top:10px; } dl.members dd { margin:2px 0 0 22px; }
.doc { margin:2px 0; color:var(--txt); } .val { color:var(--dim); }
.inner { border-left:3px solid var(--line); padding-left:14px; margin-top:14px; }
footer { color:var(--dim); font-size:13px; margin-top:40px; }
"""


def main() -> None:
    manual_md = (ROOT / "docs" / "CODE_DOKU.md").read_text(encoding="utf-8")
    md = markdown.Markdown(extensions=["tables", "fenced_code", "toc"], extension_configs={"toc": {"toc_depth": "2"}})
    manual = md.convert(manual_md)
    toc_tokens = md.toc_tokens

    scripts = sorted((ROOT / "scripts").glob("*.gd")) + sorted((ROOT / "tools").glob("*.gd"))
    api = []
    nav_api = []
    for p in scripts:
        rel = p.relative_to(ROOT).as_posix()
        info = parse_gd(p)
        api.append(render_script(rel, info))
        anchor = rel.replace("/", "-").replace(".", "-")
        nav_api.append(f'<a href="#{anchor}">{esc(rel)}</a>')

    nav_manual = []
    for t in toc_tokens:
        for c in t.get("children", []):
            nav_manual.append(f'<a href="#{c["id"]}">{esc(c["name"])}</a>')

    shots = sorted((ROOT / "docs" / "screenshots").glob("*.png"))
    shot_html = "".join(f'<a href="../screenshots/{s.name}"><img src="../screenshots/{s.name}" alt="{esc(s.stem)}"></a>' for s in shots)

    page = f"""<!DOCTYPE html>
<html lang="de"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>Teufelswagen – Dokumentation</title><style>{CSS}</style></head>
<body>
<header><img src="../logo.png" alt="Teufelswagen"><div><div class="meta">Code-Dokumentation · Godot 4.7 · MIT-Lizenz</div></div></header>
<div class="wrap">
<nav>
<h2>Handbuch</h2>{''.join(nav_manual)}
<h2>Bilder</h2><a href="#screenshots">Screenshots</a>
<h2>API-Referenz</h2>{''.join(nav_api)}
</nav>
<main>
{manual}
<h2 id="screenshots">Screenshots</h2>
<div class="shots">{shot_html}</div>
<h2 id="api">API-Referenz</h2>
<p>Automatisch erzeugt aus den <code>##</code>-Kommentaren der Skripte mit <code>tools/gen_docs.py</code>.</p>
{''.join(api)}
<footer>Teufelswagen · MIT-Lizenz · erzeugt mit tools/gen_docs.py</footer>
</main></div></body></html>
"""
    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text(page, encoding="utf-8")
    print(f"geschrieben: {OUT.relative_to(ROOT)} ({len(scripts)} Skripte)")


if __name__ == "__main__":
    main()
