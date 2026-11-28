"""The translations in HCraft/Locales: every key is one the code uses, every key the code uses
is translated, and each translation keeps the English text's format specifiers in order (Lua's
string.format has no positional arguments)."""
import pathlib
import re
import sys
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "l10n"))
import keys as keylist  # noqa: E402

LINE = re.compile(r'^L\["((?:[^"\\]|\\.)*)"\]\s*=\s*"((?:[^"\\]|\\.)*)"\s*$')
SPEC = re.compile(r"%[-+ #0]*\d*(?:\.\d+)?[sdqfi]")
LOCALES = ROOT / "HCraft" / "Locales"


def read(path):
    out, dupes = {}, []
    for line in path.read_text(encoding="utf-8").split("\n"):
        m = LINE.match(line)
        if m:
            if m.group(1) in out:
                dupes.append(m.group(1))
            out[m.group(1)] = m.group(2)
    return out, dupes


class Locales(unittest.TestCase):
    def setUp(self):
        self.keys = keylist.code_keys()
        self.files = sorted(LOCALES.glob("*.lua"))

    def test_the_european_languages_are_there(self):
        self.assertEqual([f.stem for f in self.files], ["deDE", "esES", "frFR", "ruRU"])
        toc = (ROOT / "HCraft" / "HCraft.toc").read_text(encoding="utf-8")
        for f in self.files:
            self.assertIn(f"Locales\\{f.name}", toc)

    def test_each_file_loads_only_for_its_language(self):
        for f in self.files:
            head = f.read_text(encoding="utf-8").split("\n")[:6]
            self.assertTrue(any(f'ns.locale ~= "{f.stem}"' in line and "return end" in line for line in head), f.name)

    def test_keys_match_the_code(self):
        used = set(self.keys)
        for f in self.files:
            tr, dupes = read(f)
            self.assertEqual(dupes, [], f"{f.name}: keys twice")
            self.assertEqual(sorted(set(tr) - used), [], f"{f.name}: keys the code no longer uses")
            self.assertEqual([k for k in self.keys if k not in tr], [], f"{f.name}: untranslated keys")

    def test_format_specifiers_are_kept(self):
        for f in self.files:
            tr, _ = read(f)
            for k, t in tr.items():
                self.assertEqual(SPEC.findall(k), SPEC.findall(t), f"{f.name}: {k!r} -> {t!r}")
                self.assertEqual(k.endswith(" "), t.endswith(" "), f"{f.name}: trailing space of {k!r}")
                self.assertEqual(k.startswith(" "), t.startswith(" "), f"{f.name}: leading space of {k!r}")
                self.assertTrue(t.strip(), f"{f.name}: empty translation of {k!r}")


if __name__ == "__main__":
    unittest.main()
