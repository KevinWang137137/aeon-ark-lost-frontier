#!/usr/bin/env python3
"""Fail-closed validation of Fabric mod metadata before a JAR enters the pack."""
from __future__ import annotations
import argparse
import json
import re
import sys
import zipfile
from pathlib import Path
from packaging.version import InvalidVersion, Version


def version(value: str) -> Version:
    value = str(value).strip()
    # Fabric/Maven ranges may use a trailing dash to include prereleases.
    value = re.sub(r"^(\d+(?:\.\d+)*?)-$", r"\1.dev0", value)
    # Normalize abbreviated Minecraft versions (26.3 -> 26.3.0).
    m = re.fullmatch(r"(\d+(?:\.\d+){0,1})", value)
    if m:
        value += ".0" if value.count(".") == 1 else ".0.0"
    return Version(value)


def upper_tilde(base: Version) -> Version:
    release = list(base.release)
    if len(release) < 2:
        release += [0] * (2 - len(release))
    release[1] += 1
    return Version(".".join(map(str, release[:2] + [0])))


def matches(installed: str, predicate: object) -> bool:
    raw = str(predicate).strip()
    if raw in ("", "*"):
        return True
    current = version(installed)
    # Fabric's ~26.3 / ~26.3- means the 26.3 minor line, including its
    # prereleases. 26.3.x is an equivalent wildcard form.
    m = re.fullmatch(r"~(\d+(?:\.\d+)?)-?", raw)
    if m:
        base = version(m.group(1))
        return base <= current < upper_tilde(base)
    m = re.fullmatch(r"(\d+(?:\.\d+)?)\.x", raw, re.I)
    if m:
        base = version(m.group(1))
        return base <= current < upper_tilde(base)
    # Handle conjunctions of comparator clauses. Fabric metadata commonly
    # separates clauses with spaces; comma-separated clauses are also accepted.
    clauses = [x for x in re.split(r"[ ,]+", raw) if x]
    for clause in clauses:
        m = re.fullmatch(r"(>=|<=|>|<|==|!=|=)?(.+)", clause)
        if not m:
            raise ValueError(f"unsupported version predicate: {raw!r}")
        op, rhs_text = m.groups()
        rhs = version(rhs_text)
        op = op or "=="
        ok = {
            ">=": current >= rhs, "<=": current <= rhs,
            ">": current > rhs, "<": current < rhs,
            "==": current == rhs, "=": current == rhs,
            "!=": current != rhs,
        }[op]
        if not ok:
            return False
    return True


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--jar", required=True)
    ap.add_argument("--minecraft", required=True)
    ap.add_argument("--loader-version", required=True)
    args = ap.parse_args()
    jar = Path(args.jar)
    try:
        with zipfile.ZipFile(jar) as zf:
            names = [n for n in zf.namelist() if n == "fabric.mod.json"]
            if len(names) != 1:
                raise ValueError(f"expected one root fabric.mod.json, found {len(names)}")
            meta = json.loads(zf.read(names[0]).decode("utf-8"))
        modid = meta.get("id", "<unknown>")
        for section, invert in (("depends", False), ("breaks", True)):
            declarations = meta.get(section) or {}
            for key, installed in (("minecraft", args.minecraft), ("fabricloader", args.loader_version)):
                if key not in declarations:
                    continue
                predicate = declarations[key]
                alternatives = predicate if isinstance(predicate, list) else [predicate]
                matched = any(matches(installed, p) for p in alternatives)
                if (section == "depends" and not matched) or (section == "breaks" and matched):
                    raise ValueError(f"{modid}: {section}.{key}={predicate!r} conflicts with installed {installed}")
        print(json.dumps({"ok": True, "id": modid, "version": meta.get("version", "")}))
        return 0
    except Exception as exc:
        print(f"FABRIC_JAR_INCOMPATIBLE: {jar.name}: {exc}", file=sys.stderr)
        return 2


if __name__ == "__main__":
    raise SystemExit(main())
