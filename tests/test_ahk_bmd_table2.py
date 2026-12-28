"""BMD interval change parsing (Mammo.ahk ParseTable2Data) with a varying number of previous scans."""
import os
from pathlib import Path
import re
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
AHK = os.environ.get('AHK_V1_EXE', '')
CHANGE = 'The interval change of BMD is statistically '
HIP_HEAD = ['Region', 'Scan Date', 'Age', 'BMD', 'T-score', 'BMD Change vs Baseline', 'BMD Change vs Previous']
SPINE_HEAD = HIP_HEAD[1:]


def slice_function(source, name):
    match = re.search(r'^' + re.escape(name) + r'\([^\n]*\)[^\n]*\n\{.*?^\}', source, re.S | re.M)
    if not match:
        raise AssertionError('function not found: ' + name)
    return match.group(0)


def dicom_dump(rows):
    """Synthetic (no patient data) viewer dump of tag 0019,1000, wrapped at 50 chars like the PACS window."""
    js = ['IncludeTable2 = true;', 'MAXROWS2 = %d;' % len(rows), 'MAXCOLS2 = %d;' % len(rows[0])]
    for r, row in enumerate(rows):
        js += ['ResultsTable2[ %d][ %d] = "%s";' % (r, c, v) for c, v in enumerate(row)]
    text = r'\x0D\x0A'.join(js)
    chunks = [text[i:i + 50] for i in range(0, len(text), 50)]
    return ('          (0009016) |' + '|\n                    |'.join(chunks) + '|\n')


def compare(images):
    """images: list of (body part, table rows). Returns parsed globals and the generated sentences."""
    source = (ROOT / 'ahk-scripts' / 'Mammo.ahk').read_text(encoding='utf-8-sig')
    with tempfile.TemporaryDirectory() as tmp:
        parts = ['#NoTrayIcon', '#NoEnv', 'FileEncoding, UTF-8', 'InitComparisonData()']
        for i, (body, rows) in enumerate(images):
            dump = Path(tmp) / ('dump%d.txt' % i)
            dump.write_text(dicom_dump(rows), encoding='utf-8')
            parts += ['FileRead, raw, %s' % dump, 'ParseTable2Data(MergeStr(raw), "%s")' % body]
        parts += ['out := HasComparison "|" CompHip_Total_Change "|" CompHip_Neck_Change "|" CompHip_PrevDate'
                  ' "|" CompSpine_Change "|" CompSpine_PrevDate "`n" GenerateComparisonText()',
                  'FileAppend, %out%, *', 'ExitApp']
        parts += [slice_function(source, n) for n in (
            'MergeStr', 'PeekNextTable2', 'ParseTable2Data', 'GenerateComparisonText',
            'GetBMDChangeValue', 'InitComparisonData')]
        path = Path(tmp) / 'bmd_table2.ahk'
        path.write_text('\n'.join(parts) + '\n', encoding='utf-8-sig')
        proc = subprocess.run([AHK, '/ErrorStdout', str(path)], capture_output=True, timeout=30)
    out = proc.stdout.decode('utf-8', 'replace').replace('\r\n', '\n')
    if proc.returncode != 0:
        raise AssertionError('AHK failed: ' + out)
    head, _, text = out.partition('\n')
    return head.split('|'), text.strip().split('\n')


def region(name, scans):
    """scans: newest first, (date, change vs previous)."""
    return [[name if i == 0 else ' ', date, '60', '1.000', '0.0', ' ', change]
            for i, (date, change) in enumerate(scans)]


def hip(*regions):
    return [HIP_HEAD] + [row for name, scans in regions for row in region(name, scans)]


def spine(scans):
    return [SPINE_HEAD] + [row[1:] for row in region('', scans)]


@unittest.skipUnless(AHK and Path(AHK).exists(), 'AHK_V1_EXE not set')
class BmdTable2Test(unittest.TestCase):
    def test_hip_one_previous_scan(self):
        got, text = compare([('hip', hip(
            ('Total', [('03.03.2026', '-0.030 (-3.0%)*'), ('02.02.2024', ' ')]),
            ('Neck', [('03.03.2026', '0.001 (0.1%)'), ('02.02.2024', ' ')])))])
        self.assertEqual(got[:4], ['1', '-0.030 (-3.0%)*', '0.001 (0.1%)', '02.02.2024'])
        self.assertEqual(text, [CHANGE + 'significantly decreased at total hip.'])

    def test_hip_two_previous_scans_reads_current_neck_row(self):
        # Reported bug: neck starts at row 4, so its significant increase was reported as stationary.
        got, text = compare([('hip', hip(
            ('Total', [('03.03.2026', '0.002 (0.2%)'), ('02.02.2024', '-0.085 (-6.9%)*'), ('01.01.2019', ' ')]),
            ('Neck', [('03.03.2026', '0.030 (3.0%)*'), ('02.02.2024', '-0.090 (-8.2%)*'), ('01.01.2019', ' ')])))])
        self.assertEqual(got[:4], ['1', '0.002 (0.2%)', '0.030 (3.0%)*', '02.02.2024'])
        self.assertEqual(text, [CHANGE + 'significantly increased at femoral neck.'])

    def test_hip_three_previous_scans_does_not_use_old_total_as_neck(self):
        got, text = compare([('hip', hip(
            ('Total', [('03.03.2026', '0.001 (0.1%)'), ('02.02.2024', '0.002 (0.2%)'),
                       ('01.01.2021', '-0.085 (-6.9%)*'), ('01.01.2019', ' ')]),
            ('Neck', [('03.03.2026', '0.003 (0.3%)'), ('02.02.2024', '0.004 (0.4%)'),
                      ('01.01.2021', '-0.090 (-8.2%)*'), ('01.01.2019', ' ')])))])
        self.assertEqual(got[:4], ['1', '0.001 (0.1%)', '0.003 (0.3%)', '02.02.2024'])
        self.assertEqual(text, [CHANGE + 'stationary.'])

    def test_hip_first_scan_has_no_comparison(self):
        got, text = compare([('hip', hip(('Total', [('03.03.2026', ' ')]), ('Neck', [('03.03.2026', ' ')])))])
        self.assertEqual(got, ['0', '', '', '', '', ''])
        self.assertEqual(text, [''])

    def test_spine_with_several_previous_scans(self):
        got, text = compare([('spine', spine(
            [('03.03.2026', '0.050 (5.0%)*'), ('02.02.2024', '-0.060 (-6.0%)*'), ('01.01.2019', ' ')]))])
        self.assertEqual(got, ['1', '', '', '', '0.050 (5.0%)*', '02.02.2024'])
        self.assertEqual(text, [CHANGE + 'significantly increased at L-spine.'])

    def test_spine_table_with_region_column(self):
        got, _ = compare([('spine', hip(('Total', [('03.03.2026', '0.050 (5.0%)*'), ('02.02.2024', ' ')])))])
        self.assertEqual(got[4:], ['0.050 (5.0%)*', '02.02.2024'])

    def test_compare_button_offers_three_lines_regardless_of_parsed_result(self):
        source = (ROOT / 'ahk-scripts' / 'Mammo.ahk').read_text(encoding='utf-8-sig')
        label = source[source.index('BMDWin_CompareOld:\n'):source.index('BMDWin_SpineExclusion:\n')]
        body = label[:label.index('    ActivateHIS()')].replace('Gui, BMDWin:Submit, NoHide', '')
        for has_comparison in (1, 0):
            parts = ['#NoTrayIcon', '#NoEnv', 'HasComparison := %d' % has_comparison,
                     'CompSpine_Change := "0.050 (5.0%)*"', body,
                     'FileAppend, % StrReplace(compareText, "`r", "`n"), *', 'ExitApp',
                     slice_function(source, 'GetCompareTemplateLines')]
            with tempfile.TemporaryDirectory() as tmp:
                path = Path(tmp) / 'btn.ahk'
                path.write_text('\n'.join(parts) + '\n', encoding='utf-8-sig')
                proc = subprocess.run([AHK, '/ErrorStdout', str(path)], capture_output=True, timeout=30)
            lines = proc.stdout.decode('utf-8', 'replace').replace('\r\n', '\n').strip().split('\n')
            three = [CHANGE + 'stationary.', '_' + CHANGE + 'significantly increased at __.',
                     '_' + CHANGE + 'significantly decreased at __.']
            if has_comparison:
                self.assertEqual(lines, three)
            else:
                self.assertEqual(lines, ['Serial Densitometric assessment:'] + three
                                 + ['', 'COMPARISON:', 'Previous BMD: 20__/__/__.'])

    def test_technique_line_uses_scanner_model_from_dicom(self):
        mammo = (ROOT / 'ahk-scripts' / 'Mammo.ahk').read_text(encoding='utf-8-sig')
        basic = (ROOT / 'ahk-scripts' / 'd8888basic.ahk').read_text(encoding='utf-8-sig')
        cases = [(r'\x0D\x0AModel = "Horizon C (S/N000000X)";\x0D\x0A', '(Hologic, Horizon C).'),
                 (r'\x0D\x0AModel = "Discovery Wi (S/N 00000)";\x0D\x0A', '(Hologic, Discovery Wi).'),
                 (r'\x0D\x0AModel = " ";\x0D\x0A', '(Hologic).'),
                 ('no model here', '(Hologic).')]
        for data, expected in cases:
            parts = ['#NoTrayIcon', '#NoEnv', 'FileEncoding, UTF-8', 'StoredText := ""', 'HasComparison := 0',
                     'FileRead, data, %A_ScriptDir%\\data.txt',
                     'SendBMDFormHead2(1, 60, "Female", 1, 1, 1, 1, 0, GetScannerModel(data))',
                     'FileAppend, %StoredText%, *', 'ExitApp']
            parts += [slice_function(mammo, n) for n in ('SendBMDFormHead2', 'GetScannerModel', 'FormatDICOMDate')]
            parts += [slice_function(basic, n) for n in ('StoredTextAdd', 'StoredTextNewLine')
                      if re.search('^' + n + r'\(', basic, re.M)]
            with tempfile.TemporaryDirectory() as tmp:
                (Path(tmp) / 'data.txt').write_text(data, encoding='utf-8')
                path = Path(tmp) / 'model.ahk'
                path.write_text('\n'.join(parts) + '\n', encoding='utf-8-sig')
                proc = subprocess.run([AHK, '/ErrorStdout', str(path)], capture_output=True, timeout=30)
            out = proc.stdout.decode('utf-8', 'replace')
            self.assertIn('using the dual x-ray technique ' + expected, out)


if __name__ == '__main__':
    unittest.main()
