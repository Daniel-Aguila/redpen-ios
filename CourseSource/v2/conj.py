"""Korean conjugation for the course build.

conjugate(verb, irregular=None) -> {surface_form: (ending_label, note)}
irregular: None, "ㅂ", "ㄷ", "ㅅ", "르", "ㅎ". ㄹ-stems and 으-stems are detected automatically.
Used to link every verb form in a sentence back to its dictionary form.
"""
BASE = 0xAC00
CHO = "ㄱㄲㄴㄷㄸㄹㅁㅂㅃㅅㅆㅇㅈㅉㅊㅋㅌㅍㅎ"
JUNG = "ㅏㅐㅑㅒㅓㅔㅕㅖㅗㅘㅙㅚㅛㅜㅝㅞㅟㅠㅡㅢㅣ"
JONG = ["", "ㄱ", "ㄲ", "ㄳ", "ㄴ", "ㄵ", "ㄶ", "ㄷ", "ㄹ", "ㄺ", "ㄻ", "ㄼ", "ㄽ", "ㄾ", "ㄿ", "ㅀ", "ㅁ", "ㅂ", "ㅄ", "ㅅ", "ㅆ", "ㅇ", "ㅈ", "ㅊ", "ㅋ", "ㅌ", "ㅍ", "ㅎ"]

def split(c):
    i = ord(c) - BASE
    return CHO[i // 588], JUNG[(i % 588) // 28], JONG[i % 28]

def join(cho, jung, jong=""):
    return chr(BASE + CHO.index(cho) * 588 + JUNG.index(jung) * 28 + JONG.index(jong))

def has_final(c):
    return split(c)[2] != ""

def set_final(c, jong):
    a, b, _ = split(c)
    return join(a, b, jong)

CONTRACT = {("ㅏ", "아"): "ㅏ", ("ㅓ", "어"): "ㅓ", ("ㅕ", "어"): "ㅕ", ("ㅐ", "어"): "ㅐ", ("ㅔ", "어"): "ㅔ",
            ("ㅗ", "아"): "ㅘ", ("ㅜ", "어"): "ㅝ", ("ㅣ", "어"): "ㅕ", ("ㅚ", "어"): "ㅙ"}

def bright(v):  # ㅏ or ㅗ take 아
    return v in ("ㅏ", "ㅗ", "ㅑ")

def polite_stem(verb, irr=None):
    """The 아/어 form without 요: 먹다 → 먹어, 가다 → 가, 하다 → 해, 덥다 → 더워."""
    stem = verb[:-1]
    if stem.endswith("하"):
        return stem[:-1] + "해"
    last = stem[-1]
    c, v, f = split(last)
    if irr == "ㅂ" and f == "ㅂ":
        base = stem[:-1] + join(c, v)
        return base + ("와" if stem in ("돕", "곱") else "워")
    if irr == "ㄷ" and f == "ㄷ":
        stem = stem[:-1] + join(c, v, "ㄹ"); f = "ㄹ"
    if irr == "ㅅ" and f == "ㅅ":
        return stem[:-1] + join(c, v) + ("아" if bright(v) else "어")
    if irr == "르" and v == "ㅡ" and c == "ㄹ" and len(stem) >= 2:
        pc, pv, _ = split(stem[-2])
        return stem[:-2] + join(pc, pv, "ㄹ") + ("라" if bright(pv) else "러")
    if irr == "ㅎ" and f == "ㅎ":
        return stem[:-1] + join(c, "ㅐ")
    if f:  # consonant stem: 먹어, 좋아, 살아
        return stem + ("아" if bright(v) else "어")
    if v == "ㅡ":  # 으 drop: 쓰다 → 써, 바쁘다 → 바빠
        prev_bright = len(stem) >= 2 and bright(split(stem[-2])[1])
        return stem[:-1] + join(c, "ㅏ" if prev_bright else "ㅓ")
    add = "아" if bright(v) else "어"
    if (v, add) in CONTRACT:
        return stem[:-1] + join(c, CONTRACT[(v, add)])
    return stem + add

def conjugate(verb, irr=None):
    stem = verb[:-1]
    last = stem[-1]
    c, v, f = split(last)
    rieul = f == "ㄹ" and irr is None  # 살다, 만들다
    ps = polite_stem(verb, irr)
    past_stem = ps[:-1] + set_final(ps[-1], "ㅆ")
    forms = {}
    def add(s, label, note): forms[s] = (label, note)

    add(ps + "요", "-아요/어요", "polite present")
    add(past_stem + "어요", "-았/었어요", "polite past")
    # formal
    if f and not rieul:
        add(stem + "습니다", "-습니다", "formal statement"); add(stem + "습니까", "-습니까", "formal question")
        add(past_stem + "습니다", "-았/었습니다", "formal past")
    else:
        s2 = stem[:-1] + set_final(stem[-1], "ㅂ") if not rieul else stem[:-1] + join(c, v, "ㅂ")
        add(s2 + "니다", "-ㅂ니다", "formal statement"); add(s2 + "니까", "-ㅂ니까", "formal question")
        add(past_stem + "습니다", "-았/었습니다", "formal past")
    add(stem + "지", "-지", "used before 않아요 / 못해요")
    add(stem + "고", "-고", "and (then)")
    # -(으)ㄹ까요, -(으)ㅂ시다, -(으)세요, -(으)려고, -(으)ㄹ 수 있어요 stem shapes
    if irr == "ㅂ" and f == "ㅂ":
        u = stem[:-1] + join(c, v) + "우"
    elif irr == "ㄷ" and f == "ㄷ":
        u = stem[:-1] + join(c, v, "ㄹ") + "으"
    elif irr == "ㅅ" and f == "ㅅ":
        u = stem[:-1] + join(c, v) + "으"
    elif rieul or not f:
        u = stem if not rieul else stem[:-1] + join(c, v)  # 살다 → 사 + ㄹ까요 = 살까요
    else:
        u = stem + "으"
    def attach(base, jong):  # put a final consonant on the last block
        return base[:-1] + set_final(base[-1], jong)
    add(attach(u, "ㄹ") + "까요", "-(으)ㄹ까요", "shall we? / do you think?")
    add(attach(u, "ㅂ") + "시다", "-(으)ㅂ시다", "let's")
    add(u + ("세요" if not rieul else "세요"), "-(으)세요", "please do / polite")
    add(attach(u, "ㄹ") + "래요", "-(으)ㄹ래요", "want to / will you?")
    add((stem if rieul else u) + "려고", "-(으)려고", "in order to")
    add(attach(u, "ㄹ"), "-(으)ㄹ", "future/modifier (as in ㄹ 수 있어요)")
    add(attach(u, "ㄴ"), "-(으)ㄴ", "modifier (as in ㄴ 후에)")
    add(stem + "기", "-기", "noun form (as in 기 전에)")
    add(ps + "서", "-아서/어서", "so, because / and then")
    add(ps + "야", "-아야/어야", "have to (as in 어야 돼요)")
    add(stem + "지만", "-지만", "but")
    add(stem + "고 싶어요", "-고 싶어요", "want to")  # multiword handled by gloss of 싶어요
    add(stem + "고요", "-고요", "and also (casual addition)")
    add((u if rieul else stem if not f else u) + "니까", "-(으)니까", "because")
    add(stem + "러", "-(으)러", "to (go) do") if not f or rieul else add(stem + "으러", "-(으)러", "to (go) do")
    return forms

if __name__ == "__main__":
    tests = [("먹다", None), ("가다", None), ("오다", None), ("마시다", None), ("하다", None), ("공부하다", None),
             ("덥다", "ㅂ"), ("춥다", "ㅂ"), ("듣다", "ㄷ"), ("쓰다", None), ("바쁘다", None), ("살다", None),
             ("모르다", "르"), ("보다", None), ("배우다", None), ("주다", None), ("쉬다", None), ("만들다", None), ("좋다", None), ("읽다", None)]
    for v, irr in tests:
        f = conjugate(v, irr)
        pick = [k for k, (lab, _) in f.items() if lab in ("-아요/어요", "-았/었어요", "-ㅂ니다", "-습니다", "-(으)ㄹ까요", "-(으)세요")]
        print(v, pick)
