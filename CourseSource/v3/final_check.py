"""Final pass over every translated course file."""
import json
import re
import sys

from check_course import check
from extract_strings import visit_course

HANGUL = re.compile(r"[가-힣ㄱ-ㆎ]+")
LATIN_WORD = re.compile(r"[A-Za-z]{4,}")
english_path = sys.argv[1]
english = json.load(open(english_path, encoding="utf-8"))

english_slots = []
visit_course(english, lambda container, key: english_slots.append(container[key]))

for language in sys.argv[2:]:
    path = f"out/course.{language}.json"
    gloss_count, forms_count, problems = check(english_path, path)
    translated = json.load(open(path, encoding="utf-8"))

    # Walk the translated file in the same order as the English one.
    translated_slots = []
    english_copy = json.load(open(english_path, encoding="utf-8"))
    pairs = []

    def collect_pair(container, key, store=pairs):
        store.append((container, key))

    visit_course(english_copy, collect_pair)
    # Same structure, so the same walk order applies to the translated file when
    # we follow the English file's paths.
    def paths(node, trail=()):
        if isinstance(node, dict):
            for key, value in node.items():
                yield from paths(value, trail + (key,))
        elif isinstance(node, list):
            for position, value in enumerate(node):
                yield from paths(value, trail + (position,))
        else:
            yield trail, node

    english_leaves = dict(paths(english))
    translated_leaves = dict(paths(translated))
    if set(english_leaves) != set(translated_leaves):
        problems.append("structure differs")

    korean_mismatch = 0
    unchanged_english = set()
    for trail, english_value in english_leaves.items():
        translated_value = translated_leaves.get(trail)
        if not isinstance(english_value, str):
            if english_value != translated_value:
                problems.append(f"non-text value changed at {trail}")
            continue
        if sorted(HANGUL.findall(english_value)) != sorted(HANGUL.findall(translated_value)):
            korean_mismatch += 1
            if korean_mismatch <= 3:
                problems.append(f"korean differs: {english_value!r} -> {translated_value!r}")
        if english_value == translated_value and LATIN_WORD.search(english_value) and trail[-1] not in ("kind", "id", "pos", "irregular", "voice"):
            unchanged_english.add(english_value)

    print(f"{language:8} gloss {gloss_count} forms {forms_count} problems {len(problems)} "
          f"korean mismatches {korean_mismatch} still-English strings {len(unchanged_english)}")
    for problem in problems[:6]:
        print("    ", problem)
    if unchanged_english:
        print("    still English:", sorted(unchanged_english)[:40])
