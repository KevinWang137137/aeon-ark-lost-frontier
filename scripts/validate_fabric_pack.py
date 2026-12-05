#!/usr/bin/env python3
"""Fail-closed pack-wide Fabric dependency and conflict audit."""
from __future__ import annotations
import argparse, io, json, re, sys, zipfile
from pathlib import Path
from packaging.version import Version, InvalidVersion

def ver(value: object) -> Version:
    s=str(value).strip().lstrip("v").split("+",1)[0]
    # Fabric/Maven metadata occasionally uses loader labels or old alpha tags.
    s=re.sub(r"-(fabric|quilt|neoforge|forge)$","",s,flags=re.I)
    s=re.sub(r"^(\d+(?:\.\d+)*?)-$",r"\1.dev0",s)
    m=re.fullmatch(r"(\d+(?:\.\d+)+)-(\d+(?:\.\d+)+)",s)
    if m: s=m.group(1)+"."+m.group(2)
    # Legacy Minecraft alpha dependency floors are safely below modern releases.
    if re.fullmatch(r"\d+(?:\.\d+)*-alpha(?:[.-].*)?",s,re.I):
        s=re.match(r"\d+(?:\.\d+)*",s).group(0)+".0a0"
    if re.fullmatch(r"\d+\.\d+",s): s += ".0"
    try: return Version(s)
    except InvalidVersion:
        # Version predicates sometimes append a platform suffix after a numeric base.
        m=re.match(r"^(\d+(?:\.\d+)+(?:[-.]\d+)*)",s)
        if m: return Version(m.group(1))
        raise

def upper(base: Version) -> Version:
    r=list(base.release)
    while len(r)<2: r.append(0)
    r[1]+=1
    return Version(".".join(map(str,r[:2]+[0])))

def match(current: str, predicate: object) -> bool:
    if isinstance(predicate,list): return any(match(current,p) for p in predicate)
    raw=str(predicate).strip()
    if raw in ("","*"): return True
    cur=ver(current)
    m=re.fullmatch(r"([~^])(\d+(?:\.\d+){0,2})(?:\+[^ ]+)?-?",raw)
    if m:
        base=ver(m.group(2))
        if m.group(1)=="~": return base<=cur<upper(base)
        parts=list(base.release)
        index=next((i for i,x in enumerate(parts) if x),len(parts)-1)
        ceiling=parts[:index+1]; ceiling[index]+=1
        ceiling += [0] * max(0,2-len(ceiling))
        return base<=cur<Version(".".join(map(str,ceiling)))
    m=re.fullmatch(r"(\d+(?:\.\d+)?)\.x",raw,re.I)
    if m:
        base=ver(m.group(1)); return base<=cur<upper(base)
    for clause in filter(None,re.split(r"[ ,]+",raw)):
        m=re.fullmatch(r"(>=|<=|>|<|==|!=|=)?(.+)",clause)
        if not m: raise ValueError(f"unsupported predicate {raw!r}")
        op,rhs=m.groups(); rhs=ver(rhs); op=op or "=="
        ok={">=":cur>=rhs,"<=":cur<=rhs,">":cur>rhs,"<":cur<rhs,"==":cur==rhs,"=":cur==rhs,"!=":cur!=rhs}[op]
        if not ok: return False
    return True

def read_metadata(blob: bytes, origin: str, found: dict, errors: list, depth: int=0) -> None:
    if depth>8:
        errors.append(f"{origin}: nested JAR depth exceeds 8")
        return
    try:
        with zipfile.ZipFile(io.BytesIO(blob)) as z:
            if "fabric.mod.json" in z.namelist():
                meta=json.loads(z.read("fabric.mod.json").decode("utf-8"))
                mid=str(meta["id"]); version=str(meta.get("version",""))
                nested="!/" in origin
                previous=found.get(mid)
                candidate={"version":version,"file":origin,"meta":meta,"nested":nested}
                if previous is None:
                    found[mid]=candidate
                elif previous["nested"] and not nested:
                    found[mid]=candidate
                elif previous["nested"] and nested:
                    # Nested jars are isolated embedded libraries. Keep the newest
                    # declared version for dependency-range checks; do not report
                    # bundled copies as duplicate top-level mods.
                    try:
                        if ver(version)>ver(previous["version"]): found[mid]=candidate
                    except Exception:
                        pass
                elif not previous["nested"] and not nested and previous["version"]!=version:
                    errors.append(f"duplicate top-level mod id {mid}: {previous['version']} ({previous['file']}) and {version} ({origin})")
            for name in z.namelist():
                if name.lower().endswith(".jar"):
                    read_metadata(z.read(name),origin+"!/"+name,found,errors,depth+1)
    except Exception as e:
        errors.append(f"{origin}: cannot read Fabric metadata: {e}")

def main() -> int:
    ap=argparse.ArgumentParser()
    ap.add_argument("--mods",required=True); ap.add_argument("--minecraft",required=True); ap.add_argument("--loader-version",required=True)
    a=ap.parse_args(); mods={}; errors=[]
    for path in sorted(Path(a.mods).glob("*.jar")):
        read_metadata(path.read_bytes(),path.name,mods,errors)
    builtins={"minecraft":a.minecraft,"fabricloader":a.loader_version}
    # Fabric mod IDs differ between loader metadata and dependency aliases used
    # by several projects. Resolve known library aliases to their canonical IDs.
    aliases={"cloth-config2":"cloth-config","balm-fabric":"balm"}
    for mid,item in mods.items():
        for section in ("depends","breaks"):
            for dep,pred in (item["meta"].get(section) or {}).items():
                if dep=="java": continue
                canonical=aliases.get(dep,dep)
                installed=builtins.get(dep)
                if installed is None:
                    installed=builtins.get(canonical)
                if installed is None and canonical in mods:
                    installed=mods[canonical]["version"]
                if section=="depends":
                    if installed is None:
                        errors.append(f"{mid} {item['version']} ({item['file']}) requires missing {dep} {pred}")
                    else:
                        try:
                            if not match(installed,pred): errors.append(f"{mid} {item['version']} requires {dep} {pred}, installed {installed}")
                        except Exception as e: errors.append(f"{mid}: cannot evaluate depends.{dep}={pred!r}: {e}")
                elif installed is not None:
                    try:
                        if match(installed,pred): errors.append(f"{mid} {item['version']} breaks {dep} {pred}; installed {installed}")
                    except Exception as e: errors.append(f"{mid}: cannot evaluate breaks.{dep}={pred!r}: {e}")
    if errors:
        print(f"FABRIC_PACK_AUDIT_FAILED: {len(errors)} issue(s)",file=sys.stderr)
        for e in errors: print(" - "+e,file=sys.stderr)
        return 2
    print(json.dumps({"ok":True,"minecraft":a.minecraft,"loader":a.loader_version,"mod_count":len(mods),"checked":"top-level mods and embedded nested dependencies"},ensure_ascii=False))
    return 0
if __name__=="__main__": raise SystemExit(main())
