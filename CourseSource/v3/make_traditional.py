"""Builds the Traditional Chinese course from the Simplified one."""
import sys

import opencc

source_path, output_path = sys.argv[1], sys.argv[2]
converter = opencc.OpenCC("s2twp")
text = converter.convert(open(source_path, encoding="utf-8").read())

fixes = {
    "漢語拼音的 g、d、b": "注音的 ㄍ、ㄉ、ㄅ",
    "通用 → 鍵盤 → 鍵盤 → 新增新鍵盤": "一般 → 鍵盤 → 鍵盤 → 加入新鍵盤",
}
for simplified_style, taiwan_style in fixes.items():
    assert simplified_style in text, simplified_style
    text = text.replace(simplified_style, taiwan_style)
open(output_path, "w", encoding="utf-8").write(text)
