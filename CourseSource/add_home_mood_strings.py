"""Adds Gochi's Home mood lines to Localizable.xcstrings in all 11 languages.

Quit Xcode, then run from the repo root:
    python3 CourseSource/add_home_mood_strings.py "Red Pen/Localizable.xcstrings"
Keeps Xcode's formatting. Only adds or replaces these keys.
"""
import json
import re
import sys

LANGUAGES = ["de", "es", "es-419", "fr", "id", "ja", "pt-BR", "th", "vi", "zh-Hans", "zh-Hant"]

SIMPLE = {
    "You practiced today. Gochi is relaxing.": {
        "de": "Du hast heute geübt. Gochi entspannt sich.",
        "es": "Hoy ya practicaste. Gochi se está relajando.",
        "fr": "Tu as pratiqué aujourd'hui. Gochi se détend.",
        "id": "Kamu sudah latihan hari ini. Gochi sedang bersantai.",
        "ja": "今日はもう練習したね。ゴチはのんびり中。",
        "pt-BR": "Você já praticou hoje. Gochi está relaxando.",
        "th": "วันนี้คุณฝึกแล้ว Gochi กำลังพักผ่อน",
        "vi": "Hôm nay bạn đã luyện tập. Gochi đang thư giãn.",
        "zh-Hans": "你今天已经练习过了。Gochi 正在放松。",
        "zh-Hant": "你今天已經練習過了。Gochi 正在放鬆。",
    },
    "Add a mistake to practice": {
        "de": "Füge einen Fehler zum Üben hinzu",
        "es": "Agrega un error para practicar",
        "fr": "Ajoute une erreur pour pratiquer",
        "id": "Tambahkan kesalahan untuk dilatih",
        "ja": "ミスを追加して練習しよう",
        "pt-BR": "Adicione um erro para praticar",
        "th": "เพิ่มข้อผิดพลาดเพื่อฝึก",
        "vi": "Thêm một lỗi để luyện tập",
        "zh-Hans": "添加一个错误来练习",
        "zh-Hant": "新增一個錯誤來練習",
    },
    "Practice to wake Gochi up": {
        "de": "Üb, um Gochi aufzuwecken",
        "es": "Practica para despertar a Gochi",
        "fr": "Pratique pour réveiller Gochi",
        "id": "Latihan untuk membangunkan Gochi",
        "ja": "練習してゴチを起こそう",
        "pt-BR": "Pratique para acordar o Gochi",
        "th": "ฝึกเพื่อปลุก Gochi",
        "vi": "Luyện tập để đánh thức Gochi",
        "zh-Hans": "练习一下,叫醒 Gochi",
        "zh-Hant": "練習一下,叫醒 Gochi",
    },
}

# Languages with singular/plural forms get "one" and "other"; the rest use one form.
PLURAL_KEY = "%lld mistakes are ready"
PLURAL = {
    "en": ("%lld mistake is ready", "%lld mistakes are ready"),
    "de": ("%lld Fehler ist bereit", "%lld Fehler sind bereit"),
    "es": ("%lld error está listo", "%lld errores están listos"),
    "es-419": ("%lld error está listo", "%lld errores están listos"),
    "fr": ("%lld erreur est prête", "%lld erreurs sont prêtes"),
    "pt-BR": ("%lld erro está pronto", "%lld erros estão prontos"),
}
SINGLE_FORM = {
    "id": "%lld kesalahan siap dilatih",
    "ja": "%lld件のミスが練習できます",
    "th": "ข้อผิดพลาด %lld ข้อพร้อมให้ฝึก",
    "vi": "%lld lỗi đã sẵn sàng",
    "zh-Hans": "有 %lld 个错误可以练习",
    "zh-Hant": "有 %lld 個錯誤可以練習",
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
