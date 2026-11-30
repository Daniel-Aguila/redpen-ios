"""Adds the new Korean voice footer to Localizable.xcstrings in all 11 languages.

Run from the repo root:
    python3 add_voice_footer.py "Red Pen/Localizable.xcstrings"
Keeps Xcode's formatting. Leaves every other entry untouched.
"""
import json
import re
import sys

FOOTER = ("Lessons use this voice. In conversations, the other speaker uses a second voice "
          "so you can tell them apart. Words you add yourself use your device's voice.")

TRANSLATIONS = {
    "de": "Lektionen nutzen diese Stimme. In Gesprächen spricht die andere Person mit einer zweiten Stimme, damit du sie auseinanderhalten kannst. Wörter, die du selbst hinzufügst, nutzen die Stimme deines Geräts.",
    "es": "Las lecciones usan esta voz. En las conversaciones, la otra persona usa una segunda voz para que distingas a quienes hablan. Las palabras que agregas tú usan la voz de tu dispositivo.",
    "es-419": "Las lecciones usan esta voz. En las conversaciones, la otra persona usa una segunda voz para que distingas a quienes hablan. Las palabras que agregas tú usan la voz de tu dispositivo.",
    "fr": "Les leçons utilisent cette voix. Dans les conversations, l'autre personne parle avec une deuxième voix pour que tu les distingues. Les mots que tu ajoutes toi-même utilisent la voix de ton appareil.",
    "id": "Pelajaran memakai suara ini. Dalam percakapan, pembicara lainnya memakai suara kedua supaya kamu bisa membedakannya. Kata yang kamu tambahkan sendiri memakai suara perangkatmu.",
    "ja": "レッスンではこの声を使います。会話では、相手の話し手に2つ目の声を使うので聞き分けられます。自分で追加した単語は、端末の声で読み上げます。",
    "pt-BR": "As lições usam esta voz. Nas conversas, a outra pessoa usa uma segunda voz para você distinguir quem está falando. As palavras que você adiciona usam a voz do seu aparelho.",
    "th": "บทเรียนใช้เสียงนี้ ในบทสนทนา ผู้พูดอีกคนจะใช้เสียงที่สองเพื่อให้คุณแยกออก คำที่คุณเพิ่มเองจะใช้เสียงของอุปกรณ์",
    "vi": "Bài học dùng giọng này. Trong hội thoại, người nói còn lại dùng giọng thứ hai để bạn phân biệt. Từ bạn tự thêm sẽ dùng giọng của thiết bị.",
    "zh-Hans": "课程使用这个声音。对话中,另一位说话人会用第二种声音,方便你分清。你自己添加的单词使用设备自带的声音。",
    "zh-Hant": "課程使用這個聲音。對話中,另一位說話者會用第二種聲音,方便你分清。你自己新增的單字使用裝置內建的聲音。",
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
    catalog["strings"][FOOTER] = {
        "localizations": {
            language: {"stringUnit": {"state": "translated", "value": value}}
            for language, value in sorted(TRANSLATIONS.items())
        }
    }
    save(catalog, catalog_path)
    print(f"added footer in {len(TRANSLATIONS)} languages")


if __name__ == "__main__":
    main()
