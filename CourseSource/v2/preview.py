"""Write a readable Markdown preview of the course for review: python3 preview.py out/course.json out/course-preview.md"""
import json, sys
d = json.load(open(sys.argv[1]))
o = ["# Gochimi course v2: review copy", ""]
for u in d["units"]:
    o += [f"# Unit {u['id']}: {u['title']}", ""]
    for l in u["lessons"]:
        o += [f"## {l['id']}: {l['title']}", ""]
        for s in l["steps"]:
            k = s["kind"]
            if k == "say": o.append(f"- **Gochi:** {s['text']}")
            elif k == "example": o.append(f"- **Example:** {s['ko']}: {s['translation']}" + (f" _(note: {s['note']})_" if s.get("note") else ""))
            elif k == "table":
                o += [f"- **Table: {s['title']}**", "", "  | " + " | ".join(s["headers"]) + " |", "  |" + "---|" * len(s["headers"])]
                o += ["  | " + " | ".join(r) + " |" for r in s["rows"]]
                if s.get("note"): o += ["", f"  _{s['note']}_"]
                o.append("")
            elif k in ("choice", "listen", "mistake"):
                q = s.get("text") or (f"(hear) {s['ko']}" if k == "listen" else f"Fix: ~~{s['wrong']}~~")
                opts = " / ".join(("**" + x + "**") if i == s["answer"] else x for i, x in enumerate(s["options"]))
                o.append(f"- **{k.capitalize()}:** {q} → {opts}. _{s['why']}_")
            elif k == "type": o.append(f"- **Type:** {s['text']} → accepts: {', '.join(s['answers'])}" + (f" (hint: {s['hint']})" if s.get("hint") else ""))
            elif k == "build": o.append(f"- **Build:** {s['translation']} → {' '.join(s['words'])}")
            elif k == "match": o.append("- **Match:** " + ", ".join(f"{a} = {b}" for a, b in s["pairs"]))
            elif k == "read":
                o.append(f"- **Read: {s['title']}**")
                o += [f"  - {ln['ko']} ({ln['translation']})" for ln in s["lines"]]
        o.append("")
    if u.get("words"):
        o += [f"### Unit {u['id']} words", "", ", ".join(f"{w['ko']} ({w['meaning']})" for w in u["words"]), ""]
open(sys.argv[2], "w").write("\n".join(o))
