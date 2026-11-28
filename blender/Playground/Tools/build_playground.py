import os
import sys

TOOLS = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(TOOLS, "..", "..", ".."))
sys.dont_write_bytecode = True
sys.path.insert(0, TOOLS)
sys.path.insert(0, os.path.join(ROOT, "tools", "blender"))

import propkit  # noqa: E402
from stunt_albedo import finish  # noqa: E402


def main():
    arguments = sys.argv[sys.argv.index("--") + 1 :]
    batch, out_blend = arguments[0], arguments[1]
    preview = os.path.abspath(arguments[2]) if len(arguments) > 2 and arguments[2] != "-" else None
    names = set(arguments[3].split(",")) if len(arguments) > 3 else None
    path = batch if batch.endswith(".py") else os.path.join(TOOLS, "batches", batch + ".py")
    os.makedirs(os.path.dirname(os.path.abspath(out_blend)), exist_ok=True)
    problems = propkit.build_batch(path, os.path.abspath(out_blend), names, preview, finish=finish)
    if problems:
        raise SystemExit(1)


main()
