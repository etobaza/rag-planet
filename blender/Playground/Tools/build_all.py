import json
import os
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor

TOOLS = os.path.dirname(os.path.abspath(__file__))
ASSET = os.path.dirname(TOOLS)
ROOT = os.path.abspath(os.path.join(ASSET, "..", ".."))
SCRATCH = os.path.join(ROOT, ".cache", "playground-build")
sys.path.insert(0, os.path.join(ROOT, "tools", "blender"))


def blender():
    from shutil import which

    for candidate in (os.environ.get("BLENDER_PATH"), which("blender"), r"C:\Program Files\Blender Foundation\Blender 5.2\blender.exe"):
        if candidate and os.path.exists(candidate):
            return candidate
    raise SystemExit("Blender not found; set BLENDER_PATH")


def run_batch(exe, batch):
    out = os.path.join(SCRATCH, batch + ".blend")
    preview = os.path.join(SCRATCH, batch + ".png")
    result = subprocess.run([exe, "-b", "--factory-startup", "--python-exit-code", "1", "-P", os.path.join(TOOLS, "build_playground.py"), "--", batch, out, preview], capture_output=True, text=True, env=dict(os.environ, PYTHONHASHSEED="0"))
    lines = [line for line in (result.stdout + result.stderr).splitlines() if line.startswith(("[defect", "[model", "[qa", "Traceback", "  File", "Error", "ValueError", "AttributeError", "TypeError", "NameError"))]
    return batch, result.returncode, lines


def main():
    arguments = sys.argv[1:]
    merge_only = "--merge" in arguments
    batches = [a for a in arguments if not a.startswith("--")] or sorted(f[:-3] for f in os.listdir(os.path.join(TOOLS, "batches")) if f.endswith(".py") and not f.startswith("_"))
    os.makedirs(SCRATCH, exist_ok=True)
    exe = blender()
    failed = []
    if not merge_only:
        with ThreadPoolExecutor(max_workers=os.cpu_count()) as pool:
            for batch, code, lines in pool.map(lambda b: run_batch(exe, b), batches):
                for line in lines:
                    print(line)
                if code != 0:
                    failed.append(batch)
        if failed:
            raise SystemExit(f"batches with defects or errors: {', '.join(failed)}")
    every = sorted(f[:-6] for f in os.listdir(SCRATCH) if f.endswith(".blend"))
    result = subprocess.run([exe, "-b", "--factory-startup", "--python-exit-code", "1", "-P", os.path.join(TOOLS, "merge_playground.py"), "--", *every], capture_output=True, text=True, env=dict(os.environ, PYTHONHASHSEED="0"))
    for line in (result.stdout + result.stderr).splitlines():
        if line.startswith(("[merge", "Traceback", "  File", "Error")):
            print(line)
    if result.returncode != 0:
        raise SystemExit("merge failed")
    subprocess.run([sys.executable, os.path.join(TOOLS, "write_kit.py")], check=True)


main()
