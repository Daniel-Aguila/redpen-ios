# Gochimi course sources

Everything needed to rebuild the bundled course files in `Red Pen/Content/`.

## Layout

- `course.json`: the 1.2 course. `v2/build_v2.py` reads it for anything not reworked yet. Do not confuse it with the output.
- `v2/`: the 1.3 English course. One `unitN.py` per unit, `conj.py` (verb forms), `build_v2.py` (builder), `gen_audio.py` (Google voices).
- `strings.en.json` and `tr/`: the 1.2 translations. Still used for every string that did not change.
- `v3/`: the 1.3 translations.
  - `fresh.en.json`: the 1,283 strings that are new in 1.3. The number of a string is its position in this file.
  - `tr/<language>.txt`: one line per string, `number|translation`. `number|=` keeps the English (romanization such as "eo").
  - `apply_translations.py`: builds one translated course file.
  - `make_traditional.py`: builds Traditional Chinese from Simplified.
  - `check_course.py`, `final_check.py`: safety checks.

## Rebuild

```
cd v2 && python3 build_v2.py                     # writes v2/out/course.json (English)
cd ../v3 && mkdir -p out
for language in ja es zh-Hans pt-BR fr de vi id th; do
  python3 apply_translations.py $language ../v2/out/course.json out/course.$language.json
done
python3 make_traditional.py out/course.zh-Hans.json out/course.zh-Hant.json   # needs: pip install opencc
cp out/course.es.json out/course.es-419.json
python3 final_check.py ../v2/out/course.json ja es es-419 zh-Hans zh-Hant pt-BR fr de vi id th
```

Then copy `v2/out/course.json` and `v3/out/course.*.json` into `Red Pen/Content/`.

## When the English course changes

1. Rebuild the English file.
2. Run `apply_translations.py` for one language. Every new or edited English string is listed as `missing`.
3. Add each missing string to the END of `v3/fresh.en.json`, and a line with the next number to every `v3/tr/<language>.txt`.
   Never reorder or delete entries in `fresh.en.json`: the numbers must stay stable.
4. Rebuild all languages and run `final_check.py`.

## What the checks guarantee

- Korean text, answers, word order and verb forms are identical to the English file.
- No question has two identical answer choices after translation.
- Every Korean word quoted inside an explanation is still there.
- Nothing translatable is left in English, apart from names and romanization.

They do not judge the quality of the wording. That needs a native reader.
