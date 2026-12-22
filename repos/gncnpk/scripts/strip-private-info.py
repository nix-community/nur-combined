#!/usr/bin/env python3
"""Strip private info from NemesIIS log JSON before sharing in a PR.
Usage: strip-private-info.py input.json > cleaned.json
Redacts Authorization/Cookie/token/password headers and fields,
defangs malware URLs, keeps attacker IPs, paths, markers, User-Agents.
"""
import json, re, sys
SENSITIVE = re.compile(r'(authorization|cookie|token|password|secret|api[-_]?key|session)', re.I)
def clean(v):
    if isinstance(v, dict):
        return {k: ('[redacted]' if SENSITIVE.search(k) else clean(x)) for k, x in v.items()}
    if isinstance(v, list):
        return [clean(x) for x in v]
    if isinstance(v, str):
        v = re.sub(r'https?://', lambda m: 'hxxp://' if m.group(0).startswith('http://') else 'hxxps://', v)
        v = re.sub(r'(?i)(bearer|basic)\s+\S+', r'\1 [redacted]', v)
        return v
    return v
def main():
    data = json.load(open(sys.argv[1])) if len(sys.argv) > 1 else json.load(sys.stdin)
    json.dump(clean(data), sys.stdout, indent=2)
    print()
if __name__ == '__main__':
    main()
