#!/usr/bin/env python3
"""Checks the translation tables (Sources/MochiTime/Strings/{Zh,Ko,Ja,Th}Strings.swift) against the tr("vi", "en") calls in the code.

  tools/check-strings.py          report keys missing from a table, keys no call uses, and {n} placeholders that do not match
  tools/check-strings.py --dump   print every English key with its Vietnamese text (to write or review a translation)

The key is the English text exactly as written in the Swift source. Exit code 1 when anything is missing or mismatched."""
import glob, os, re, sys

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "Sources", "MochiTime")
TABLES = {"zh": "ZhStrings", "ko": "KoStrings", "ja": "JaStrings", "th": "ThStrings"}


def skip_string(s, i):
    i += 1
    while i < len(s):
        c = s[i]
        if c == "\\":
            if s[i + 1] == "(":
                depth, i = 1, i + 2
                while depth:
                    if s[i] == '"':
                        i = skip_string(s, i)
                        continue
                    depth += {"(": 1, ")": -1}.get(s[i], 0)
                    i += 1
                continue
            i += 2
            continue
        if c == '"':
            return i + 1
        i += 1
    raise ValueError


def split_args(s, i):
    spans, start, depth = [], i, 0
    while True:
        c = s[i]
        if c == '"':
            i = skip_string(s, i)
            continue
        if c in "([{":
            depth += 1
        elif c in ")]}":
            if depth == 0:
                spans.append((start, i))
                return spans
            depth -= 1
        elif c == "," and depth == 0:
            spans.append((start, i))
            start = i + 1
        i += 1


def literals(text):
    """Top-level string literals in an expression, without their quotes."""
    out, i = [], 0
    while i < len(text):
        if text[i] == '"':
            j = skip_string(text, i)
            out.append(text[i + 1:j - 1])
            i = j
        else:
            i += 1
    return out


def used_keys():
    keys = {}  # english key -> vietnamese text
    for path in sorted(glob.glob(ROOT + "/**/*.swift", recursive=True)):
        if path.endswith("L10n.swift") or "/Strings/" in path:
            continue
        s = open(path).read()
        for m in re.finditer(r'(?<![A-Za-z0-9_.])tr\(', s):
            try:
                spans = split_args(s, m.end())
            except Exception:
                continue
            if len(spans) < 2:
                continue
            vi = literals(s[spans[0][0]:spans[0][1]])
            en = literals(s[spans[1][0]:spans[1][1]])
            for k in en:
                keys[k] = vi[0] if vi else ""
    return keys


def table(name):
    path = os.path.join(ROOT, "Strings", name + ".swift")
    if not os.path.exists(path):
        return {}
    s = open(path).read()
    out, i = {}, 0
    for m in re.finditer(r'^\s*"((?:[^"\\]|\\.)*)"\s*:\s*"((?:[^"\\]|\\.)*)"\s*,?\s*$', s, re.M):
        out[m.group(1)] = m.group(2)
    return out


def holes(text):
    return sorted(re.findall(r"\{\d+\}", text))


keys = used_keys()
if "--dump" in sys.argv:
    for k, vi in sorted(keys.items()):
        print(f"{k}\t|\t{vi}")
    sys.exit(0)

bad = False
print(f"{len(keys)} keys in use")
for lang, name in TABLES.items():
    t = table(name)
    missing = [k for k in keys if k not in t]
    extra = [k for k in t if k not in keys]
    mismatch = [k for k in keys if k in t and holes(k) != holes(t[k])]
    print(f"{lang}: {len(t)} entries, {len(missing)} missing, {len(extra)} unused, {len(mismatch)} placeholder mismatch")
    for k in missing[:20]:
        print("   missing:", k)
    for k in extra[:20]:
        print("   unused :", k)
    for k in mismatch[:20]:
        print("   braces :", k, "->", t[k])
    bad |= bool(missing or mismatch)
sys.exit(1 if bad else 0)
