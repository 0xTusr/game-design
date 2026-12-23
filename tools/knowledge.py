"""Keeps docs/knowledge a connected graph. Run: python tools/knowledge.py

Reads the header and [[links]] of every note, stops on a broken link or a note nobody links to,
then rewrites docs/knowledge/README.md (index, "what to read for which job", graph).
"""
import re, sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent / "docs"
FOLDERS = [ROOT / "knowledge", ROOT / "research"]


def read(path):
    text = path.read_text(encoding="utf-8")
    head = re.match(r"---\n(.*?)\n---\n", text, re.S)
    if not head:
        sys.exit(f"{path}: no header (needs id, title, use, tags, related, updated)")
    note = dict(line.split(":", 1) for line in head[1].splitlines() if ":" in line)
    note = {key.strip(): value.strip() for key, value in note.items()}
    for key in ("id", "title", "use", "tags", "related", "updated"):
        if key not in note:
            sys.exit(f"{path}: header has no '{key}'")
    note["path"] = path
    note["links"] = set(re.findall(r"\[\[([a-z0-9-]+)\]\]", text)) | set(re.findall(r"[a-z0-9-]+", note["related"]))
    return note


notes = {}
for folder in FOLDERS:
    for path in sorted(folder.glob("*.md")):
        if path.name != "README.md":
            note = read(path)
            if note["id"] in notes:
                sys.exit(f"two notes share the id {note['id']}")
            notes[note["id"]] = note

problems = [f"{key}: broken link [[{link}]]" for key, note in notes.items() for link in sorted(note["links"]) if link not in notes]
linked = {link for key, note in notes.items() for link in note["links"] if link != key}
problems += [f"{key}: nothing links to it" for key in notes if key not in linked]
if problems:
    sys.exit("\n".join(problems))

edges = sorted({tuple(sorted((key, link))) for key, note in notes.items() for link in note["links"] if link != key})
out = ["# Knowledge graph", "",
       "What we have learned about building this game, as small linked notes. Written by `python tools/knowledge.py`; do not edit by hand.", "",
       "**How to use it:** find your job in the table, read that note, follow its `[[links]]`. After learning something new, "
       "change the note (or add one with the same header), link it from a related note, and run the script.", "",
       "| When you are... | Read | Tags | Updated |", "| --- | --- | --- | --- |"]
for note in notes.values():
    link = note["path"].name if note["path"].parent.name == "knowledge" else f"../research/{note['path'].name}"
    out.append(f"| {note['use']} | [{note['title']}]({link}) | {note['tags'].strip('[]')} | {note['updated']} |")
out += ["", "```mermaid", "graph LR"]
out += [f'  {key}' for key, note in notes.items()]
out += [f"  {a} --- {b}" for a, b in edges] + ["```", ""]
(ROOT / "knowledge" / "README.md").write_text("\n".join(out), encoding="utf-8")
print(f"{len(notes)} notes, {len(edges)} links, no broken links")
