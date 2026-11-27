#!/usr/bin/env python3
"""Offline SDK preflight; never executes plugins. Native engine remains authoritative."""
import argparse, json, re, sys, uuid
from pathlib import Path
from urllib.parse import urlsplit

CATALOG = {a["id"]: a for a in json.loads((Path(__file__).parent / "actions.json").read_text(encoding="utf-8"))["actions"]}

def validate(raw):
    if len(raw) > 2_000_000:
        raise ValueError("File exceeds 2 MB")
    p = json.loads(raw)
    def check(condition, message):
        if not condition:
            raise ValueError(message)
    def valid_uuid(value):
        check(isinstance(value, str), "UUID must be a string")
        uuid.UUID(value)
    def keys(obj, required, allowed):
        check(isinstance(obj, dict), "Expected object")
        check(required <= obj.keys(), "Missing keys: " + str(required - obj.keys()))
        check(obj.keys() <= allowed, "Unknown keys: " + str(obj.keys() - allowed))
    fields = {"format", "schemaVersion", "pluginID", "revision", "author", "workflow"}
    keys(p, fields, fields)
    check(p["format"] == "com.viepn.automation.plugin" and type(p["schemaVersion"]) is int and p["schemaVersion"] == 1, "Unsupported plugin format/schema")
    valid_uuid(p["pluginID"])
    check(type(p["revision"]) is int and 1 <= p["revision"] <= 1_000_000, "Invalid revision")
    check(isinstance(p["author"], str) and len(p["author"]) <= 120, "Invalid author")
    w = p["workflow"]
    keys(w, {"name", "steps"}, {"id", "name", "summary", "steps"})
    if "id" in w: valid_uuid(w["id"])
    check(isinstance(w["name"], str) and bool(w["name"].strip()) and len(w["name"]) <= 120, "Invalid name")
    check(isinstance(w.get("summary", ""), str) and len(w.get("summary", "")) <= 2000, "Invalid summary")
    steps = w["steps"]
    check(isinstance(steps, list) and 1 <= len(steps) <= 50, "Need 1–50 steps")
    ids, approvals = set(), set()
    minimum = "0.2.0"
    for i, s in enumerate(steps):
        keys(s, {"action"}, {"id", "action", "value", "extra"})
        if "id" in s:
            valid_uuid(s["id"])
            sid = uuid.UUID(s["id"])
            check(sid not in ids, f"Step {i+1}: duplicate ID")
            ids.add(sid)
        a = s["action"]
        check(isinstance(a, str) and a in CATALOG, f"Step {i+1}: unsupported action")
        v, e = s.get("value", ""), s.get("extra", "")
        check(all(isinstance(x, str) and len(x) <= 10000 for x in (v, e)), f"Step {i+1}: bad parameters")
        if CATALOG[a]["minimumAppVersion"] == "0.3.0" or "{{var:" in v or "{{var:" in e: minimum = "0.3.0"
        if CATALOG[a]["requiresApproval"]: approvals.add(a)
        if a in ("replace", "splitJoin"): check(bool(v), f"Step {i+1}: empty separator/search")
        if a in ("setVariable", "getVariable"): check(re.fullmatch(r"[A-Za-z0-9_]{1,32}", v) is not None, f"Step {i+1}: invalid variable")
        if a in ("ifContainsSkip", "ifEqualsSkip"): check(re.fullmatch(r"[0-9]+", e) is not None and 1 <= int(e) <= min(49, len(steps)-i-1), f"Step {i+1}: invalid forward skip")
        if a in ("repeatText", "roundNumber") and "{{" not in v: check(re.fullmatch(r"[0-9]+", v) is not None and int(v) <= (100 if a == "repeatText" else 8), f"Step {i+1}: invalid count")
        if a in ("openURL", "httpGet") and "{{input}}" not in v and "{{var:" not in v:
            u = urlsplit(v)
            check(u.scheme.lower() == "https" and bool(u.hostname) and u.username is None and u.password is None, f"Step {i+1}: invalid HTTPS URL")
    return {"name": w["name"], "steps": len(steps), "minimumAppVersion": minimum, "approvals": sorted(approvals)}

if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("plugin", type=Path, nargs="+")
    args = parser.parse_args()
    failed = False
    for f in args.plugin:
        try:
            print(f"{f}: OK {json.dumps(validate(f.read_bytes()), ensure_ascii=False)}")
        except (ValueError, TypeError, KeyError, AttributeError, OSError) as e:
            failed = True
            print(f"{f}: INVALID: {e}", file=sys.stderr)
    sys.exit(1 if failed else 0)
