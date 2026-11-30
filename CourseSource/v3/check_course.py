"""Compares a translated course with the English one and reports anything unsafe."""
import json
import re
import sys

HANGUL = re.compile(r"[가-힣ㄱ-ㆎ]+")


def check(english_path, translated_path):
    english = json.load(open(english_path, encoding="utf-8"))
    translated = json.load(open(translated_path, encoding="utf-8"))
    problems = []
    for unit_en, unit_tr in zip(english["units"], translated["units"]):
        for lesson_en, lesson_tr in zip(unit_en["lessons"], unit_tr["lessons"]):
            if lesson_en["id"] != lesson_tr["id"] or len(lesson_en["steps"]) != len(lesson_tr["steps"]):
                problems.append(f"lesson differs: {lesson_en['id']}")
                continue
            for step_en, step_tr in zip(lesson_en["steps"], lesson_tr["steps"]):
                for key in ("kind", "ko", "answer", "answers", "words", "voice"):
                    if step_en.get(key) != step_tr.get(key):
                        problems.append(f"{lesson_en['id']}: field {key} changed")
                if HANGUL.findall(step_en.get("wrong") or "") != HANGUL.findall(step_tr.get("wrong") or ""):
                    problems.append(f"{lesson_en['id']}: Korean in the wrong sentence changed")
                options = step_tr.get("options") or []
                if len(set(options)) != len(options):
                    problems.append(f"{lesson_en['id']}: duplicate options {options} from {step_en.get('options')}")
                right_sides = [pair[1] for pair in step_tr.get("pairs") or []]
                if len(set(right_sides)) != len(right_sides):
                    problems.append(f"{lesson_en['id']}: duplicate pairs {right_sides}")
        for word_en, word_tr in zip(unit_en.get("words") or [], unit_tr.get("words") or []):
            if word_en["ko"] != word_tr["ko"] or word_en.get("forms") != word_tr.get("forms"):
                problems.append(f"word changed: {word_en['ko']}")
    text = open(translated_path, encoding="utf-8").read()
    return text.count('"gloss"'), text.count('"forms"'), problems


if __name__ == "__main__":
    gloss_count, forms_count, problems = check(sys.argv[1], sys.argv[2])
    print(sys.argv[2], "gloss", gloss_count, "forms", forms_count, "problems", len(problems))
    for problem in problems:
        print("  ", problem)
