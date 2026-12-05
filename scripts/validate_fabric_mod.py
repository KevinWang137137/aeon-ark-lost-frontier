#!/usr/bin/env python3
"""Fail-closed validation of Fabric mod metadata before a JAR enters the pack."""
from __future__ import annotations
import argparse
import json
import re
import sys
import zipfile
from pathlib import Path
from packaging.specifiers import SpecifierSet
from packaging.version import InvalidVersion, Version


def normalize_predicate(raw: object) -> SpecifierSet:
    value = str(raw).strip()
    if not value or value == "*":
        return SpecifierSet()
    # Fabric commonly uses space-separated Maven-style comparators.
    value = value.replace(" ", ",")
    value = re.sub(r"(?<![<>=!])(?<!~)=(?!=)", "==", value)
    # Support x wildcards used by some metadata producers.
    m = re.fullmatch(r"(\d+(?:\.\d+)*)\.x", value, re.I)
    if m:
        base = m.group(1)
        parts = base.split(".")
        upper = ".".join(map(str, [int(x) for x in parts[:-1]] + [int(parts[-1]) + 1]))
        return SpecifierSet(f">={base},<{upper}")
    return SpecifierSet(value)


def matches(installed: str, predicate: object) -> bool:
    raw = str(predicate).strip()
    if raw in ("", "*"):
        return True
    # Fabric accepts exact versions without an operator.
    if not re.search(r"(?:^|,|\s)(?:>=|<=|>|<|==|!=|~=)", raw):
        try:
            return Version(installed) == Version(raw)
        except InvalidVersion:
            return installed == raw
    spec = normalize_predicate(raw)
    return spec.contains(Version(installed), prereleases=True)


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
        depends = meta.get("depends") or {}
        for key, installed in (("minecraft", args.minecraft), ("fabricloader", args.loader_version)):
            if key not in depends:
                continue
            predicate = depends[key]
            options = predicate if isinstance(predicate, list) else [predicate]
            if not any(matches(installed, p) for p in options):
                raise ValueError(f"{modid}: depends.{key}={predicate!r} excludes installed {installed}")
        breaks = meta.get("breaks") or {}
        for key, installed in (("minecraft", args.minecraft), ("fabricloader", args.loader_version)):
            if key not in breaks:
                continue
            predicate = breaks[key]
            options = predicate if isinstance(predicate, list) else [predicate]
            if any(matches(installed, p) for p in options):
                raise ValueError(f"{modid}: breaks.{key}={predicate!r} matches installed {installed}")
        print(json.dumps({"ok": True, "id": modid, "version": meta.get("version", "")}))
        return 0
    except Exception as exc:
        print(f"FABRIC_JAR_INCOMPATIBLE: {jar.name}: {exc}", file=sys.stderr)
        return 2


if __name__ == "__main__":
    raise SystemExit(main())
