"""Sign the locally built packages of one Romath version for in-app updates.

    python build_scripts/local_release.py --tag v26.12.6 \
        --packages ../output --seed-file ../keys/app-update-ed25519.txt

Writes appcast.xml next to the packages. Upload it to the GitHub release
together with them; the app installs only packages listed and signed there.
"""

import argparse
import sys
from pathlib import Path

import appcast

REPOSITORY = "demchishin360-stack/romath"
ROOT = Path(__file__).resolve().parents[1]

# appcast system name -> release asset name, shared with the app.
PACKAGES = {
    "android-arm64": "Romath-android-arm64.apk",
    "android-x64": "Romath-android-x64.apk",
    "windows-x64": "Romath-windows-amd64.exe",
    "windows-arm64": "Romath-windows-arm64.exe",
}


def sign_release(
    *, tag: str, packages: Path, seed: bytes, repo_root: Path | None = ROOT
) -> tuple[Path, list[str]]:
    if not tag.startswith("v") or len(tag) < 2:
        raise ValueError(f"Release tag must start with 'v': {tag}")
    public_key = appcast.public_key_from_seed(seed)
    if repo_root is not None:
        appcast.verify_repo_public_keys(repo_root, appcast.encode_b64(public_key))

    version = tag[1:]
    items = []
    for os_name, file_name in PACKAGES.items():
        path = packages / file_name
        if not path.is_file():
            continue
        signature = appcast.sign_file(path, seed)
        if not appcast.verify_file(path, signature, public_key):
            raise RuntimeError(f"Self-verification failed for {file_name}")
        items.append(
            appcast.AppcastItem(
                os_name=os_name,
                version=version,
                short_version=version,
                download_url=(
                    f"https://github.com/{REPOSITORY}/releases/download/{tag}/{file_name}"
                ),
                length=path.stat().st_size,
                ed_signature=appcast.encode_b64(signature),
            )
        )
    if not items:
        raise FileNotFoundError(f"No Romath packages in {packages}")

    output = packages / "appcast.xml"
    output.write_text(
        appcast.build_appcast_xml(
            items=items, tag=tag, repository=REPOSITORY
        ).replace("OneXray", "Romath"),
        encoding="utf-8",
    )
    return output, [item.os_name for item in items]


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--tag", required=True)
    parser.add_argument("--packages", type=Path, required=True)
    parser.add_argument("--seed-file", type=Path, required=True)
    args = parser.parse_args(argv)
    seed = appcast.decode_private_seed(args.seed_file.read_text(encoding="ascii"))
    output, systems = sign_release(tag=args.tag, packages=args.packages, seed=seed)
    print(f"{output}: {', '.join(systems)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
