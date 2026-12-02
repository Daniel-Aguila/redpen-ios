"""Generate natural Korean audio for every line the app speaks, in several Google Chirp 3 HD voices.

Run on your Mac, from CourseSource/v2:
    export GOOGLE_TTS_API_KEY=...      (paste in your terminal only; key restricted to the Text-to-Speech API)
    python3 gen_audio.py out/course.json out/Audio --dry-run   (count lines and characters, no calls)
    python3 gen_audio.py out/course.json out/Audio             (generate)

How voices work:
- The learner picks one of VOICES in Settings. Untagged lines use that voice.
- Dialogue and reading lines carry a speaker tag ("f" or "m"). If the tag matches the chosen voice's gender,
  the chosen voice says it; otherwise its PARTNER (other gender) does, so conversations keep two voices.

Output: out/Audio/<voice>_<hash>.mp3 and out/Audio/audio.json:
    {"f1": {"|안녕하세요": "f1_ab12cd34ef56.mp3", "m|저는 민수예요.": "m1_....mp3"}, ...}
Keys are "<tag>|<korean>" with an empty tag for untagged lines. Only missing clips are generated.
Then drag the Audio folder into the Xcode project (app target).
"""
import base64, hashlib, json, os, sys, time, urllib.request, urllib.error

# App voice id: (Google voice name, gender). The ids match KoreanVoice in the app; only change the Google names.
VOICES = {
    "f1": ("ko-KR-Chirp3-HD-Leda", "f"),
    "f2": ("ko-KR-Chirp3-HD-Vindemiatrix", "f"),
    "m1": ("ko-KR-Chirp3-HD-Achird", "m"),
    "m2": ("ko-KR-Chirp3-HD-Enceladus", "m"),
}
PARTNER = {"f1": "m1", "m1": "f1", "f2": "m2", "m2": "f2"}
SPEAKING_RATE = 0.95

def lines_to_speak(course):
    out = set()
    def add(text, tag=None):
        text = (text or "").strip()
        if text:
            out.add((tag or "", text))
    def add_if_korean(text):
        text = (text or "").strip()
        has_syllable = any("가" <= character <= "힣" for character in text)
        has_latin = any(character.isascii() and character.isalpha() for character in text)
        if has_syllable and not has_latin:
            add(text)
    for u in course["units"]:
        for w in u.get("words", []):
            add(w["ko"])
            for form in (w.get("forms") or {}).values():
                add_if_korean(form)
        for l in u["lessons"]:
            for s in l["steps"]:
                if s["kind"] in ("example", "listen"):
                    add(s.get("ko"), s.get("voice"))
                elif s["kind"] == "read":
                    for ln in s.get("lines", []):
                        add(ln["ko"], ln.get("voice") or s.get("voice"))
                for gloss_word in s.get("gloss", []) or []:
                    add_if_korean(gloss_word.get("w"))
                    add_if_korean(gloss_word.get("base"))
                for option in s.get("options", []) or []:
                    add_if_korean(option)
                for answer in s.get("answers", []) or []:
                    add_if_korean(answer)
                for pair in s.get("pairs", []) or []:
                    for side in pair:
                        add_if_korean(side)
                add_if_korean(s.get("wrong"))
                if s["kind"] == "build":
                    for piece in s.get("words", []):
                        add_if_korean(piece)
                    add_if_korean(" ".join(s.get("words", [])))
    return sorted(out)

def speaker_for(chosen, tag):
    gender = VOICES[chosen][1]
    return chosen if not tag or tag == gender else PARTNER[chosen]

def file_name(voice, text):
    return f"{voice}_" + hashlib.sha1(f"{VOICES[voice][0]}|{text}".encode("utf-8")).hexdigest()[:12] + ".mp3"

def synthesize(text, voice_name, key):
    body = json.dumps({
        "input": {"text": text},
        "voice": {"languageCode": "ko-KR", "name": voice_name},
        "audioConfig": {"audioEncoding": "MP3", "speakingRate": SPEAKING_RATE},
    }).encode("utf-8")
    req = urllib.request.Request(
        f"https://texttospeech.googleapis.com/v1/text:synthesize?key={key}",
        data=body, headers={"Content-Type": "application/json"},
    )
    for attempt in range(5):
        try:
            with urllib.request.urlopen(req, timeout=60) as r:
                return base64.b64decode(json.load(r)["audioContent"])
        except urllib.error.HTTPError as e:
            if e.code in (429, 500, 503):
                time.sleep(2 ** attempt)
                continue
            raise SystemExit(f"Google TTS error {e.code}: {e.read()[:300]!r}")
    raise SystemExit("Google kept rate-limiting; try again in a minute.")

MIN_CLIP_BYTES = 2000

def synthesize_with_sound(text, voice_name, key):
    """Google sometimes returns near-silent audio for a lone syllable. Retry with
    punctuation that makes the voice say it fully; give up after the last try."""
    for spoken in (text, text + ".", text + "!", text + "?"):
        audio = synthesize(spoken, voice_name, key)
        if len(audio) >= MIN_CLIP_BYTES:
            return audio
    return None

def main():
    if len(sys.argv) < 3:
        raise SystemExit(__doc__)
    course = json.load(open(sys.argv[1]))
    out = sys.argv[2]
    dry = "--dry-run" in sys.argv
    os.makedirs(out, exist_ok=True)

    lines = lines_to_speak(course)
    manifest, needed = {}, {}
    for chosen in VOICES:
        manifest[chosen] = {}
        for tag, text in lines:
            v = speaker_for(chosen, tag)
            f = file_name(v, text)
            manifest[chosen][f"{tag}|{text}"] = f
            needed[f] = (v, text)
    def has_real_audio(name):
        clip_path = os.path.join(out, name)
        return os.path.exists(clip_path) and os.path.getsize(clip_path) >= MIN_CLIP_BYTES

    missing = [f for f in needed if not has_real_audio(f)]
    chars = sum(len(needed[f][1]) for f in missing)
    print(f"{len(lines)} lines x {len(VOICES)} voices -> {len(needed)} unique clips, "
          f"{len(missing)} to generate ({chars} characters)")
    if dry:
        return

    key = os.environ.get("GOOGLE_TTS_API_KEY")
    if not key:
        raise SystemExit("Set GOOGLE_TTS_API_KEY first.")
    silent = []
    for i, f in enumerate(missing, 1):
        v, text = needed[f]
        audio = synthesize_with_sound(text, VOICES[v][0], key)
        clip_path = os.path.join(out, f)
        if audio is None:
            silent.append(f"{v} {text}")
            if os.path.exists(clip_path):
                os.remove(clip_path)
        else:
            with open(clip_path, "wb") as fh:
                fh.write(audio)
        if i % 50 == 0 or i == len(missing):
            print(f"  {i}/{len(missing)}")
        time.sleep(0.1)

    for chosen in manifest:
        manifest[chosen] = {line_key: name for line_key, name in manifest[chosen].items() if has_real_audio(name)}
    if silent:
        print(f"{len(silent)} clips stayed silent; the app uses the device voice for them:")
        for entry in silent:
            print("   ", entry)

    stale = set(os.listdir(out)) - set(needed) - {"audio.json"}
    for f in stale:
        os.remove(os.path.join(out, f))
    json.dump(manifest, open(os.path.join(out, "audio.json"), "w"), ensure_ascii=False)
    print(f"Done. {sum(map(len, manifest.values()))} voice entries, removed {len(stale)} unused files.")

if __name__ == "__main__":
    main()
