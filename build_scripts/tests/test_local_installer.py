import re
import unittest

import local_installer


class LocalInstallerTest(unittest.TestCase):
    def setUp(self):
        self.template = (local_installer.PACKAGING / "inno_setup.iss").read_text(encoding="utf-8")
        self.values = local_installer.template_values("Romath-windows-amd64") | {
            # The checkout folder may keep the upstream name.
            "SOURCE_DIR": "bundle",
            "SETUP_ICON_FILE": "app.ico",
        }

    def test_renders_the_shared_template_completely(self):
        script = local_installer.render(self.template, self.values)
        self.assertNotRegex(script, r"\{%|\{\{")
        self.assertIn(f"AppId={self.values['APP_ID']}\n", script)
        self.assertIn("AppName=Romath\n", script)
        self.assertRegex(script, r"AppVersion=\d+\.\d+\.\d+\n")
        self.assertIn("ArchitecturesAllowed=x64os\n", script)
        self.assertIn("PrivilegesRequired=lowest\n", script)
        self.assertIn("Flags: checkedonce\n", script)
        self.assertIn(r"DefaultDirName={autopf}\Romath", script)
        self.assertIn(r'Filename: "{app}\Romath.exe"', script)
        self.assertNotIn("OneXray", script)

    def test_conditions_and_unknown_syntax(self):
        values = self.values | {"CREATE_DESKTOP_ICON": "false"}
        self.assertIn("Flags: unchecked\n", local_installer.render(self.template, values))
        with self.assertRaises(ValueError):
            local_installer.render("{{ APP_ID | upcase }}", self.values)

    def test_offers_russian_and_english(self):
        names = re.findall(r'^Name: "(\w+)"; MessagesFile', self.template, re.MULTILINE)
        self.assertEqual(names, ["english", "russian"])


if __name__ == "__main__":
    unittest.main()
