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

# Built-in virtual mods provided by the runtime / loader
FABRIC_BUILTINS = {"minecraft", "fabricloader", "java"}
NEOFORGE_BUILTINS = {"minecraft", "neoforge", "forge", "java"}
BAD_VERSION_MARKERS = ("${", "-local", ".local", "-snapshot")

SEMVER_RE = re.compile(
    r"^(?P<major>\d+)(?:\.(?P<minor>\d+))?(?:\.(?P<patch>\d+))?"
    r"(?:-(?P<pre>[0-9A-Za-z.-]*))?(?:\+(?P<build>[0-9A-Za-z.-]+))?$"
)


def parse_semver(ver: str):
    m = SEMVER_RE.match(ver.strip())
    if not m:
        return None
    major = int(m.group("major"))
    minor = int(m.group("minor")) if m.group("minor") is not None else 0
    patch = int(m.group("patch")) if m.group("patch") is not None else 0
    pre = m.group("pre")
    parts = [major, minor, patch]
    # Count how many numeric components were explicitly specified
    n_spec = 1 + (m.group("minor") is not None) + (m.group("patch") is not None)
    return (tuple(parts), pre, n_spec)


def cmp_pre(a, b):
    if a == b:
        return 0
    if a is None:
        return 1  # release > prerelease
    if b is None:
        return -1
    if a == "":
        return -1  # empty prerelease (e.g. 4.0.0-) < any prerelease
    if b == "":
        return 1
    pa = a.split(".")
    pb = b.split(".")
    for x, y in zip(pa, pb):
        if x == y:
            continue
        xi, yi = x.isdigit(), y.isdigit()
        if xi and yi:
            return -1 if int(x) < int(y) else 1
        if xi != yi:
            return -1 if xi else 1
        return -1 if x < y else 1
    return -1 if len(pa) < len(pb) else 1


def cmp_semver(v1, v2):
    p1, pre1, _ = v1
    p2, pre2, _ = v2
    if p1 != p2:
        return -1 if p1 < p2 else 1
    return cmp_pre(pre1, pre2)


def match_fabric_atom(ver_str: str, atom: str) -> bool:
    atom = atom.strip()
    if not atom or atom == "*":
        return True
    v = parse_semver(ver_str)
    if v is None:
        # Non-SemVer fallback: exact match only
        return ver_str == atom.lstrip("=")

    # Wildcard forms like 1.x, 1.2.x, 26.3.*
    if re.search(r"\.[xX*]$", atom):
        prefix = re.sub(r"^[=~^<>]*", "", atom)
        segs = prefix.split(".")
        nums = [int(s) for s in segs if s.isdigit()]
        return v[0][: len(nums)] == tuple(nums)

    for op in (">=", "<=", ">", "<", "~", "^", "="):
        if atom.startswith(op):
            rhs_str = atom[len(op) :].strip()
            rhs = parse_semver(rhs_str)
            if rhs is None:
                return ver_str == rhs_str if op == "=" else True
            if op == "=":
                return cmp_semver(v, rhs) == 0
            if op == ">=":
                return cmp_semver(v, rhs) >= 0
            if op == "<=":
                return cmp_semver(v, rhs) <= 0
            if op == ">":
                return cmp_semver(v, rhs) > 0
            if op == "<":
                return cmp_semver(v, rhs) < 0
            if op == "~":
                # Fabric SemVer ~: >= rhs and < next minor (or next major if only major given)
                if cmp_semver(v, rhs) < 0:
                    return False
                maj, min_, _ = rhs[0]
                upper = (maj + 1, 0, 0) if rhs[2] == 1 else (maj, min_ + 1, 0)
                return v[0] < upper
            if op == "^":
                # Fabric SemVer ^: >= rhs and < next major (Fabric treats ^ as same-major even for 0.x)
                if cmp_semver(v, rhs) < 0:
                    return False
                maj = rhs[0][0]
                return v[0] < (maj + 1, 0, 0)

    rhs = parse_semver(atom)
    if rhs is None:
        return ver_str == atom
    return cmp_semver(v, rhs) == 0


def match_fabric_predicate(ver_str: str, pred) -> bool:
    if isinstance(pred, list):
        return any(match_fabric_predicate(ver_str, p) for p in pred)
    if not isinstance(pred, str):
        return True
    # Space-separated AND clauses; also handle || OR clauses
    for or_branch in pred.split("||"):
        atoms = [a for a in or_branch.strip().split() if a]
        if all(match_fabric_atom(ver_str, a) for a in atoms):
            return True
    return False


def match_maven_range(ver_str: str, spec: str) -> bool:
    spec = spec.strip()
    if not spec or spec == "*":
        return True
    v = parse_semver(ver_str)
    if v is None:
        return True
    # Comma-separated intervals like [1.0,2.0) or [1.0,) or [1.0]
    intervals = re.findall(r"[\[(][^\]\)]*[\]\)]", spec)
    if not intervals:
        rhs = parse_semver(spec)
        return True if rhs is None else cmp_semver(v, rhs) >= 0
    for iv in intervals:
        inc_lo = iv[0] == "["
        inc_hi = iv[-1] == "]"
        inner = iv[1:-1]
        if "," not in inner:
            rhs = parse_semver(inner)
            if rhs is not None and cmp_semver(v, rhs) == 0:
                return True
            continue
        lo_s, hi_s = inner.split(",", 1)
        ok = True
        if lo_s.strip():
            lo = parse_semver(lo_s)
            if lo is not None:
                c = cmp_semver(v, lo)
                ok = ok and (c >= 0 if inc_lo else c > 0)
        if hi_s.strip():
            hi = parse_semver(hi_s)
            if hi is not None:
                c = cmp_semver(v, hi)
                ok = ok and (c <= 0 if inc_hi else c < 0)
        if ok:
            return True
    return False


def sha256_file(path: pathlib.Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(65536), b""):
            h.update(chunk)
    return h.hexdigest()


def scan_fabric_jar(
    zf: zipfile.ZipFile, filename: str, top_level: bool, mods_out: list, provided: dict
):
    if "fabric.mod.json" in zf.namelist():
        try:
            fm = json.loads(zf.read("fabric.mod.json"), strict=False)
        except Exception as e:
            raise RuntimeError(f"{filename}: invalid fabric.mod.json: {e}") from e

        mod_id = fm.get("id")
        ver = str(fm.get("version", ""))
        if mod_id:
            provided.setdefault(mod_id, []).append(ver)
            for alias in fm.get("provides", []):
                provided.setdefault(alias, []).append(ver)
            mods_out.append(
                {
                    "id": mod_id,
                    "name": fm.get("name", mod_id),
                    "version": ver,
                    "environment": fm.get("environment", "*"),
                    "depends": fm.get("depends", {}),
                    "breaks": fm.get("breaks", {}),
                    "conflicts": fm.get("conflicts", {}),
                    "file": filename,
                    "top_level": top_level,
                }
            )

        for nested in fm.get("jars", []):
            nested_path = nested.get("file") if isinstance(nested, dict) else None
            if nested_path and nested_path in zf.namelist():
                try:
                    with zipfile.ZipFile(io.BytesIO(zf.read(nested_path))) as nzf:
                        scan_fabric_jar(
                            nzf, f"{filename}!/{nested_path}", False, mods_out, provided
                        )
                except zipfile.BadZipFile:
                    pass


def scan_neoforge_jar(
    zf: zipfile.ZipFile, filename: str, top_level: bool, mods_out: list, provided: dict
):
    toml_path = None
    for cand in ("META-INF/neoforge.mods.toml", "META-INF/mods.toml"):
        if cand in zf.namelist():
            toml_path = cand
            break
    if toml_path:
        data = tomllib.loads(zf.read(toml_path).decode("utf-8", "replace"))
        manifest_ver = None
        if "META-INF/MANIFEST.MF" in zf.namelist():
            for line in (
                zf.read("META-INF/MANIFEST.MF").decode("utf-8", "replace").splitlines()
            ):
                if line.startswith("Implementation-Version:"):
                    manifest_ver = line.split(":", 1)[1].strip()
                    break
        deps_map = data.get("dependencies", {})
        for mod in data.get("mods", []):
            mod_id = mod.get("modId")
            ver = str(mod.get("version", ""))
            if ver == "${file.jarVersion}" and manifest_ver:
                ver = manifest_ver
            if mod_id:
                provided.setdefault(mod_id, []).append(ver)
                mods_out.append(
                    {
                        "id": mod_id,
                        "name": mod.get("displayName", mod_id),
                        "version": ver,
                        "deps": deps_map.get(mod_id, []),
                        "file": filename,
                        "top_level": top_level,
                    }
                )

    if "META-INF/jarjar/metadata.json" in zf.namelist():
        try:
            jj = json.loads(zf.read("META-INF/jarjar/metadata.json"), strict=False)
            for entry in jj.get("jars", []):
                p = entry.get("path")
                if p and p in zf.namelist():
                    with zipfile.ZipFile(io.BytesIO(zf.read(p))) as nzf:
                        scan_neoforge_jar(
                            nzf, f"{filename}!/{p}", False, mods_out, provided
                        )
        except Exception:
            pass


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--mods-dir", required=True)
    ap.add_argument("--loader", required=True)
    ap.add_argument("--loader-version", required=True)
    ap.add_argument("--loader-jar", default="")
    ap.add_argument("--mc-version", required=True)
    ap.add_argument("--side", required=True, choices=["client", "server"])
    ap.add_argument("--name", required=True)
    ap.add_argument("--version", required=True)
    ap.add_argument("--java-version", default="25")
    ap.add_argument("--ignore-missing", action="append", default=[])
    ap.add_argument("--licenses", default="")
    ap.add_argument("--manifest-out", default="")
    ap.add_argument("--no-verify", action="store_true")
    args = ap.parse_args()

    licenses: dict[str, tuple[str, bool]] = {}
    if args.licenses and pathlib.Path(args.licenses).is_file():
        for line in pathlib.Path(args.licenses).read_text().splitlines():
            parts = line.split("\t")
            if len(parts) == 3:
                licenses[parts[0]] = (parts[1], parts[2] == "true")

    mods_dir = pathlib.Path(args.mods_dir)
    ignore_missing = set(args.ignore_missing)
    mods_found = []
    provided: dict[str, list[str]] = {
        "minecraft": [args.mc_version],
        "java": [args.java_version],
    }

    if args.loader in ("fabric", "ornithe", "ploceus"):
        provided["fabricloader"] = [args.loader_version]
        # Include nested jars bundled inside our fabric-loader jar (e.g. mixinextras)
        if args.loader_jar and pathlib.Path(args.loader_jar).is_file():
            with zipfile.ZipFile(args.loader_jar) as lzf:
                scan_fabric_jar(
                    lzf, pathlib.Path(args.loader_jar).name, False, [], provided
                )
    elif args.loader == "neoforge":
        provided["neoforge"] = [args.loader_version]

    manifest_mods = {}
    for jar in sorted(mods_dir.glob("*.jar")):
        h = sha256_file(jar)
        before = len(mods_found)
        with zipfile.ZipFile(jar) as zf:
            if args.loader in ("fabric", "ornithe", "ploceus"):
                scan_fabric_jar(zf, jar.name, True, mods_found, provided)
            elif args.loader == "neoforge":
                scan_neoforge_jar(zf, jar.name, True, mods_found, provided)
        for m in mods_found[before:]:
            if m["top_level"]:
                lic_name, lic_free = licenses.get(jar.name, ("unknown", True))
                manifest_mods[m["id"]] = {
                    "name": m["name"],
                    "version": m["version"],
                    "file": jar.name,
                    "sha256": h,
                    "license": lic_name,
                    "free": lic_free,
                }

    if args.manifest_out:
        sorted_mods = dict(sorted(manifest_mods.items()))
        unfree_mods = [mid for mid, info in sorted_mods.items() if not info["free"]]
        manifest = {
            "name": args.name,
            "version": args.version,
            "minecraftVersion": args.mc_version,
            "loader": args.loader,
            "loaderVersion": args.loader_version,
            "side": args.side,
            "free": len(unfree_mods) == 0,
            "unfreeMods": unfree_mods,
            "mods": sorted_mods,
        }
        pathlib.Path(args.manifest_out).write_text(
            json.dumps(manifest, indent=2) + "\n"
        )

    if args.no_verify:
        return 0

    errors = []
    if args.loader in ("fabric", "ornithe", "ploceus"):
        for m in mods_found:
            if m["top_level"]:
                lv = m["version"].lower()
                if any(b in lv for b in BAD_VERSION_MARKERS):
                    errors.append(
                        f"{m['file']}: mod '{m['id']}' has non-release/unexpanded version '{m['version']}'"
                    )
                if args.side == "server" and m["environment"] == "client":
                    errors.append(
                        f"{m['file']}: client-only mod '{m['id']}' included in server pack"
                    )
            # Check dependencies for top-level mods and nested mods matching current side
            if args.side == "server" and m["environment"] == "client":
                continue
            for dep_id, pred in (m.get("depends") or {}).items():
                if dep_id in ignore_missing:
                    continue
                if dep_id not in provided:
                    errors.append(
                        f"{m['file']} ({m['id']}): missing required dependency '{dep_id}' ({pred})"
                    )
                elif not any(match_fabric_predicate(v, pred) for v in provided[dep_id]):
                    errors.append(
                        f"{m['file']} ({m['id']}): requires '{dep_id}' {pred}, found {provided[dep_id]}"
                    )
            for field in ("breaks", "conflicts"):
                for bad_id, pred in (m.get(field) or {}).items():
                    if bad_id in provided and any(
                        match_fabric_predicate(v, pred) for v in provided[bad_id]
                    ):
                        errors.append(
                            f"{m['file']} ({m['id']}): {field} '{bad_id}' {pred}, found {provided[bad_id]}"
                        )
    elif args.loader == "neoforge":
        for m in mods_found:
            if m["top_level"]:
                lv = m["version"].lower()
                if any(b in lv for b in BAD_VERSION_MARKERS):
                    errors.append(
                        f"{m['file']}: mod '{m['id']}' has non-release/unexpanded version '{m['version']}'"
                    )
            for dep in m.get("deps", []):
                dep_id = dep.get("modId")
                if not dep_id or dep_id in ignore_missing:
                    continue
                dep_side = dep.get("side", "BOTH").upper()
                if dep_side != "BOTH" and dep_side != args.side.upper():
                    continue
                dep_type = dep.get(
                    "type", "required" if dep.get("mandatory") else "optional"
                ).lower()
                rng = dep.get("versionRange", "")
                if dep_type == "required":
                    if dep_id not in provided:
                        errors.append(
                            f"{m['file']} ({m['id']}): missing required dependency '{dep_id}' ({rng})"
                        )
                    elif not any(match_maven_range(v, rng) for v in provided[dep_id]):
                        errors.append(
                            f"{m['file']} ({m['id']}): requires '{dep_id}' {rng}, found {provided[dep_id]}"
                        )
                elif dep_type == "incompatible":
                    if dep_id in provided and any(
                        match_maven_range(v, rng) for v in provided[dep_id]
                    ):
                        errors.append(
                            f"{m['file']} ({m['id']}): incompatible with '{dep_id}' {rng}, found {provided[dep_id]}"
                        )

    if errors:
        print(
            f"modpack '{args.name}' ({args.side}) verification failed:", file=sys.stderr
        )
        for e in errors:
            print(f"  - {e}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
