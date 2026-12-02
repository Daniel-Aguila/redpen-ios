"""Adds the dictionary English-fallback note to Localizable.xcstrings in all 11 languages.

Quit Xcode, then run from the repo root:
    python3 CourseSource/add_dictionary_note.py "Red Pen/Localizable.xcstrings"
Keeps Xcode's formatting. Only adds or replaces these keys.
"""
import json
import re
import sys

LANGUAGES = ["de", "es", "es-419", "fr", "id", "ja", "pt-BR", "th", "vi", "zh-Hans", "zh-Hant"]

SIMPLE = {
    "Korea's national dictionary doesn't have your language yet, so this entry is in English.": {
        "de": "Koreas nationales Wörterbuch gibt es noch nicht auf Deutsch, daher ist dieser Eintrag auf Englisch.",
        "es": "El diccionario nacional de Corea aún no tiene tu idioma, así que esta entrada está en inglés.",
        "fr": "Le dictionnaire national coréen n'existe pas encore dans ta langue, cette entrée est donc en anglais.",
        "id": "Kamus nasional Korea belum tersedia dalam bahasamu, jadi entri ini dalam bahasa Inggris.",
        "ja": "韓国の国立辞書はまだあなたの言語に対応していないため、英語で表示しています。",
        "pt-BR": "O dicionário nacional da Coreia ainda não tem português, por isso este verbete está em inglês.",
        "th": "พจนานุกรมแห่งชาติของเกาหลียังไม่มีภาษาของคุณ จึงแสดงเป็นภาษาอังกฤษ",
        "vi": "Từ điển quốc gia Hàn Quốc chưa có ngôn ngữ của bạn, nên mục này hiển thị bằng tiếng Anh.",
        "zh-Hans": "韩国国立词典暂不支持你的语言,因此以英文显示。",
        "zh-Hant": "韓國國立辭典暫不支援你的語言,因此以英文顯示。",
    },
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
    save(catalog, catalog_path)
    print(f"added {len(SIMPLE)} string in {len(LANGUAGES)} languages")


if __name__ == "__main__":
    main()
