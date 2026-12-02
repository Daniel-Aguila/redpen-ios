"""Adds the diary history strings to Localizable.xcstrings in all 11 languages.

Quit Xcode, then run from the repo root:
    python3 CourseSource/add_diary_strings.py "Red Pen/Localizable.xcstrings"
Keeps Xcode's formatting. Only adds or replaces these keys.
"""
import json
import re
import sys

LANGUAGES = ["de", "es", "es-419", "fr", "id", "ja", "pt-BR", "th", "vi", "zh-Hans", "zh-Hant"]

SIMPLE = {
    "Past entries": {
        "de": "Frühere Einträge", "es": "Entradas anteriores", "fr": "Entrées précédentes",
        "id": "Catatan sebelumnya", "ja": "これまでの日記", "pt-BR": "Entradas anteriores",
        "th": "บันทึกก่อนหน้า", "vi": "Nhật ký trước", "zh-Hans": "以前的日记", "zh-Hant": "以前的日記",
    },
    "Your entry": {
        "de": "Dein Eintrag", "es": "Tu entrada", "fr": "Ton texte", "id": "Tulisanmu",
        "ja": "あなたの日記", "pt-BR": "Sua entrada", "th": "บันทึกของคุณ", "vi": "Bài viết của bạn",
        "zh-Hans": "你的日记", "zh-Hant": "你的日記",
    },
    "Delete entry": {
        "de": "Eintrag löschen", "es": "Eliminar entrada", "fr": "Supprimer l'entrée", "id": "Hapus catatan",
        "ja": "日記を削除", "pt-BR": "Apagar entrada", "th": "ลบบันทึก", "vi": "Xóa bài viết",
        "zh-Hans": "删除日记", "zh-Hant": "刪除日記",
    },
    "Delete this entry?": {
        "de": "Diesen Eintrag löschen?", "es": "¿Eliminar esta entrada?", "fr": "Supprimer cette entrée ?",
        "id": "Hapus catatan ini?", "ja": "この日記を削除しますか?", "pt-BR": "Apagar esta entrada?",
        "th": "ลบบันทึกนี้ไหม", "vi": "Xóa bài viết này?", "zh-Hans": "删除这篇日记?", "zh-Hant": "刪除這篇日記?",
    },
}

PLURAL_KEY = "%lld fixes"
PLURAL = {
    "en": ("%lld fix", "%lld fixes"),
    "de": ("%lld Korrektur", "%lld Korrekturen"),
    "es": ("%lld corrección", "%lld correcciones"),
    "es-419": ("%lld corrección", "%lld correcciones"),
    "fr": ("%lld correction", "%lld corrections"),
    "pt-BR": ("%lld correção", "%lld correções"),
}
SINGLE_FORM = {
    "id": "%lld perbaikan", "ja": "%lld件の修正", "th": "แก้ %lld จุด", "vi": "%lld chỗ sửa",
    "zh-Hans": "%lld 处修改", "zh-Hant": "%lld 處修改",
}


def unit(value):
    return {"stringUnit": {"state": "translated", "value": value}}


def save(catalog, path):
    text = json.dumps(catalog, ensure_ascii=False, indent=2, separators=(",", " : "))
    text = re.sub(r"(?m)^(\s*)(.*) : \{\}(,?)$", r"\1\2 : {\n\n\1}\3", text)
    open(path, "w", encoding="utf-8").write(text)


def main():
    if len(sys.argv) != 2:
        raise SystemExit(__doc__)
    catalog_path = sys.argv[1]
    catalog = json.load(open(catalog_path, encoding="utf-8"))
    strings = catalog["strings"]

    for key, translations in SIMPLE.items():
        entry = strings.setdefault(key, {})
        localizations = entry.setdefault("localizations", {})
        for language in LANGUAGES:
            localizations[language] = unit(translations.get(language) or translations["es"])
        entry["localizations"] = dict(sorted(localizations.items()))

    entry = strings.setdefault(PLURAL_KEY, {})
    localizations = entry.setdefault("localizations", {})
    for language, (one, other) in PLURAL.items():
        localizations[language] = {"variations": {"plural": {"one": unit(one), "other": unit(other)}}}
    for language, value in SINGLE_FORM.items():
        localizations[language] = unit(value)
    entry["localizations"] = dict(sorted(localizations.items()))

    save(catalog, catalog_path)
    print(f"added {len(SIMPLE) + 1} strings in {len(LANGUAGES)} languages")


if __name__ == "__main__":
    main()
