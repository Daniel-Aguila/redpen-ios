"""Adds the 1.3 What's New and onboarding strings to Localizable.xcstrings in all 11 languages.

Quit Xcode, then run from the repo root:
    python3 CourseSource/add_whats_new_strings.py "Red Pen/Localizable.xcstrings"
Keeps Xcode's formatting. Fills in only these keys; every other entry stays as it is.
"""
import json
import re
import sys

LANGUAGES = ["de", "es", "es-419", "fr", "id", "ja", "pt-BR", "th", "vi", "zh-Hans", "zh-Hant"]

STRINGS = {
    "Every word, explained": {
        "de": "Jedes Wort erklärt",
        "es": "Cada palabra, explicada",
        "fr": "Chaque mot, expliqué",
        "id": "Setiap kata, dijelaskan",
        "ja": "すべての単語を解説",
        "pt-BR": "Cada palavra, explicada",
        "th": "ทุกคำ อธิบายให้เข้าใจ",
        "vi": "Mọi từ đều được giải thích",
        "zh-Hans": "每个单词都有解释",
        "zh-Hant": "每個單字都有解釋",
    },
    "Tap any word": {
        "de": "Tippe auf jedes Wort",
        "es": "Toca cualquier palabra",
        "fr": "Touche n'importe quel mot",
        "id": "Ketuk kata apa saja",
        "ja": "どの単語もタップ",
        "pt-BR": "Toque em qualquer palavra",
        "th": "แตะคำไหนก็ได้",
        "vi": "Chạm vào bất kỳ từ nào",
        "zh-Hans": "点任意单词",
        "zh-Hant": "點任意單字",
    },
    "See its meaning, dictionary form and every conjugation. Plus adds Korea's national dictionary in your language.": {
        "de": "Sieh Bedeutung, Grundform und jede Konjugation. Mit Plus kommt Koreas nationales Wörterbuch in deiner Sprache dazu.",
        "es": "Mira su significado, su forma de diccionario y todas sus conjugaciones. Plus añade el diccionario nacional de Corea en tu idioma.",
        "fr": "Vois son sens, sa forme du dictionnaire et toutes ses conjugaisons. Plus ajoute le dictionnaire national coréen dans ta langue.",
        "id": "Lihat arti, bentuk kamus, dan semua konjugasinya. Plus menambahkan kamus nasional Korea dalam bahasamu.",
        "ja": "意味・辞書形・すべての活用がわかります。Plusなら韓国の国立辞書を日本語で見られます。",
        "pt-BR": "Veja o significado, a forma de dicionário e todas as conjugações. O Plus adiciona o dicionário nacional da Coreia no seu idioma.",
        "th": "ดูความหมาย รูปพจนานุกรม และการผันทุกแบบ Plus เพิ่มพจนานุกรมแห่งชาติของเกาหลีเป็นภาษาของคุณ",
        "vi": "Xem nghĩa, dạng từ điển và mọi cách chia. Plus có thêm từ điển quốc gia Hàn Quốc bằng ngôn ngữ của bạn.",
        "zh-Hans": "查看词义、原形和所有变形。Plus 还能用你的语言查看韩国国立词典。",
        "zh-Hant": "查看詞義、原形和所有變化。Plus 還能用你的語言查看韓國國立辭典。",
    },
    "Words and flashcards": {
        "de": "Wörter und Karteikarten",
        "es": "Palabras y tarjetas",
        "fr": "Mots et cartes mémoire",
        "id": "Kata dan kartu hafalan",
        "ja": "単語とフラッシュカード",
        "pt-BR": "Palavras e flashcards",
        "th": "คำศัพท์และแฟลชการ์ด",
        "vi": "Từ vựng và thẻ ghi nhớ",
        "zh-Hans": "单词和记忆卡",
        "zh-Hant": "單字和記憶卡",
    },
    "Words from your lessons are saved for you. Add your own for free and review them with flashcards.": {
        "de": "Wörter aus deinen Lektionen werden für dich gespeichert. Füge kostenlos eigene hinzu und wiederhole sie mit Karteikarten.",
        "es": "Las palabras de tus lecciones se guardan solas. Agrega las tuyas gratis y repásalas con tarjetas.",
        "fr": "Les mots de tes leçons sont enregistrés pour toi. Ajoute les tiens gratuitement et révise-les avec des cartes mémoire.",
        "id": "Kata dari pelajaranmu tersimpan otomatis. Tambahkan katamu sendiri gratis dan ulangi dengan kartu hafalan.",
        "ja": "レッスンの単語は自動で保存されます。自分の単語も無料で追加して、フラッシュカードで復習できます。",
        "pt-BR": "As palavras das suas lições ficam salvas para você. Adicione as suas de graça e revise com flashcards.",
        "th": "คำจากบทเรียนจะถูกบันทึกไว้ให้ เพิ่มคำของคุณเองได้ฟรี และทบทวนด้วยแฟลชการ์ด",
        "vi": "Từ trong bài học được lưu sẵn cho bạn. Thêm từ của riêng bạn miễn phí và ôn bằng thẻ ghi nhớ.",
        "zh-Hans": "课程里的单词会自动保存。还能免费添加你自己的单词,用记忆卡复习。",
        "zh-Hant": "課程裡的單字會自動儲存。還能免費新增你自己的單字,用記憶卡複習。",
    },
    "Deeper lessons": {
        "de": "Tiefere Lektionen",
        "es": "Lecciones más completas",
        "fr": "Des leçons plus riches",
        "id": "Pelajaran lebih mendalam",
        "ja": "さらに充実したレッスン",
        "pt-BR": "Lições mais completas",
        "th": "บทเรียนที่ลึกขึ้น",
        "vi": "Bài học sâu hơn",
        "zh-Hans": "更深入的课程",
        "zh-Hant": "更深入的課程",
    },
    "Units 1 to 10 rebuilt with listening, typing, matching and real dialogues.": {
        "de": "Einheiten 1 bis 10 neu gebaut, mit Hören, Tippen, Zuordnen und echten Dialogen.",
        "es": "Las unidades 1 a 10, rehechas con escucha, escritura, emparejar y diálogos reales.",
        "fr": "Les unités 1 à 10 refaites avec de l'écoute, de la saisie, des associations et de vrais dialogues.",
        "id": "Unit 1 sampai 10 dibuat ulang dengan menyimak, mengetik, mencocokkan, dan dialog sungguhan.",
        "ja": "ユニット1〜10を作り直し、リスニング、タイピング、マッチング、本物の会話を追加しました。",
        "pt-BR": "Unidades 1 a 10 refeitas com escuta, digitação, associação e diálogos reais.",
        "th": "ยูนิต 1 ถึง 10 ทำใหม่ทั้งหมด พร้อมการฟัง การพิมพ์ การจับคู่ และบทสนทนาจริง",
        "vi": "Bài 1 đến 10 được làm lại với nghe, gõ, ghép cặp và hội thoại thật.",
        "zh-Hans": "第 1 到 10 单元全面重做,加入听力、打字、配对和真实对话。",
        "zh-Hant": "第 1 到 10 單元全面重做,加入聽力、打字、配對和真實對話。",
    },
    "Natural Korean voices": {
        "de": "Natürliche koreanische Stimmen",
        "es": "Voces coreanas naturales",
        "fr": "Des voix coréennes naturelles",
        "id": "Suara Korea yang alami",
        "ja": "自然な韓国語の音声",
        "pt-BR": "Vozes coreanas naturais",
        "th": "เสียงภาษาเกาหลีที่เป็นธรรมชาติ",
        "vi": "Giọng Hàn tự nhiên",
        "zh-Hans": "自然的韩语发音",
        "zh-Hant": "自然的韓語發音",
    },
    "Every line and word has natural audio, even offline. Pick a voice in Settings.": {
        "de": "Jeder Satz und jedes Wort hat natürliches Audio, auch offline. Wähle eine Stimme in den Einstellungen.",
        "es": "Cada frase y palabra tiene audio natural, incluso sin conexión. Elige una voz en Ajustes.",
        "fr": "Chaque phrase et chaque mot a un audio naturel, même hors ligne. Choisis une voix dans Réglages.",
        "id": "Setiap kalimat dan kata punya audio alami, bahkan offline. Pilih suara di Pengaturan.",
        "ja": "すべての文と単語に自然な音声付き。オフラインでも使えます。声は設定で選べます。",
        "pt-BR": "Cada frase e palavra tem áudio natural, mesmo offline. Escolha uma voz em Ajustes.",
        "th": "ทุกประโยคและทุกคำมีเสียงที่เป็นธรรมชาติ ใช้ได้แม้ออฟไลน์ เลือกเสียงได้ในการตั้งค่า",
        "vi": "Mọi câu và từ đều có âm thanh tự nhiên, kể cả khi ngoại tuyến. Chọn giọng trong Cài đặt.",
        "zh-Hans": "每句话、每个单词都有自然发音,离线也能用。在设置里选择声音。",
        "zh-Hant": "每句話、每個單字都有自然發音,離線也能用。在設定裡選擇聲音。",
    },
    "Three ways to learn": {
        "de": "Drei Wege zu lernen",
        "es": "Tres formas de aprender",
        "fr": "Trois façons d'apprendre",
        "id": "Tiga cara belajar",
        "ja": "3つの学び方",
        "pt-BR": "Três jeitos de aprender",
        "th": "สามวิธีในการเรียน",
        "vi": "Ba cách để học",
        "zh-Hans": "三种学习方式",
        "zh-Hant": "三種學習方式",
    },
    "Every word from your lessons is saved. Tap any word to see what it means, then review with flashcards.": {
        "de": "Jedes Wort aus deinen Lektionen wird gespeichert. Tippe auf ein Wort, um seine Bedeutung zu sehen, und wiederhole mit Karteikarten.",
        "es": "Cada palabra de tus lecciones se guarda. Toca cualquier palabra para ver qué significa y luego repásala con tarjetas.",
        "fr": "Chaque mot de tes leçons est enregistré. Touche un mot pour voir ce qu'il veut dire, puis révise avec des cartes mémoire.",
        "id": "Setiap kata dari pelajaranmu tersimpan. Ketuk kata apa saja untuk melihat artinya, lalu ulangi dengan kartu hafalan.",
        "ja": "レッスンの単語はすべて保存されます。単語をタップして意味を確認し、フラッシュカードで復習しましょう。",
        "pt-BR": "Cada palavra das suas lições fica salva. Toque em qualquer palavra para ver o significado e depois revise com flashcards.",
        "th": "ทุกคำจากบทเรียนถูกบันทึกไว้ แตะคำไหนก็ได้เพื่อดูความหมาย แล้วทบทวนด้วยแฟลชการ์ด",
        "vi": "Mọi từ trong bài học đều được lưu. Chạm vào bất kỳ từ nào để xem nghĩa, rồi ôn bằng thẻ ghi nhớ.",
        "zh-Hans": "课程里的每个单词都会保存。点任意单词看意思,再用记忆卡复习。",
        "zh-Hant": "課程裡的每個單字都會儲存。點任意單字看意思,再用記憶卡複習。",
    },
}


def save(catalog, path):
    text = json.dumps(catalog, ensure_ascii=False, indent=2, separators=(",", " : "))
    text = re.sub(r"(?m)^(\s*)(.*) : \{\}(,?)$", r"\1\2 : {\n\n\1}\3", text)
    open(path, "w", encoding="utf-8").write(text)


def main():
    if len(sys.argv) != 2:
        raise SystemExit(__doc__)
    catalog_path = sys.argv[1]
    catalog = json.load(open(catalog_path, encoding="utf-8"))
    for key, translations in STRINGS.items():
        entry = catalog["strings"].setdefault(key, {})
        localizations = entry.setdefault("localizations", {})
        for language in LANGUAGES:
            value = translations.get(language) or translations["es"]
            localizations[language] = {"stringUnit": {"state": "translated", "value": value}}
        entry["localizations"] = dict(sorted(localizations.items()))
    save(catalog, catalog_path)
    print(f"added {len(STRINGS)} strings in {len(LANGUAGES)} languages")


if __name__ == "__main__":
    main()
