"""Build course.json with the deeper units.

Usage: python3 build_v2.py out/course.json
- Reworked units come from v2/unitN.py; units not reworked yet come from the old course.json.
- Adds a word-by-word gloss to every Korean line (examples, read lines) so the app can show
  tap-to-define with the base form, and a per-unit word list for flashcards.
- Fails loudly on anything broken.
"""
import json, re, sys, os
sys.path.insert(0, os.path.dirname(__file__))
import importlib
from conj import conjugate
UNIT_IDS = [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10]
MODS = {n: importlib.import_module(f"unit{n}") for n in UNIT_IDS}

HERE = os.path.dirname(__file__)
OLD = json.load(open(os.path.join(HERE, "..", "course.json")))

# Endings Unit 1 teaches, longest first. (ending, note shown under the word)
ENDINGS = [
    ("이었어요", "was (after a consonant)"),
    ("였어요", "was (after a vowel)"),
    ("에는", "in/at/on (time or place) + topic 는"),
    ("하고", "and, with"),
    ("이에요", "am / is / are (after a consonant)"),
    ("는요", "and you? (topic 는 + 요)"),
    ("도요", "too (도 + polite 요)"),
    ("가", "subject marker (after a vowel)"),
    ("입니다", "am / is / are (formal)"),
    ("입니까", "am / is / are? (formal question)"),
    ("을", "object marker (after a consonant)"),
    ("를", "object marker (after a vowel)"),
    ("도", "too, also"),
    ("한테만", "only to (한테 + 만)"),
    ("한테서", "from (a person)"),
    ("들은", "plural 들 + topic 은"),
    ("에게", "to (a person)"),
    ("한테", "to (a person), everyday"),
    ("만", "only"),
    ("부터", "from, starting"),
    ("까지", "until, to"),
    ("요", "polite 요 added to a word"),
    ("들하고", "plural 들 + with"),
    ("과", "and, with (after a consonant)"),
    ("와", "and, with (after a vowel)"),
    ("하고", "and, with"),
    ("의", "'s, of (possessive)"),
    ("에서", "at, in (where an action happens)"),
    ("로", "with, by, on (a tool or means)"),
    ("에", "in, at, to (place or time)"),
    ("이에요", "am / is / are (after a consonant)"),
    ("예요", "am / is / are (after a vowel)"),
    ("은", "topic marker (after a consonant)"),
    ("는", "topic marker (after a vowel)"),
    ("이", "subject marker"),
]
PUNCT = ".?!,"

def gloss_line(ko, vocab, names, where, forms):
    out = []
    for raw in ko.split():
        w = raw.strip(PUNCT)
        if not w:
            continue
        if w in forms:
            b, e, note = forms[w]
            out.append({"w": raw, "base": b, "mean": vocab.get(b, note), "end": e, "endNote": note})
            continue
        if w in vocab:
            out.append({"w": raw, "base": w, "mean": vocab[w]})
            continue
        if w in names:
            out.append({"w": raw, "name": True})
            continue
        hit = None
        for end, note in ENDINGS:
            if w.endswith(end) and len(w) > len(end):
                stem = w[: -len(end)]
                if stem in vocab:
                    hit = {"w": raw, "base": stem, "mean": vocab[stem], "end": end, "endNote": note}
                elif stem in names:
                    hit = {"w": raw, "name": True, "end": end, "endNote": note}
                elif stem in forms:
                    b, e2, n2 = forms[stem]
                    hit = {"w": raw, "base": b, "mean": vocab.get(b, n2), "end": e2 + " + " + end, "endNote": n2 + "; " + note}
                if hit:
                    break
        if not hit:
            raise SystemExit(f"[gloss] can't analyze '{raw}' in '{ko}' ({where}). Add it to WORDS or ENDINGS.")
        out.append(hit)
    return out

def check_and_gloss(unit, vocab, names, forms, gloss=True):
    ids = set()
    for l in unit:
        assert l["id"] not in ids, f"duplicate lesson id {l['id']}"
        ids.add(l["id"])
        for i, s in enumerate(l["steps"]):
            where = f"{l['id']} step {i} ({s['kind']})"
            k = s["kind"]
            if k in ("choice", "listen", "mistake"):
                assert 0 <= s["answer"] < len(s["options"]), where
                assert len(set(s["options"])) == len(s["options"]), f"duplicate options: {where}"
            if k == "mistake":
                assert s["wrong"] not in s["options"], f"wrong sentence listed as option: {where}"
            if k == "type":
                assert s["answers"], where
            if k == "match":
                assert len(s["pairs"]) >= 3, where
                left = [p[0] for p in s["pairs"]]
                right = [p[1] for p in s["pairs"]]
                assert len(set(left)) == len(left) and len(set(right)) == len(right), where
            if k == "build":
                assert len(s["words"]) >= 2, f"build needs at least 2 tiles: {where}"
            if not gloss:
                continue
            if k == "example":
                s["gloss"] = gloss_line(s["ko"], vocab, names, where, forms)
            if k == "listen":
                s["gloss"] = gloss_line(s["ko"], vocab, names, where, forms)
            if k == "read":
                for ln in s["lines"]:
                    ln["gloss"] = gloss_line(ln["ko"], vocab, names, where, forms)

# Helper verbs that follow another verb.
HELPERS = {
    "않아요": ("않다", "-아요", "not (after -지)"), "않았어요": ("않다", "-았어요", "did not (after -지)"),
    "않습니다": ("않다", "-습니다", "not (formal, after -지)"),
    "싶어요": ("싶다", "-어요", "want to (after -고)"), "싶었어요": ("싶다", "-었어요", "wanted to (after -고)"),
    "못해요": ("못하다", "-해요", "can't (after -지)"),
}

# Every form the app shows when you tap a verb or adjective. Keys are fixed IDs; the app supplies the labels.
PICK = {"-아요/어요": "polite", "-았/었어요": "past", "-ㅂ니다": "formal", "-습니다": "formal",
        "-았/었습니다": "formal_past", "-고": "and", "-지만": "but", "-아서/어서": "so", "-(으)니까": "because"}
VERB_ONLY = {"-(으)ㄹ까요": "shall_we", "-(으)ㅂ시다": "lets", "-(으)세요": "please", "-고 싶어요": "want"}
NO_VOLITION = {"없다", "끝나다"}  # "let's not exist" makes no sense
ORDER = ["polite", "past", "formal", "formal_past", "future", "not", "and", "but", "so", "because",
         "noun_form", "shall_we", "lets", "please", "want"]

def noun_modifier(ko, pos, irr, table):
    """The form used before a noun: 먹는 사람, 큰 가방."""
    from conj import split, join
    stem = ko[:-1]
    takes_neun = pos == "verb" or ko.endswith(("있다", "없다"))
    if takes_neun:
        c, v, f = split(stem[-1])
        if f == "ㄹ" and irr is None:  # 살다 → 사는
            return stem[:-1] + join(c, v) + "는"
        return stem + "는"
    return table["-(으)ㄴ"]

def word_entry(w):
    entry = {"ko": w[0], "meaning": w[1], "pos": w[2]}
    irr = w[3] if len(w) > 3 else None
    if irr:
        entry["irregular"] = irr
    if w[2] in ("verb", "adjective"):
        table = {label: surf for surf, (label, _) in conjugate(w[0], irr).items()}
        forms = {key: table[label] for label, key in PICK.items() if label in table}
        forms["future"] = table["-(으)ㄹ"] + " 거예요"
        forms["not"] = table["-지"] + " 않아요"
        forms["noun_form"] = noun_modifier(w[0], w[2], irr, table)
        if w[2] == "verb" and w[0] not in NO_VOLITION:
            forms.update({key: table[label] for label, key in VERB_ONLY.items()})
        entry["forms"] = {k: forms[k] for k in ORDER if k in forms}
    return entry

# Words, names and forms carry forward: Unit 3 can use Unit 1 words.
vocab, names, forms = {"않다": "not (helper)", "싶다": "want to (helper)", "못하다": "can't, to be bad at"}, set(), dict(HELPERS)
new = {}
for n in UNIT_IDS:
    m = MODS[n]
    seen = set(vocab)
    for w in m.WORDS:
        k, mean, pos = w[:3]
        irr = w[3] if len(w) > 3 else None
        if k in seen:  # homonym, e.g. 안 = not / inside
            assert mean not in vocab[k], f"unit {n}: '{k}' already taught in an earlier unit"
            vocab[k] = vocab[k] + " / " + mean
        else:
            vocab[k] = mean
        if pos in ("verb", "adjective"):
            for surf, (label, note) in conjugate(k, irr).items():
                forms.setdefault(surf, (k, label, note))
    names |= set(getattr(m, "NAMES", []))
    forms.update(getattr(m, "FORMS", {}))
    lessons = getattr(m, f"unit{n}")
    check_and_gloss(lessons, vocab, names, forms, gloss=not getattr(m, "NO_GLOSS", False))
    new[n] = (lessons, [word_entry(w) for w in m.WORDS])

units = []
for u in OLD["units"]:
    if u["id"] in new:
        lessons, words = new[u["id"]]
        u = dict(u, lessons=lessons, words=words, version=2)
    units.append(u)

course = {"version": 2, "units": units}
out = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, "out", "course.json")
os.makedirs(os.path.dirname(out), exist_ok=True)
json.dump(course, open(out, "w"), ensure_ascii=False, indent=1)

for n in UNIT_IDS:
    u = units[n]
    steps = sum(len(l["steps"]) for l in u["lessons"])
    print(f"Unit {n}: {len(u['lessons'])} lessons, {steps} steps, {len(u['words'])} words")
