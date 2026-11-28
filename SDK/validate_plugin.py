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
    check(p["format"] == "com.viepn.automation.plugin" and type(p["schemaVersion"]) is int and p["schemaVersion"] in (1, 2, 3), "Unsupported plugin format/schema")
    valid_uuid(p["pluginID"])
    check(type(p["revision"]) is int and 1 <= p["revision"] <= 1_000_000, "Invalid revision")
    check(isinstance(p["author"], str) and len(p["author"]) <= 120, "Invalid author")
    w = p["workflow"]
    keys(w, {"name", "steps"}, {"id", "name", "summary", "steps", "form", "appearance"})
    if "id" in w: valid_uuid(w["id"])
    check(isinstance(w["name"], str) and bool(w["name"].strip()) and len(w["name"]) <= 120, "Invalid name")
    check(isinstance(w.get("summary", ""), str) and len(w.get("summary", "")) <= 2000, "Invalid summary")
    steps = w["steps"]
    check(isinstance(steps, list) and 1 <= len(steps) <= 50, "Need 1–50 steps")
    ids, approvals = set(), set()
    minimum = {1:"0.2.0",2:"0.4.0",3:"0.5.0"}[p["schemaVersion"]]
    if "form" in w:
        check(p["schemaVersion"] >= 2, "Form requires schema 2 or 3")
        f = w["form"]
        keys(f, {"title","fields"}, {"title","buttonTitle","fields"})
        check(isinstance(f["title"], str) and 1 <= len(f["title"]) <= 100, "Invalid form title")
        check(isinstance(f.get("buttonTitle",""), str) and len(f.get("buttonTitle","")) <= 40, "Invalid button title")
        check(isinstance(f["fields"], list) and 1 <= len(f["fields"]) <= 12, "Need 1–12 fields")
        names = set()
        for field in f["fields"]:
            keys(field, {"key","label","kind"}, {"key","label","kind","defaultValue","options","required"})
            key = field["key"]
            check(isinstance(key,str) and re.fullmatch(r"[A-Za-z0-9_]{1,32}",key) and key not in names, "Invalid/duplicate form key")
            names.add(key)
            check(isinstance(field["label"],str) and bool(field["label"].strip()) and len(field["label"]) <= 80, "Invalid field label")
            kind = field["kind"]
            check(kind in ("text","multiline","number","toggle","choice"), "Invalid field kind")
            check(type(field.get("required",False)) is bool, "required must be boolean")
            default = field.get("defaultValue","")
            check(isinstance(default,str) and len(default)<=2000, "Invalid default")
            if kind=="choice":
                options=field.get("options")
                check(isinstance(options,list) and 1<=len(options)<=20 and all(isinstance(x,str) and 1<=len(x)<=80 for x in options) and len(set(options))==len(options), "Invalid options")
                check("defaultValue" not in field or default in options, "Invalid choice default")
            else:
                check("options" not in field, "Only choice supports options")
            if default and kind=="toggle": check(default in ("true","false"), "Invalid toggle default")
            if default and kind=="number":
                import math
                check(math.isfinite(float(default)), "Invalid numeric default")
    if "appearance" in w:
        check(p["schemaVersion"] == 3, "Appearance requires schema 3")
        a=w["appearance"]
        keys(a,{"theme","icon"},{"theme","icon","subtitle","dashboard"})
        check(a["theme"] in ("midnight","ocean","jade","rose","amber","violet"), "Invalid theme")
        check(a["icon"] in ("bolt","wallet","notebook","checklist","camera","chart","heart","sparkles"), "Invalid icon")
        check(isinstance(a.get("subtitle",""),str) and len(a.get("subtitle",""))<=180,"Invalid subtitle")
        if "dashboard" in a:
            d=a["dashboard"]
            keys(d,{"collection"},{"collection","amountField","amountLabel"})
            check(isinstance(d["collection"],str) and re.fullmatch(r"[A-Za-z0-9_]{1,32}",d["collection"]), "Invalid collection")
            if "amountField" in d: check(isinstance(d["amountField"],str) and re.fullmatch(r"[A-Za-z0-9_]{1,32}",d["amountField"]), "Invalid amount field")
            check(isinstance(d.get("amountLabel",""),str) and len(d.get("amountLabel",""))<=40,"Invalid amount label")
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
        if CATALOG[a]["minimumAppVersion"] == "0.6.0": minimum = "0.6.0"
        elif CATALOG[a]["minimumAppVersion"] == "0.5.0" and minimum != "0.6.0": minimum = "0.5.0"
        elif CATALOG[a]["minimumAppVersion"] == "0.4.0" and minimum not in ("0.5.0","0.6.0"): minimum = "0.4.0"
        elif minimum == "0.2.0" and (CATALOG[a]["minimumAppVersion"] == "0.3.0" or "{{var:" in v or "{{var:" in e): minimum = "0.3.0"
        if a in ("dbAppend","dbList","dbCount","dbSum","dbLatest"):
            check(p["schemaVersion"] == 3, "Database actions require schema 3")
            check(re.fullmatch(r"[A-Za-z0-9_]{1,32}",v), f"Step {i+1}: invalid collection")
            if a=="dbSum": check(re.fullmatch(r"[A-Za-z0-9_]{1,32}",e), f"Step {i+1}: invalid field")
        if a in ("regexMatch","regexReplace"):
            check(0 < len(v.encode("utf-8")) <= 256, f"Step {i+1}: regex max 256 bytes")
            # Preflight subset mirrors the native parser. ICU syntax remains authoritative.
            j, in_class, repeatable, budget = 0, False, False, 1
            while j < len(v):
                c = v[j]
                if c == "\\":
                    j += 1
                    check(j < len(v) and v[j] not in "0123456789kgpPQExXuUN", "Unsupported regex escape")
                    if not in_class: repeatable = True
                elif in_class:
                    if c == "]": in_class, repeatable = False, True
                    elif c == "[": raise ValueError("Nested character class")
                elif c == "[":
                    in_class, repeatable = True, False
                elif c == "(":
                    repeatable = False
                    if v[j:].startswith("(?i)"): j += 3
                    elif v[j:].startswith("(?:"): j += 2
                    elif v[j:].startswith("(?"): raise ValueError("Unsupported regex group")
                elif c in ")|^$": repeatable = False
                elif c in "*+": raise ValueError("Unbounded regex repetition")
                elif c == "?":
                    check(repeatable, "Cannot repeat group")
                    budget *= 2
                    repeatable = False
                elif c == "{":
                    m = re.match(r"\{([0-9]+)(?:,([0-9]+))?\}",v[j:])
                    check(repeatable and m is not None, "Invalid bounded repeat")
                    lo, hi = int(m[1]), int(m[2] or m[1])
                    check(0 <= lo <= hi <= 64, "Regex repeat max 64")
                    budget *= hi-lo+1
                    j += len(m[0])-1
                    repeatable = False
                elif c == "}": raise ValueError("Unmatched brace")
                else: repeatable = True
                check(budget <= 4096, "Regex repeat budget")
                j += 1
            check(not in_class, "Unclosed regex class")
            re.compile(v)
            if a == "regexMatch": check(e in ("","0","1","2","3","4","5","6","7","8","9"), "Capture index 0–9")
        if a == "speakText": check(v in ("","vi-VN","en-US"), "Unsupported voice language")
        if a == "jumpForward": check(re.fullmatch(r"[0-9]+",v) is not None and 1 <= int(v) <= min(49,len(steps)-i-1), f"Step {i+1}: invalid jump")
        if a == "mapLines": check(v in ("trim","uppercase","lowercase","removeEmpty"), f"Step {i+1}: unsupported line action")
        if a == "callPlugin": valid_uuid(v)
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
