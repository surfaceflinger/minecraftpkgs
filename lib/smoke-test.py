#!/usr/bin/env python3
"""Boot a dedicated server offline until Done, send stop, and assert clean startup."""

import argparse
import pathlib
import re
import select
import subprocess
import sys
import time

DONE_RE = re.compile(r'Done \([0-9.,]+s\)! For help, type "help"')
FATAL_MARKERS = (
    "MixinApplyError",
    "MixinTransformerError",
    "Failed to start the minecraft server",
    "Failed to reload data packs",
    "Incompatible mods found!",
    "Uncaught exception in thread",
)


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--runner", required=True)
    ap.add_argument("--workdir", required=True)
    ap.add_argument("--log-out", required=True)
    ap.add_argument("--expect-datapack", action="append", default=[])
    ap.add_argument("--timeout", type=int, default=180)
    args = ap.parse_args()

    work = pathlib.Path(args.workdir)
    work.mkdir(parents=True, exist_ok=True)
    (work / "eula.txt").write_text("eula=true\n")
    (work / "server.properties").write_text(
        "\n".join(
            [
                "online-mode=false",
                "server-port=0",
                "level-type=minecraft\\:flat",
                "spawn-protection=0",
                "max-tick-time=-1",
                "enable-status=false",
                "pause-when-empty-seconds=0",
                "view-distance=3",
                "simulation-distance=3",
            ]
        )
        + "\n"
    )

    proc = subprocess.Popen(
        [args.runner, str(work)],
        stdin=subprocess.PIPE,
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
        text=True,
        bufsize=1,
    )
    deadline = time.monotonic() + args.timeout
    lines, timed_out, saw_done = [], False, False

    while True:
        remaining = deadline - time.monotonic()
        ready, _, _ = select.select(
            [proc.stdout], [], [], max(0.0, min(remaining, 1.0))
        )
        if ready:
            line = proc.stdout.readline()
            if not line:
                break
            lines.append(line)
            sys.stdout.write(line)
            if not saw_done and DONE_RE.search(line):
                saw_done = True
                try:
                    proc.stdin.write("stop\n")
                    proc.stdin.flush()
                except BrokenPipeError:
                    pass
        elif time.monotonic() >= deadline:
            timed_out = True
            proc.kill()
            break
        elif proc.poll() is not None:
            break

    rc = proc.wait(timeout=30)
    full_log = "".join(lines)
    pathlib.Path(args.log_out).write_text(full_log)

    errors = []
    if timed_out or not saw_done:
        errors.append(f"server did not reach Done (...) (timed out={timed_out})")
    if rc != 0:
        errors.append(f"server exited with code {rc}")
    errors += [f"fatal marker in log: {m}" for m in FATAL_MARKERS if m in full_log]
    errors += [
        f"expected datapack 'file/{dp}' not seen in server log"
        for dp in args.expect_datapack
        if f"file/{dp}" not in full_log
    ]

    if errors:
        print("smoke test failed:", file=sys.stderr)
        for e in errors:
            print(f"  - {e}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
