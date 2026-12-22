"""BMD report headline (Mammo.ahk): one title, classification first, then the interval change."""
import os
from pathlib import Path
import re
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
AHK = os.environ.get('AHK_V1_EXE', '')
WHO = 'Based on the WHO densitometric classification, the BMD is "Osteoporosis".'
CHANGE = 'The interval change of BMD is statistically '


def read_ahk(name):
    return (ROOT / 'ahk-scripts' / name).read_text(encoding='utf-8-sig')


def slice_function(source, name):
    match = re.search(r'^' + re.escape(name) + r'\([^\n]*\)[^\n]*\n\{.*?^\}', source, re.S | re.M)
    if not match:
        raise AssertionError('function not found: ' + name)
    return match.group(0)


def run_headline(setup):
    """Run the real output lines of GetBMD (judge up to the form head) with preset scan data."""
    mammo, basic = read_ahk('Mammo.ahk'), read_ahk('d8888basic.ahk')
    get_bmd = slice_function(mammo, 'GetBMD')
    start = get_bmd.index('\tSendBMDJudge2(')
    flow = get_bmd[start:get_bmd.index('\tSendBMDFormHead2(', start)]
    parts = ['#NoTrayIcon', '#NoEnv', 'StoredText := ""', 'InitComparisonData()',
             'Gender := "Female"', 'useT := 1',
             'Lspine_Z := -2.0, Lspine_T := -3.0, Neck_Z := -2.5, Neck_T := -4.1',
             'Hip_Z := 100, Hip_T := 100, Radius_Z := 100, Radius_T := 100',
             setup, flow, 'FileAppend, %StoredText%, *', 'ExitApp']
    parts += [slice_function(mammo, n) for n in (
        'SendBMDJudge2', 'GenerateComparisonText', 'GetBMDChangeValue', 'InitComparisonData')]
    parts += [slice_function(basic, n) for n in ('StoredTextAdd', 'StoredTextNewLine')
              if re.search('^' + n + r'\(', basic, re.M)]
    with tempfile.TemporaryDirectory() as tmp:
        path = Path(tmp) / 'bmd_test.ahk'
        path.write_text('\n'.join(parts) + '\n', encoding='utf-8-sig')
        proc = subprocess.run([AHK, '/ErrorStdout', str(path)], capture_output=True, timeout=30)
    out = proc.stdout.decode('utf-8', 'replace')
    if proc.returncode != 0:
        raise AssertionError('AHK failed: ' + out)
    return out.replace('\r\n', '\n').split('\n')


@unittest.skipUnless(AHK and Path(AHK).exists(), 'AHK_V1_EXE not set')
class BmdHeadlineTest(unittest.TestCase):
    def test_no_previous_scan_is_baseline(self):
        self.assertEqual(run_headline(''), ['Baseline Densitometric assessment:', WHO, ''])

    def test_previous_scan_is_serial_with_change_after_classification(self):
        got = run_headline('HasComparison := 1, CompSpine_Change := "0.050 (7.4%)*"')
        self.assertEqual(got, ['Serial Densitometric assessment:', WHO,
                               CHANGE + 'significantly increased at L-spine.', ''])

    def test_stationary(self):
        got = run_headline('HasComparison := 1, CompSpine_Change := "0.005 (0.7%)"')
        self.assertEqual(got, ['Serial Densitometric assessment:', WHO, CHANGE + 'stationary.', ''])

    def test_increase_and_decrease_are_separate_lines(self):
        got = run_headline('HasComparison := 1, CompSpine_Change := "0.050 (7.4%)*"'
                           ', CompHip_Total_Change := "-0.030 (-6.0%)*"')
        self.assertEqual(got, ['Serial Densitometric assessment:', WHO,
                               CHANGE + 'significantly increased at L-spine.',
                               CHANGE + 'significantly decreased at total hip.', ''])


if __name__ == '__main__':
    unittest.main()
