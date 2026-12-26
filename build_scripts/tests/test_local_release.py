import sys
import tempfile
import unittest
import xml.etree.ElementTree as ET
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

import appcast  # noqa: E402
import local_release  # noqa: E402

SEED = bytes(range(32))


class LocalReleaseTest(unittest.TestCase):
    def test_signs_only_present_packages(self):
        with tempfile.TemporaryDirectory() as directory:
            packages = Path(directory)
            apk = packages / "Romath-android-arm64.apk"
            apk.write_bytes(b"apk" * 1000)
            (packages / "Romath-windows-amd64.exe").write_bytes(b"exe" * 1000)
            output, systems = local_release.sign_release(
                tag="v26.12.6", packages=packages, seed=SEED, repo_root=None
            )
            self.assertEqual(systems, ["android-arm64", "windows-x64"])
            enclosure = ET.parse(output).getroot().find("./channel/item/enclosure")
            self.assertEqual(
                enclosure.get("url"),
                "https://github.com/demchishin360-stack/romath/releases/"
                "download/v26.12.6/Romath-android-arm64.apk",
            )
            signature = appcast.base64.b64decode(
                enclosure.get(f"{{{appcast.SPARKLE_NS}}}edSignature")
            )
            public_key = appcast.public_key_from_seed(SEED)
            self.assertTrue(appcast.verify_file(apk, signature, public_key))
            apk.write_bytes(b"changed")
            self.assertFalse(appcast.verify_file(apk, signature, public_key))

    def test_rejects_empty_folder_and_foreign_key(self):
        with tempfile.TemporaryDirectory() as directory:
            packages = Path(directory)
            with self.assertRaises(FileNotFoundError):
                local_release.sign_release(
                    tag="v1.0.0", packages=packages, seed=SEED, repo_root=None
                )
            with self.assertRaises(ValueError):
                local_release.sign_release(
                    tag="v1.0.0", packages=packages, seed=SEED
                )


if __name__ == "__main__":
    unittest.main()
