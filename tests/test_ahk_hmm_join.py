"""Unit tests for HMM_Join in HotstringMenu.ahk (multi-select menu output format)."""
import os
from pathlib import Path
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
AHK = os.environ.get('AHK_V1_EXE', '')
BEGIN = '; ==== BEGIN hmm-join'
END = '; ==== END hmm-join ===='


def core_block():
    source = (ROOT / 'ahk-scripts' / 'HotstringMenu.ahk').read_text(encoding='utf-8-sig')
    start = source.index(BEGIN)
    return source[start:source.index(END, start) + len(END)]


def run_ahk(body):
    script = '#NoTrayIcon\n#NoEnv\n' + body + '\nFileAppend, %out%, *\nExitApp\n' + core_block() + '\n'
    with tempfile.TemporaryDirectory() as tmp:
        path = Path(tmp) / 'hmm_test.ahk'
        path.write_text(script, encoding='utf-8-sig')
        proc = subprocess.run([AHK, '/ErrorStdout', str(path)], capture_output=True, timeout=30)
    out = proc.stdout.decode('utf-8', 'replace')
    if proc.returncode != 0:
        raise AssertionError('AHK failed: ' + out)
    return out


@unittest.skipUnless(AHK and Path(AHK).exists(), 'AHK_V1_EXE not set')
class HmmJoinTest(unittest.TestCase):
    def test_default_mode_joins_with_comma_and_period(self):
        self.assertEqual(run_ahk('out := HMM_Join(["a", "b", "c"], false)'), 'a, b, c.')
        self.assertEqual(run_ahk('out := HMM_Join(["a"], false)'), 'a.')

    def test_lines_mode_puts_each_item_on_its_own_line(self):
        got = run_ahk('out := StrReplace(HMM_Join(["A one.", "B two."], true), "`r", "<CR>")')
        self.assertEqual(got, 'A one.<CR>B two.<CR>')

    def test_cxra_uses_lines_mode_with_default_checks(self):
        source = (ROOT / 'ahk-scripts' / 'Xray.ahk').read_text(encoding='utf-8-sig')
        start = source.index(':O:cxra;::')
        block = source[start:source.index('return', start)]
        self.assertIn(',"LINES"', block)
        for text in ('Intimal calcification of aorta.',
                     'Degenerative change and spur formation of spine.',
                     'Suspect osteopenia.'):
            self.assertIn('"[x]' + text + '"', block)


if __name__ == '__main__':
    unittest.main()
