"""Generate missing Witch sound effects with ElevenLabs. Only run to make new assets."""
import json
import os
from pathlib import Path
import urllib.request
import urllib.error

CUES = {
    "cast": (0.55, "Immediate single crisp magical twig snap into a short airy whifff and a tiny bright plucked string tail."),
    "blast": (1.3, "One compact deep magical detonation. Chunky low thud with a crumbling spray of small stones."),
    "ice": (0.7, "One magical ice splinter shatters in a short sweep of crystal tinkles, frosty and delicate."),
    "hit": (0.5, "A punchy small sudden cloth impact with soft wooden clack. Single quick hit."),
    "enemy": (0.8, "A tiny shadow imp squeaks and dissolves into a puff of dust. Single short organic creature chirrup."),
    "zap": (0.6, "One fast thin arc of magical electricity whips and snaps, dry sizzle."),
    "boss": (3, "A lone gigantic stone golem waking. Cavernous layered moan with the sound of boulders grinding together, deep subharmonic resonance."),
    "bell": (4, "Single toll of a weathered bronze monastery bell in a huge underground cathedral, mellow haunting long resonant decay."),
    "find": (1.1, "Tiny enchanted treasure discovery, three ascending crystalline celesta chimes with a sparkling tail."),
    "ui": (0.5, "Instant solitary soft wooden button click with the quiet pluck of a harp string."),
    "death": (3, "A magical candle being snuffed out, hollow sigh into a mournful descending glass harmonica, then silence."),
    "wind": (18, "Seamless atmospheric cave loop. Velvet subterranean wind, sparse echoing water drops, occasional far away resonant shimmering glass tones, mysterious and peaceful."),
    "title": (21, "Looping enchanting magical forest night atmosphere, soft breeze rustling pine trees, distant night insects, haunting wind chimes and far off owl."),
    "fly": (0.75, "One soft magical broom sweeping through air, gentle whisper of little wings fluttering upward."),
}
OUT = Path(__file__).resolve().parents[1] / "assets/audio"

class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, *args):
        return None

def generate(name, seconds, description):
    target = OUT / (name + ".mp3")
    if target.exists():
        return
    print("Generating", name, flush=True)
    payload = {"text": description + " Fantasy game sound effect, no speech, no music.",
               "duration_seconds": seconds, "loop": name in ("title", "wind"),
               "model_id": "eleven_text_to_sound_v3"}
    request = urllib.request.Request(
        "https://api.elevenlabs.io/v1/sound-generation?output_format=mp3_44100_128",
        data=json.dumps(payload).encode(),
        headers={"xi-api-key": os.environ["ELEVENLABS_API_KEY"], "Content-Type":"application/json"})
    with urllib.request.build_opener(NoRedirect()).open(request, timeout=140) as response:
        data = response.read()
        if len(data) < 512 or (not data.startswith(b"ID3") and data[0] != 255):
            raise ValueError("Invalid audio received")
        target.write_bytes(data)

if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    for cue, args in CUES.items():
        generate(cue, *args)
