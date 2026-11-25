import glob
import os
import subprocess
import sys
import tempfile
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

TOOLS = Path(__file__).resolve().parent
ASSET = TOOLS.parent
GROUPS = ["Shark", "Croc", "Bear", "Gorilla", "Bull", "Rex", "Spider", "Snake", "Dog", "Cat", "Bee", "Cocoon", "Web"]


def blender():
    candidates = [os.environ.get("BLENDER_PATH")]
    candidates += sorted(glob.glob(os.path.join(os.environ.get("ProgramFiles", ""), "Blender Foundation", "Blender*", "blender.exe")), reverse=True)
    candidates.append("blender")
    for candidate in candidates:
        if candidate and (os.path.exists(candidate) or candidate == "blender"):
            return candidate
    raise SystemExit("Blender not found; set BLENDER_PATH")


def run(exe, args):
    result = subprocess.run([exe, "-b", "--factory-startup", "--python-exit-code", "1", "-P", str(TOOLS / "build_part.py"), "--"] + args, capture_output=True, text=True)
    lines = [line for line in result.stdout.splitlines() if line.startswith("[")]
    return result.returncode, lines, result.stdout + result.stderr


def main():
    exe = blender()
    groups = sys.argv[1:] or GROUPS
    with tempfile.TemporaryDirectory() as scratch:
        outputs = {group: os.path.join(scratch, f"{group}.blend") for group in groups}
        with ThreadPoolExecutor(max_workers=os.cpu_count()) as pool:
            results = dict(zip(groups, pool.map(lambda g: run(exe, [g, outputs[g]]), groups)))
        failed = False
        for group in groups:
            code, lines, log = results[group]
            print("\n".join(lines))
            if code != 0 or not os.path.exists(outputs[group]):
                failed = True
                print(f"[failed] {group}\n{log[-3000:]}")
        if failed:
            raise SystemExit(1)
        if sys.argv[1:]:
            target = os.path.join(tempfile.gettempdir(), "Animals_partial.blend")
        else:
            target = str(ASSET / "Source" / "Animals.blend")
        code, lines, log = run(exe, ["--merge", target] + [outputs[g] for g in groups])
        print("\n".join(lines))
        if code != 0:
            print(log[-3000:])
            raise SystemExit(1)


main()
