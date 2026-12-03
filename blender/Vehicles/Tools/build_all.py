import os
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor

TOOLS = os.path.dirname(os.path.abspath(__file__))
ASSET = os.path.dirname(TOOLS)
ROOT = os.path.abspath(os.path.join(ASSET, "..", ".."))
SCRATCH = os.path.join(ROOT, ".cache", "vehicles-build")
NAMES = ["Car", "Truck", "Tank", "Bicycle", "Scooter", "Wheelchair", "CarLod", "BicycleLod", "ScooterLod"]


def blender():
    from shutil import which

    for candidate in (os.environ.get("BLENDER_PATH"), which("blender"), r"C:\Program Files\Blender Foundation\Blender 5.2\blender.exe"):
        if candidate and os.path.exists(candidate):
            return candidate
    raise SystemExit("Blender not found; set BLENDER_PATH")


def run(exe, name):
    out = os.path.join(SCRATCH, name + ".blend")
    args = [exe, "-b", "--factory-startup", "--python-exit-code", "1", "-P", os.path.join(TOOLS, "build_vehicles.py"), "--", name, out]
    if "--preview" in sys.argv:
        args.append(os.path.join(SCRATCH, name + ".png"))
    result = subprocess.run(args, capture_output=True, text=True, env=dict(os.environ, PYTHONHASHSEED="0", PYTHONDONTWRITEBYTECODE="1"))
    keep = ("[defect", "[mesh", "[qa", "[note", "Traceback", "  File", "Error", "ValueError", "AttributeError", "TypeError", "NameError", "KeyError", "IndexError")
    return name, result.returncode, [line for line in (result.stdout + result.stderr).splitlines() if line.startswith(keep)]


def main():
    names = [a for a in sys.argv[1:] if not a.startswith("--")] or NAMES
    os.makedirs(SCRATCH, exist_ok=True)
    exe = blender()
    failed = []
    if "--merge" not in sys.argv:
        with ThreadPoolExecutor(max_workers=os.cpu_count()) as pool:
            for name, code, lines in pool.map(lambda n: run(exe, n), names):
                for line in lines:
                    print(line)
                if code != 0:
                    failed.append(name)
        if failed:
            raise SystemExit(f"vehicles with defects or errors: {', '.join(failed)}")
    if "--merge" in sys.argv or "--save" in sys.argv or "--update" in sys.argv:
        merged = ["--update", *names] if "--update" in sys.argv else NAMES
        result = subprocess.run([exe, "-b", "--factory-startup", "--python-exit-code", "1", "-P", os.path.join(TOOLS, "merge_vehicles.py"), "--", *merged], capture_output=True, text=True, env=dict(os.environ, PYTHONHASHSEED="0"))
        for line in (result.stdout + result.stderr).splitlines():
            if line.startswith(("[merge", "Traceback", "  File", "Error")):
                print(line)
        if result.returncode != 0:
            raise SystemExit("merge failed")


main()
