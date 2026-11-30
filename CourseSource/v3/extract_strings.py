"""Collects every translatable string in the course, in a stable order."""
import json
import re
import sys

LATIN = re.compile(r"[A-Za-z]")


def needs_translation(value):
    return isinstance(value, str) and bool(LATIN.search(value))


def visit_course(course, handle):
    """Calls handle(container, key_or_index) for every translatable slot."""
    def visit_list(values):
        for position, value in enumerate(values):
            if isinstance(value, list):
                visit_list(value)
            elif needs_translation(value):
                handle(values, position)

    def visit_field(container, key):
        value = container.get(key)
        if isinstance(value, list):
            visit_list(value)
        elif needs_translation(value):
            handle(container, key)

    def visit_gloss(gloss_list):
        for gloss in gloss_list or []:
            visit_field(gloss, "mean")
            visit_field(gloss, "end")
            visit_field(gloss, "endNote")

    for unit in course["units"]:
        visit_field(unit, "title")
        visit_field(unit, "subtitle")
        for word in unit.get("words") or []:
            visit_field(word, "meaning")
        for lesson in unit["lessons"]:
            visit_field(lesson, "title")
            for step in lesson["steps"]:
                for key in ("text", "translation", "why", "note", "hint", "title",
                            "headers", "rows", "options", "pairs", "wrong"):
                    visit_field(step, key)
                visit_gloss(step.get("gloss"))
                for line in step.get("lines") or []:
                    visit_field(line, "translation")
                    visit_gloss(line.get("gloss"))


def collect(course):
    ordered = []
    seen = set()

    def handle(container, key):
        value = container[key]
        if value not in seen:
            seen.add(value)
            ordered.append(value)

    visit_course(course, handle)
    return ordered


if __name__ == "__main__":
    course = json.load(open(sys.argv[1], encoding="utf-8"))
    strings = collect(course)
    json.dump(strings, open(sys.argv[2], "w", encoding="utf-8"), ensure_ascii=False, indent=0)
    print(len(strings), "strings,", sum(len(s) for s in strings), "characters")
