"""Build the Windows installer from an existing Flutter release bundle.

Renders the same Inno Setup template that Fastforge uses, so a local build only
needs Inno Setup:

    python build_scripts/local_installer.py --iscc <path to ISCC.exe>
"""

import argparse
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
PACKAGING = ROOT / "windows/packaging/exe"
BUNDLE = ROOT / "build/windows/x64/runner/Release"
REQUIRED = (
    "Romath.exe",
    "RomathCore.exe",
    "libXray.dll",
    "wintun.dll",
    "flutter_windows.dll",
    "data/app.so",
    "LICENSE.txt",
    "NOTICE.txt",
)


def read_config(text: str) -> dict[str, str]:
    """Read the flat scalar settings; nested lists are not used here."""
    pairs = re.findall(r"^(\w+):[ \t]+(.+?)[ \t]*$", text, re.MULTILINE)
    return {key: value.strip("'\"") for key, value in pairs}


def render(template: str, values: dict[str, str]) -> str:
    """Support exactly the Liquid subset used by inno_setup.iss."""

    def condition(match: re.Match[str]) -> str:
        name, expected, different, same = match.groups()
        return different if values[name] != expected else same

    def variable(match: re.Match[str]) -> str:
        name, *filters = (part.strip() for part in match[1].split("|"))
        value = values[name]
        for item in filters:
            if replaced := re.fullmatch(r"replace: '([^']*)', '([^']*)'", item):
                value = value.replace(*replaced.groups())
            elif separator := re.fullmatch(r"split: '([^']*)'", item):
                value = value.split(separator[1])
            elif item == "first":
                value = value[0]
            else:
                raise ValueError(f"Unsupported template filter: {item}")
        return value

    text = re.sub(
        r"\{% if (\w+) != (\w+) %\}(.*?)\{% else %\}(.*?)\{% endif %\}",
        condition,
        template,
    )
    if "{%" in text:
        raise ValueError("Unsupported template block")
    return re.sub(r"\{\{([ \w|:',+]+?)\}\}", variable, text)


def template_values(output_name: str) -> dict[str, str]:
    config = read_config((PACKAGING / "make_config.yaml").read_text(encoding="utf-8"))
    pubspec = (ROOT / "pubspec.yaml").read_text(encoding="utf-8")
    version = re.search(r"^version:\s*(\S+)", pubspec, re.MULTILINE)
    if version is None:
        raise ValueError("pubspec.yaml has no version")
    return {key.upper(): value for key, value in config.items()} | {
        "APP_VERSION": version[1],
        "SETUP_ICON_FILE": str(ROOT / config["setup_icon_file"].replace("\\", "/")),
        "SOURCE_DIR": str(BUNDLE),
        "OUTPUT_BASE_FILENAME": output_name,
        "ARCHITECTURES_ALLOWED": "x64compatible",
        "ARCHITECTURES_INSTALL_IN_64BIT_MODE": "x64compatible",
    }


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--iscc", required=True, type=Path)
    parser.add_argument("--output", type=Path, default=ROOT.parent / "output")
    parser.add_argument("--name", default="Romath-windows-amd64")
    options = parser.parse_args()

    missing = [name for name in REQUIRED if not (BUNDLE / name).is_file()]
    if missing:
        print(f"Build the app first; missing: {', '.join(missing)}", file=sys.stderr)
        return 1
    options.output.mkdir(parents=True, exist_ok=True)
    script = options.output / f"{options.name}.iss"
    template = (PACKAGING / "inno_setup.iss").read_text(encoding="utf-8")
    # Inno Setup needs a BOM to read non-ASCII paths as UTF-8.
    script.write_text(render(template, template_values(options.name)), encoding="utf-8-sig")
    subprocess.run([str(options.iscc), "/Qp", str(script)], check=True)
    script.unlink()
    print(options.output / f"{options.name}.exe")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
