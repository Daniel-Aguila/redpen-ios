# Step builders for the v2 (deeper) course format.
# Old kinds: say, example, choice, build. New kinds: table, type, listen, match, mistake, read.

def say(t): return {"kind": "say", "text": t}

def ex(ko, tr, note=None, voice=None):
    # voice: "f" or "m" for a dialogue speaker; None = the learner's chosen voice
    s = {"kind": "example", "ko": ko, "translation": tr}
    if note: s["note"] = note
    if voice: s["voice"] = voice
    return s

def ch(t, opts, ans, why): return {"kind": "choice", "text": t, "options": opts, "answer": ans, "why": why}

def bd(tr, words): return {"kind": "build", "translation": tr, "words": words}

def table(title, headers, rows, note=None):
    s = {"kind": "table", "title": title, "headers": headers, "rows": rows}
    if note: s["note"] = note
    return s

def typ(prompt, answers, hint=None):
    # answers: accepted Korean strings. App compares after trimming spaces and . ? !
    s = {"kind": "type", "text": prompt, "answers": answers}
    if hint: s["hint"] = hint
    return s

def listen(ko, opts, ans, why):
    # Plays ko with the Korean voice; text hidden until answered.
    return {"kind": "listen", "ko": ko, "options": opts, "answer": ans, "why": why}

def match(pairs):
    # pairs: [[korean, meaning], ...]; app shuffles the right column.
    return {"kind": "match", "pairs": pairs}

def mistake(wrong, opts, ans, why):
    # Shows a sentence with a red-pen mistake; pick the fixed version.
    return {"kind": "mistake", "wrong": wrong, "options": opts, "answer": ans, "why": why}

def read(title, lines, voice=None):
    # lines: [(ko, translation)]; translation hidden until tapped. Questions follow as normal steps.
    s = {"kind": "read", "title": title, "lines": [{"ko": k, "translation": t} for k, t in lines]}
    if voice: s["voice"] = voice
    return s

def L(id, title, steps, kind="lesson"):
    return {"id": id, "title": title, "kind": kind, "steps": steps}
