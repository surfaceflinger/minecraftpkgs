#!/usr/bin/env python3
"""Verify modpack jar dependencies, conflicts, sides, and versions, and emit manifest.json."""

import argparse
import hashlib
import io
import json
import pathlib
import re
import sys
import tomllib
import zipfile

BAD_VERSION_MARKERS = ("${", "-local", ".local", "-snapshot")
SEMVER_RE = re.compile(
    r"^(\d+)(?:\.(\d+))?(?:\.(\d+))?(?:-([0-9A-Za-z.-]*))?(?:\+[0-9A-Za-z.-]+)?$"
)


def parse_semver(ver: str):
    m = SEMVER_RE.match(ver.strip())
    if not m:
        return None
    parts = tuple(int(g or 0) for g in m.group(1, 2, 3))
    n_spec = 1 + (m.group(2) is not None) + (m.group(3) is not None)
    return (parts, m.group(4), n_spec)


def cmp_pre(a, b):
    if a == b:
        return 0
    if a is None:
        return 1
    if b is None:
        return -1
    if a == "":
        return -1
    if b == "":
        return 1
    pa, pb = a.split("."), b.split(".")
    for x, y in zip(pa, pb):
        if x != y:
            if x.isdigit() and y.isdigit():
                return -1 if int(x) < int(y) else 1
            if x.isdigit() != y.isdigit():
                return -1 if x.isdigit() else 1
            return -1 if x < y else 1
    return -1 if len(pa) < len(pb) else 1


def cmp_semver(v1, v2):
    if v1[0] != v2[0]:
        return -1 if v1[0] < v2[0] else 1
    return cmp_pre(v1[1], v2[1])


def match_fabric_atom(ver_str: str, atom: str) -> bool:
    atom = atom.strip()
    if not atom or atom == "*":
        return True
    v = parse_semver(ver_str)
    if v is None:
        return ver_str == atom.lstrip("=")
    if re.search(r"\.[xX*]$", atom):
        nums = [
            int(s) for s in re.sub(r"^[=~^<>]*", "", atom).split(".") if s.isdigit()
        ]
        return v[0][: len(nums)] == tuple(nums)

    m = re.match(r"^(>=|<=|>|<|~|\^|=)\s*(.+)$", atom)
    op, rhs_str = (m.group(1), m.group(2)) if m else ("=", atom)
    rhs = parse_semver(rhs_str)
    if rhs is None:
        return ver_str == rhs_str if op == "=" else True
    c = cmp_semver(v, rhs)
    if op == "=":
        return c == 0
    if op == ">=":
        return c >= 0
    if op == "<=":
        return c <= 0
    if op == ">":
        return c > 0
    if op == "<":
        return c < 0
    maj, min_ = rhs[0][0], rhs[0][1]
    upper = (maj + 1, 0, 0) if op == "^" or rhs[2] == 1 else (maj, min_ + 1, 0)
    return c >= 0 and v[0] < upper


def match_fabric_predicate(ver_str: str, pred) -> bool:
    if isinstance(pred, list):
        return any(match_fabric_predicate(ver_str, p) for p in pred)
    if not isinstance(pred, str):
        return True
    return any(
        all(match_fabric_atom(ver_str, a) for a in branch.split())
        for branch in pred.split("||")
    )


def match_maven_range(ver_str: str, spec: str) -> bool:
    spec = spec.strip()
    if not spec or spec == "*":
        return True
    v = parse_semver(ver_str)
    if v is None:
        return True
    intervals = re.findall(r"[\[(][^\]\)]*[\]\)]", spec)
    if not intervals:
        rhs = parse_semver(spec)
        return True if rhs is None else cmp_semver(v, rhs) >= 0
    for iv in intervals:
        inc_lo, inc_hi, inner = iv[0] == "[", iv[-1] == "]", iv[1:-1]
        if "," not in inner:
            rhs = parse_semver(inner)
            if rhs is not None and cmp_semver(v, rhs) == 0:
                return True
            continue
        lo_s, hi_s = inner.split(",", 1)
        lo = parse_semver(lo_s) if lo_s.strip() else None
        hi = parse_semver(hi_s) if hi_s.strip() else None
        ok_lo = lo is None or (
            cmp_semver(v, lo) >= 0 if inc_lo else cmp_semver(v, lo) > 0
        )
        ok_hi = hi is None or (
            cmp_semver(v, hi) <= 0 if inc_hi else cmp_semver(v, hi) < 0
        )
        if ok_lo and ok_hi:
            return True
    return False


def sha256_file(path: pathlib.Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(65536), b""):
            h.update(chunk)
    return h.hexdigest()


def scan_fabric_jar(zf, label, top_level, mods_out, provided):
    names = zf.namelist()
    if "fabric.mod.json" in names:
        try:
            fm = json.loads(zf.read("fabric.mod.json"), strict=False)
        except Exception as e:
            raise RuntimeError(f"{label}: invalid fabric.mod.json: {e}") from e
        mod_id, ver = fm.get("id"), str(fm.get("version", ""))
        if mod_id:
            provided.setdefault(mod_id, []).append(ver)
            for alias in fm.get("provides", []):
                provided.setdefault(alias, []).append(ver)
            conflicts = dict(fm.get("breaks") or {})
            conflicts.update(fm.get("conflicts") or {})
            env = fm.get("environment", "*")
            mods_out.append(
                {
                    "id": mod_id,
                    "name": fm.get("name", mod_id),
                    "version": ver,
                    "side": env if env in ("client", "server") else "both",
                    "requires": fm.get("depends") or {},
                    "conflicts": conflicts,
                    "conflict_kind": "fabric",
                    "file": label,
                    "top_level": top_level,
                }
            )
        for nested in fm.get("jars", []):
            p = nested.get("file") if isinstance(nested, dict) else None
            if p in names:
                try:
                    with zipfile.ZipFile(io.BytesIO(zf.read(p))) as nzf:
                        scan_fabric_jar(nzf, f"{label}!/{p}", False, mods_out, provided)
                except zipfile.BadZipFile:
                    pass


def scan_neoforge_jar(zf, label, top_level, mods_out, provided):
    names = zf.namelist()
    toml_path = next(
        (
            p
            for p in ("META-INF/neoforge.mods.toml", "META-INF/mods.toml")
            if p in names
        ),
        None,
    )
    if toml_path:
        data = tomllib.loads(zf.read(toml_path).decode("utf-8", "replace"))
        manifest_ver = (
            next(
                (
                    line.split(":", 1)[1].strip()
                    for line in zf.read("META-INF/MANIFEST.MF")
                    .decode("utf-8", "replace")
                    .splitlines()
                    if line.startswith("Implementation-Version:")
                ),
                "",
            )
            if "META-INF/MANIFEST.MF" in names
            else ""
        )
        deps_map = data.get("dependencies", {})
        for mod in data.get("mods", []):
            mod_id, ver = mod.get("modId"), str(mod.get("version", ""))
            if ver == "${file.jarVersion}" and manifest_ver:
                ver = manifest_ver
            if not mod_id:
                continue
            provided.setdefault(mod_id, []).append(ver)
            mods_out.append(
                {
                    "id": mod_id,
                    "name": mod.get("displayName", mod_id),
                    "version": ver,
                    "side": "both",
                    "deps": deps_map.get(mod_id, []),
                    "file": label,
                    "top_level": top_level,
                }
            )
    if "META-INF/jarjar/metadata.json" in names:
        try:
            jj = json.loads(zf.read("META-INF/jarjar/metadata.json"), strict=False)
            for entry in jj.get("jars", []):
                p = entry.get("path")
                if p in names:
                    with zipfile.ZipFile(io.BytesIO(zf.read(p))) as nzf:
                        scan_neoforge_jar(
                            nzf, f"{label}!/{p}", False, mods_out, provided
                        )
        except Exception:
            pass


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--spec", required=True)
    ap.add_argument("--manifest-out", default="")
    args = ap.parse_args()
    spec = json.loads(pathlib.Path(args.spec).read_text())

    loader = spec["loader"]
    is_fabric = loader in ("fabric", "ornithe", "ploceus")
    match_fn = match_fabric_predicate if is_fabric else match_maven_range
    side = spec["side"]
    ignore_missing = set(spec.get("ignoreMissing", []))
    mods_found = []
    provided = {
        "minecraft": [spec["minecraftVersion"]],
        "java": ["25"],
        ("fabricloader" if is_fabric else "neoforge"): [spec["loaderVersion"]],
    }

    if is_fabric and spec.get("loaderDir"):
        for lj in sorted(pathlib.Path(spec["loaderDir"]).glob("fabric-loader-*.jar"))[
            :1
        ]:
            with zipfile.ZipFile(lj) as lzf:
                scan_fabric_jar(lzf, lj.name, False, [], provided)

    manifest_mods = {}
    for entry in spec["packages"]:
        p = pathlib.Path(entry["dir"])
        sub = p / "share" / "java"
        jars = sorted(sub.glob("*.jar")) if sub.is_dir() else [p]
        for jar in jars:
            h = sha256_file(jar)
            before = len(mods_found)
            with zipfile.ZipFile(jar) as zf:
                if is_fabric:
                    scan_fabric_jar(zf, jar.name, True, mods_found, provided)
                else:
                    scan_neoforge_jar(zf, jar.name, True, mods_found, provided)
            for m in mods_found[before:]:
                if m["top_level"]:
                    manifest_mods[m["id"]] = {
                        "name": m["name"],
                        "version": m["version"],
                        "file": jar.name,
                        "sha256": h,
                        "license": entry["license"],
                        "free": entry["free"],
                    }

    manifest_out = args.manifest_out
    if manifest_out:
        sorted_mods = dict(sorted(manifest_mods.items()))
        unfree_mods = [k for k, v in sorted_mods.items() if not v["free"]]
        pathlib.Path(manifest_out).write_text(
            json.dumps(
                {
                    "name": spec["name"],
                    "version": spec["version"],
                    "minecraftVersion": spec["minecraftVersion"],
                    "loader": loader,
                    "loaderVersion": spec["loaderVersion"],
                    "side": side,
                    "free": len(unfree_mods) == 0,
                    "unfreeMods": unfree_mods,
                    "mods": sorted_mods,
                },
                indent=2,
            )
            + "\n"
        )

    if spec.get("noVerify", False):
        return 0

    errors = []
    for m in mods_found:
        if m["top_level"]:
            if any(b in m["version"].lower() for b in BAD_VERSION_MARKERS):
                errors.append(
                    f"{m['file']}: mod '{m['id']}' has non-release/unexpanded version '{m['version']}'"
                )
            if is_fabric and side == "server" and m["side"] == "client":
                errors.append(
                    f"{m['file']}: client-only mod '{m['id']}' included in server pack"
                )
        if is_fabric:
            if side == "server" and m["side"] == "client":
                continue
            for dep_id, pred in m["requires"].items():
                if dep_id in ignore_missing:
                    continue
                vs = provided.get(dep_id, [])
                if not vs:
                    errors.append(
                        f"{m['file']} ({m['id']}): missing required dependency '{dep_id}' ({pred})"
                    )
                elif not any(match_fn(v, pred) for v in vs):
                    errors.append(
                        f"{m['file']} ({m['id']}): requires '{dep_id}' {pred}, found {vs}"
                    )
            for bad_id, pred in m["conflicts"].items():
                vs = provided.get(bad_id, [])
                if any(match_fn(v, pred) for v in vs):
                    errors.append(
                        f"{m['file']} ({m['id']}): breaks/conflicts '{bad_id}' {pred}, found {vs}"
                    )
        else:
            for dep in m["deps"]:
                dep_id = dep.get("modId")
                dep_side = dep.get("side", "BOTH").upper()
                if (
                    not dep_id
                    or dep_id in ignore_missing
                    or (dep_side != "BOTH" and dep_side != side.upper())
                ):
                    continue
                dep_type = dep.get(
                    "type", "required" if dep.get("mandatory") else "optional"
                ).lower()
                rng = dep.get("versionRange", "")
                vs = provided.get(dep_id, [])
                if dep_type == "required":
                    if not vs:
                        errors.append(
                            f"{m['file']} ({m['id']}): missing required dependency '{dep_id}' ({rng})"
                        )
                    elif not any(match_fn(v, rng) for v in vs):
                        errors.append(
                            f"{m['file']} ({m['id']}): requires '{dep_id}' {rng}, found {vs}"
                        )
                elif dep_type == "incompatible" and any(match_fn(v, rng) for v in vs):
                    errors.append(
                        f"{m['file']} ({m['id']}): incompatible with '{dep_id}' {rng}, found {vs}"
                    )

    if errors:
        print(
            f"modpack '{spec['name']}' ({side}) verification failed:", file=sys.stderr
        )
        for e in errors:
            print(f"  - {e}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
