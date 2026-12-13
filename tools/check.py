"""Import, start, and run the Godot regression tests. Optionally build a signed APK."""
import argparse
import os
from pathlib import Path
import re
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]


def godot(*args, signing=False):
    env = os.environ.copy()
    if not signing:
        for key in tuple(env):
            if key.startswith("GODOT_ANDROID_KEYSTORE_"):
                del env[key]
    run = subprocess.run([env.get("GODOT_BIN", "godot"), "--headless", *args],
                         cwd=ROOT, text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                         timeout=300, env=env)
    print(run.stdout, end="", flush=True)
    if run.returncode or re.search(r"^(?:SCRIPT |SHADER )?ERROR:|^FATAL:", run.stdout, re.M):
        sys.exit("Godot failed " + str(args))


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--apk", type=Path)
    options = parser.parse_args()
    godot("--editor", "--import")
    godot("--quit-after", "12")
    for test in sorted((ROOT / "tests").glob("*_test.gd")):
        godot("--script", f"res://tests/{test.name}")
    if options.apk:
        apk = options.apk.resolve()
        apk.parent.mkdir(exist_ok=True, parents=True)
        godot("--export-release", "Android", str(apk), signing=True)
        sdk = Path(os.environ["ANDROID_HOME"]) / "build-tools" / "36.1.0"
        subprocess.run([sdk / "apksigner", "verify", "--verbose", apk], check=True)
        package = subprocess.check_output([sdk / "aapt", "dump", "badging", apk], text=True)
        print(package.splitlines()[0])
        if not package.startswith("package: name='dev.maccam912.witch'"):
            sys.exit("Unexpected package")
