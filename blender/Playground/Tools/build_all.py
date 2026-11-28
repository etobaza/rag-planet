import argparse
import os
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

TOOLS = os.path.dirname(os.path.abspath(__file__))
ASSET = os.path.dirname(TOOLS)
ROOT = os.path.abspath(os.path.join(ASSET, "..", ".."))
SCRATCH = os.path.join(ROOT, ".cache", "playground-build")


def blender():
    from shutil import which

    for candidate in (os.environ.get("BLENDER_PATH"), which("blender"), r"C:\Program Files\Blender Foundation\Blender 5.2\blender.exe"):
        if candidate and os.path.exists(candidate):
            return candidate
    raise SystemExit("Blender not found; set BLENDER_PATH")


def run_batch(exe, batch, render_preview):
    out = os.path.join(SCRATCH, batch + ".blend")
    preview = os.path.join(SCRATCH, batch + ".png") if render_preview else "-"
    result = subprocess.run([exe, "-b", "--factory-startup", "--python-exit-code", "1", "-P", os.path.join(TOOLS, "build_playground.py"), "--", batch, out, preview], capture_output=True, text=True, env=dict(os.environ, PYTHONHASHSEED="0"))
    if result.returncode:
        Path(out).unlink(missing_ok=True)
        Path(out).with_suffix(".json").unlink(missing_ok=True)
    lines = [line for line in (result.stdout + result.stderr).splitlines() if line.startswith(("[defect", "[model", "[qa", "Traceback", "  File", "Error", "ValueError", "AttributeError", "TypeError", "NameError"))]
    return batch, result.returncode, lines


def main():
    parser = argparse.ArgumentParser()
    phase = parser.add_mutually_exclusive_group()
    phase.add_argument("--merge", action="store_true", help="Merge previously built batches")
    phase.add_argument("--build-only", action="store_true", help="Build and check scratch batches for review")
    parser.add_argument("--update", action="store_true", help="Replace only the named batches in the master")
    parser.add_argument("--models", help="Replace only these comma-separated models, with --update")
    parser.add_argument("batches", nargs="*")
    options = parser.parse_intermixed_args()
    available = sorted(f[:-3] for f in os.listdir(os.path.join(TOOLS, "batches")) if f.endswith(".py") and not f.startswith("_"))
    if options.update and (not options.batches or options.build_only):
        parser.error("--update requires named batches and a merge")
    if options.models and not options.update:
        parser.error("--models requires --update")
    known = set(available)
    if options.merge and options.update:
        known.update(path.stem for path in Path(SCRATCH).glob("*.blend") if path.with_suffix(".json").is_file())
    unknown = set(options.batches) - known
    if unknown:
        parser.error(f"unknown batches: {', '.join(sorted(unknown))}")
    batches = list(dict.fromkeys(options.batches)) or available
    os.makedirs(SCRATCH, exist_ok=True)
    exe = blender()
    failed = []
    if not options.merge:
        with ThreadPoolExecutor(max_workers=os.cpu_count()) as pool:
            for batch, code, lines in pool.map(lambda b: run_batch(exe, b, not options.build_only), batches):
                for line in lines:
                    print(line)
                if code != 0:
                    failed.append(batch)
        if failed:
            raise SystemExit(f"batches with defects or errors: {', '.join(failed)}")
    if options.build_only:
        return
    merge = ["--update", *batches] if options.update else [batch for batch in available if Path(SCRATCH, batch + ".blend").is_file()]
    if options.models:
        merge.extend(("--models", options.models))
    result = subprocess.run([exe, "-b", "--factory-startup", "--python-exit-code", "1", "-P", os.path.join(TOOLS, "merge_playground.py"), "--", *merge], capture_output=True, text=True, env=dict(os.environ, PYTHONHASHSEED="0"))
    for line in (result.stdout + result.stderr).splitlines():
        if line.startswith(("[merge", "Traceback", "  File", "Error")):
            print(line)
    if result.returncode != 0:
        raise SystemExit("merge failed")
    subprocess.run([sys.executable, os.path.join(TOOLS, "write_kit.py")], check=True)


main()
