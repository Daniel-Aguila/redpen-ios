"""Builds course.<language>.json from the English course plus translation tables.

Old translations (1.2) are reused for strings that did not change.
New translations live in tr/<language>.txt as "number|text"; "number|=" keeps the English.
"""
import copy
import json
import os
import re
import sys

from extract_strings import collect, visit_course

HERE = os.path.dirname(os.path.abspath(__file__))
OLD = os.path.join(HERE, "..")
HANGUL = re.compile(r"[가-힣ㄱ-ㆎ]+")


def load_table(path, source_strings):
    table = {}
    for raw_line in open(path, encoding="utf-8"):
        line = raw_line.rstrip("\n")
        if not line.strip():
            continue
        number, text = line.split("|", 1)
        table[source_strings[int(number)]] = text
    return table


def build(language, course_path, output_path):
    course = json.load(open(course_path, encoding="utf-8"))
    all_strings = collect(course)

    old_strings = json.load(open(os.path.join(OLD, "strings.en.json"), encoding="utf-8"))
    old_table = load_table(os.path.join(OLD, "tr", f"{language}.txt"), old_strings)

    fresh_strings = json.load(open(os.path.join(HERE, "fresh.en.json"), encoding="utf-8"))
    new_table = load_table(os.path.join(HERE, "tr", f"{language}.txt"), fresh_strings)

    problems = []
    translated = copy.deepcopy(course)

    def handle(container, key):
        english = container[key]
        if english in new_table:
            text = english if new_table[english] == "=" else new_table[english]
        elif english in old_table:
            text = old_table[english]
        else:
            problems.append(("missing", english))
            return
        if sorted(HANGUL.findall(english)) != sorted(HANGUL.findall(text)):
            problems.append(("korean differs", english, text))
        if english.count("___") != text.count("___"):
            problems.append(("blank differs", english, text))
        container[key] = text

    visit_course(translated, handle)
    json.dump(translated, open(output_path, "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    return len(all_strings), problems


if __name__ == "__main__":
    language, course_path, output_path = sys.argv[1:4]
    total, problems = build(language, course_path, output_path)
    print(language, total, "strings,", len(problems), "to check")
    for problem in problems:
        print("  ", " | ".join(problem))
