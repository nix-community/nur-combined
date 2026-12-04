import re
import subprocess
import sys
from pathlib import Path


def main():
    root = Path(
        subprocess.check_output(
            ["git", "rev-parse", "--show-toplevel"], text=True
        ).strip()
    )
    package = root / "by-name/vi/victory-xmem/package.nix"
    content = package.read_text(encoding="utf-8")
    version_match = re.search(r'(?m)^  version = "([^"]+)";', content)
    if not version_match:
        raise SystemExit("could not find package version")

    base_version = version_match.group(1).split("-unstable-", 1)[0]

    subprocess.run(
        [
            "nix-update",
            "--flake",
            "--version=branch=main",
            "victory-xmem",
            *sys.argv[1:],
        ],
        cwd=root,
        check=True,
    )

    content = package.read_text(encoding="utf-8")
    version_match = re.search(r'(?m)^  version = "([^"]+)";', content)
    revision_match = re.search(r'(?m)^    rev = "([0-9a-f]{40})";', content)
    if not version_match or not revision_match:
        raise SystemExit("nix-update did not produce a version and source revision")

    date_match = re.search(r"\d{4}-\d{2}-\d{2}", version_match.group(1))
    if not date_match:
        raise SystemExit("nix-update did not produce an unstable date version")

    version = f'{base_version}-unstable-{date_match.group(0)}'
    content = re.sub(
        r'(?m)^  version = "[^"]+";',
        f'  version = "{version}";',
        content,
        count=1,
    )
    content = re.sub(
        r'(?m)^  env\.VICTORY_BUILD = "[0-9a-f]+";',
        f'  env.VICTORY_BUILD = "{revision_match.group(1)[:7]}";',
        content,
        count=1,
    )
    package.write_text(content, encoding="utf-8")


if __name__ == "__main__":
    main()
