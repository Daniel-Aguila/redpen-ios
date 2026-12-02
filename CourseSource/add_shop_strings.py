"""Adds the shop labels to Localizable.xcstrings in all 11 languages.

Quit Xcode, then run from the repo root:
    python3 CourseSource/add_shop_strings.py "Red Pen/Localizable.xcstrings"
Keeps Xcode's formatting. Only adds or replaces these keys.
"""
import json
import re
import sys

LANGUAGES = ["de", "es", "es-419", "fr", "id", "ja", "pt-BR", "th", "vi", "zh-Hans", "zh-Hant"]

SIMPLE = {
    "Decor": {"de": "Deko", "es": "Decoración", "fr": "Déco", "id": "Dekorasi", "ja": "デコ",
              "pt-BR": "Decoração", "th": "ของตกแต่ง", "vi": "Trang trí", "zh-Hans": "装饰", "zh-Hant": "裝飾"},
    "Styles": {"de": "Stile", "es": "Estilos", "fr": "Styles", "id": "Gaya", "ja": "スタイル",
               "pt-BR": "Estilos", "th": "สไตล์", "vi": "Phong cách", "zh-Hans": "造型", "zh-Hant": "造型"},
    "Hats": {"de": "Hüte", "es": "Sombreros", "fr": "Chapeaux", "id": "Topi", "ja": "帽子",
             "pt-BR": "Chapéus", "th": "หมวก", "vi": "Mũ", "zh-Hans": "帽子", "zh-Hant": "帽子"},
    "Owned": {"de": "Im Besitz", "es": "Tuyos", "fr": "Possédés", "id": "Dimiliki", "ja": "所持済み",
              "pt-BR": "Seus", "th": "มีแล้ว", "vi": "Đã có", "zh-Hans": "已拥有", "zh-Hant": "已擁有"},
    "For sale": {"de": "Zu kaufen", "es": "En venta", "fr": "À vendre", "id": "Dijual", "ja": "販売中",
                 "pt-BR": "À venda", "th": "วางขาย", "vi": "Đang bán", "zh-Hans": "在售", "zh-Hant": "販售中"},
    "Placed": {"de": "Platziert", "es": "Colocado", "fr": "Placé", "id": "Dipasang", "ja": "配置中",
               "pt-BR": "Colocado", "th": "วางแล้ว", "vi": "Đã đặt", "zh-Hans": "已摆放", "zh-Hant": "已擺放"},
    "Place": {"de": "Platzieren", "es": "Colocar", "fr": "Placer", "id": "Pasang", "ja": "配置",
              "pt-BR": "Colocar", "th": "วาง", "vi": "Đặt", "zh-Hans": "摆放", "zh-Hant": "擺放"},
    "Wearing": {"de": "Trägt", "es": "Puesto", "fr": "Porté", "id": "Dipakai", "ja": "着用中",
                "pt-BR": "Usando", "th": "ใส่อยู่", "vi": "Đang mặc", "zh-Hans": "穿戴中", "zh-Hant": "穿戴中"},
    "Wear": {"de": "Anziehen", "es": "Ponerse", "fr": "Porter", "id": "Pakai", "ja": "着る",
             "pt-BR": "Usar", "th": "ใส่", "vi": "Mặc", "zh-Hans": "穿上", "zh-Hant": "穿上"},
    "Claim": {"de": "Abholen", "es": "Reclamar", "fr": "Récupérer", "id": "Klaim", "ja": "受け取る",
              "pt-BR": "Resgatar", "th": "รับ", "vi": "Nhận", "zh-Hans": "领取", "zh-Hant": "領取"},
    "Houses": {"de": "Häuser", "es": "Casas", "fr": "Maisons", "id": "Rumah", "ja": "家",
               "pt-BR": "Casas", "th": "บ้าน", "vi": "Nhà", "zh-Hans": "房子", "zh-Hant": "房子"},
    "Trees": {"de": "Bäume", "es": "Árboles", "fr": "Arbres", "id": "Pohon", "ja": "木",
              "pt-BR": "Árvores", "th": "ต้นไม้", "vi": "Cây", "zh-Hans": "树木", "zh-Hant": "樹木"},
    "Lanterns": {"de": "Laternen", "es": "Faroles", "fr": "Lanternes", "id": "Lentera", "ja": "灯籠",
                 "pt-BR": "Lanternas", "th": "โคมไฟ", "vi": "Đèn lồng", "zh-Hans": "灯笼", "zh-Hant": "燈籠"},
    "Sky": {"de": "Himmel", "es": "Cielo", "fr": "Ciel", "id": "Langit", "ja": "空",
            "pt-BR": "Céu", "th": "ท้องฟ้า", "vi": "Bầu trời", "zh-Hans": "天空", "zh-Hant": "天空"},
    "Hot spring": {"de": "Heiße Quelle", "es": "Aguas termales", "fr": "Source chaude", "id": "Pemandian air panas",
                   "ja": "温泉", "pt-BR": "Fonte termal", "th": "บ่อน้ำพุร้อน", "vi": "Suối nước nóng",
                   "zh-Hans": "温泉", "zh-Hant": "溫泉"},
    "Floating": {"de": "Schwebend", "es": "Flotantes", "fr": "Flottants", "id": "Melayang", "ja": "浮かぶもの",
                 "pt-BR": "Flutuantes", "th": "ลอยน้ำ", "vi": "Nổi", "zh-Hans": "漂浮", "zh-Hant": "漂浮"},
    "Friends": {"de": "Freunde", "es": "Amigos", "fr": "Amis", "id": "Teman", "ja": "なかま",
                "pt-BR": "Amigos", "th": "เพื่อน", "vi": "Bạn bè", "zh-Hans": "伙伴", "zh-Hant": "夥伴"},
    "Garden": {"de": "Garten", "es": "Jardín", "fr": "Jardin", "id": "Taman", "ja": "庭",
               "pt-BR": "Jardim", "th": "สวน", "vi": "Vườn", "zh-Hans": "花园", "zh-Hant": "花園"},
}

PLURAL_KEY = "%lld days"
PLURAL = {
    "en": ("%lld day", "%lld days"),
    "de": ("%lld Tag", "%lld Tage"),
    "es": ("%lld día", "%lld días"),
    "es-419": ("%lld día", "%lld días"),
    "fr": ("%lld jour", "%lld jours"),
    "pt-BR": ("%lld dia", "%lld dias"),
}
SINGLE_FORM = {
    "id": "%lld hari", "ja": "%lld日", "th": "%lld วัน", "vi": "%lld ngày",
    "zh-Hans": "%lld 天", "zh-Hant": "%lld 天",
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
