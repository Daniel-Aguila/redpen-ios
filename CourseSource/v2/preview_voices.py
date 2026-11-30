"""Make one sample clip per candidate Chirp 3 HD voice so you can pick by ear.

Run on your Mac, from CourseSource/v2, with GOOGLE_TTS_API_KEY exported:
    python3 preview_voices.py
Output: out/VoicePreview/<slot>_<voice>.mp3, then the folder opens in Finder.
"""
import base64, json, os, subprocess, urllib.request, urllib.error

SAMPLE_SENTENCE = "안녕하세요! 저는 고치미예요. 오늘도 같이 한국어 공부해요."
SPEAKING_RATE = 0.95
OUTPUT_FOLDER = "out/VoicePreview"

# slot: [(Google voice short name, Google's own one-word description)]
CANDIDATES = {
    "f1_young": [("Leda", "youthful"), ("Zephyr", "bright"), ("Autonoe", "bright"), ("Laomedeia", "upbeat")],
    "f2_mature": [("Gacrux", "mature"), ("Sulafat", "warm"), ("Vindemiatrix", "gentle"), ("Kore", "firm")],
    "m1_young": [("Puck", "upbeat"), ("Fenrir", "excitable"), ("Sadachbia", "lively"), ("Achird", "friendly")],
    "m2_deep": [("Algenib", "gravelly"), ("Algieba", "smooth"), ("Enceladus", "breathy"), ("Charon", "informative"), ("Orus", "firm")],
}

def synthesize(text, voice_name, api_key):
    request_body = json.dumps({
        "input": {"text": text},
        "voice": {"languageCode": "ko-KR", "name": voice_name},
        "audioConfig": {"audioEncoding": "MP3", "speakingRate": SPEAKING_RATE},
    }).encode("utf-8")
    request = urllib.request.Request(
        f"https://texttospeech.googleapis.com/v1/text:synthesize?key={api_key}",
        data=request_body, headers={"Content-Type": "application/json"},
    )
    with urllib.request.urlopen(request, timeout=60) as response:
        return base64.b64decode(json.load(response)["audioContent"])

def main():
    api_key = os.environ.get("GOOGLE_TTS_API_KEY")
    if not api_key:
        raise SystemExit("Set GOOGLE_TTS_API_KEY first.")
    os.makedirs(OUTPUT_FOLDER, exist_ok=True)
    for slot, voices in CANDIDATES.items():
        for short_name, description in voices:
            voice_name = f"ko-KR-Chirp3-HD-{short_name}"
            file_path = os.path.join(OUTPUT_FOLDER, f"{slot}_{short_name}_{description}.mp3")
            try:
                audio = synthesize(SAMPLE_SENTENCE, voice_name, api_key)
            except urllib.error.HTTPError as error:
                print(f"skipped {voice_name}: Google error {error.code}")
                continue
            with open(file_path, "wb") as audio_file:
                audio_file.write(audio)
            print(f"made {file_path}")
    subprocess.run(["open", OUTPUT_FOLDER])

if __name__ == "__main__":
    main()
