#!/usr/bin/env python3
"""Fail-closed pack-wide Fabric dependency and conflict audit."""
from __future__ import annotations
import argparse, io, json, re, sys, zipfile
from pathlib import Path
from packaging.version import Version

def ver(value: object) -> Version:
    s=str(value).strip()
    s=re.sub(r"^(\d+(?:\.\d+)*?)-$",r"\1.dev0",s)
    if re.fullmatch(r"\d+\.\d+",s): s += ".0"
    return Version(s)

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
    m=re.fullmatch(r"~(\d+(?:\.\d+)?)-?",raw)
    if m:
        base=ver(m.group(1)); return base<=cur<upper(base)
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

def read_metadata(blob: bytes, origin: str, found: dict, errors: list) -> None:
    try:
        with zipfile.ZipFile(io.BytesIO(blob)) as z:
            if "fabric.mod.json" in z.namelist():
                meta=json.loads(z.read("fabric.mod.json").decode("utf-8"))
                mid=str(meta["id"]); version=str(meta.get("version",""))
                if mid in found:
                    errors.append(f"duplicate mod id {mid}: {found[mid]['file']} and {origin}")
                else:
                    found[mid]={"version":version,"file":origin,"meta":meta}
            for name in z.namelist():
                if name.startswith("META-INF/") or not name.endswith(".jar"): continue
                read_metadata(z.read(name),origin+"!/"+name,found,errors)
    except Exception as e:
        errors.append(f"{origin}: cannot read Fabric metadata: {e}")

def main() -> int:
    ap=argparse.ArgumentParser()
    ap.add_argument("--mods",required=True); ap.add_argument("--minecraft",required=True); ap.add_argument("--loader-version",required=True)
    a=ap.parse_args(); mods={}; errors=[]
    for path in sorted(Path(a.mods).glob("*.jar")):
        read_metadata(path.read_bytes(),path.name,mods,errors)
    builtins={"minecraft":a.minecraft,"fabricloader":a.loader_version}
    for mid,item in mods.items():
        for section in ("depends","breaks"):
            for dep,pred in (item["meta"].get(section) or {}).items():
                if dep=="java": continue
                installed=builtins.get(dep)
                if installed is None and dep in mods: installed=mods[dep]["version"]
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
    print(json.dumps({"ok":True,"minecraft":a.minecraft,"loader":a.loader_version,"mod_count":len(mods),"checked":"all Fabric depends/breaks declarations including nested JARs"},ensure_ascii=False))
    return 0
if __name__=="__main__": raise SystemExit(main())
