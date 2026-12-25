#!/usr/bin/env nix-shell
#!nix-shell -i python3 -p python3
"""Boot a dedicated server offline until Done, send stop, and assert clean startup."""

import argparse
import re
import select
import subprocess
import sys
import time
from pathlib import Path

DONE_RE = re.compile(rb'Done \([0-9.,]+s\)! For help, type "help"')
FATAL_MARKERS = (
    "MixinApplyError",
    "MixinTransformerError",
    "Failed to start the minecraft server",
    "Failed to reload data packs",
    "Incompatible mods found!",
    "Uncaught exception in thread",
    "Encountered an unexpected exception",
    "Exception stopping the server",
    "Exception closing the level",
    "Failed to unlock level",
)


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--runner", required=True)
    ap.add_argument(
        "--workdir", required=True, help="new directory for the test server"
    )
    ap.add_argument("--log-out", required=True, help="new file for the server log")
    ap.add_argument("--expect-datapack", action="append", default=[])
    ap.add_argument("--timeout", type=int, default=180)
    args = ap.parse_args()

    work = Path(args.workdir)
    work.mkdir(mode=0o700, parents=True)
    (work / "eula.txt").write_text("eula=true\n")
    (work / "server.properties").write_text(
        "\n".join(
            [
                "online-mode=false",
                "server-ip=127.0.0.1",
                "server-port=0",
                "level-type=minecraft\\:flat",
                'generator-settings={"biome":"minecraft:plains","layers":[{"block":"minecraft:grass_block","height":1}]}',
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
        bufsize=0,
    )
    deadline = time.monotonic() + args.timeout
    log = bytearray()
    saw_done = False
    timed_out = False

    try:
        while True:
            remaining = deadline - time.monotonic()
            if remaining <= 0 or not select.select([proc.stdout], [], [], remaining)[0]:
                raise subprocess.TimeoutExpired(args.runner, args.timeout)
            chunk = proc.stdout.read(65536)
            if not chunk:
                break
            start = log.rfind(b"\n") + 1
            log.extend(chunk)
            sys.stdout.buffer.write(chunk)
            if not saw_done and DONE_RE.search(log, start):
                saw_done = True
                try:
                    if args.expect_datapack:
                        proc.stdin.write(b"datapack list enabled\n")
                    proc.stdin.write(b"stop\n")
                except BrokenPipeError:
                    pass
        rc = proc.wait(timeout=max(0, deadline - time.monotonic()))
    except subprocess.TimeoutExpired:
        timed_out = True
        proc.kill()
        rc = proc.wait()

    sys.stdout.buffer.flush()
    with Path(args.log_out).open("xb") as output:
        output.write(log)
    full_log = log.decode(errors="replace")

    errors = []
    if timed_out:
        errors.append(f"server timed out after {args.timeout}s")
    elif not saw_done:
        errors.append("server did not reach Done (...)")
    if rc != 0:
        errors.append(f"server exited with code {rc}")
    errors += [f"fatal marker in log: {m}" for m in FATAL_MARKERS if m in full_log]
    enabled = next(
        (line for line in full_log.splitlines() if " data pack(s) enabled: " in line),
        "",
    )
    errors += [
        f"expected datapack 'file/{dp}' is not enabled"
        for dp in args.expect_datapack
        if f"[file/{dp} (" not in enabled
    ]

    if errors:
        print("smoke test failed:", file=sys.stderr)
        for e in errors:
            print(f"  - {e}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except OSError as error:
        sys.exit(f"smoke test: {error}")
