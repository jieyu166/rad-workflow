"""Unit tests for the clock-core block of AHKClock - 2.ahk (idle allowance and small-goal counting)."""
import os
from pathlib import Path
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
AHK = os.environ.get('AHK_V1_EXE', '')
BEGIN = '; ==== BEGIN clock-core'
END = '; ==== END clock-core ===='


def core_block():
    source = (ROOT / 'ahk-scripts' / 'AHKClock - 2.ahk').read_text(encoding='utf-8-sig')
    start = source.index(BEGIN)
    return source[start:source.index(END, start) + len(END)]


HEADER = r'''#NoTrayIcon
#NoEnv
SwitchGraceSecs := 5
BreakEverySecs := 1800
BreakAllowSecs := 300
GoalTarget := 0
GoalCount := 0
GoalRounds := 0
GoalStartTick := A_TickCount
Celebrations := 0
out := ""
'''

FOOTER = r'''
ShowCelebration(target, rounds, mins) {
    global Celebrations
    Celebrations++
}
'''


def run_ahk(body):
    script = HEADER + body + '\nFileAppend, %out%, *\nExitApp\n' + core_block() + FOOTER
    with tempfile.TemporaryDirectory() as tmp:
        path = Path(tmp) / 'clock_test.ahk'
        path.write_text(script, encoding='utf-8-sig')
        proc = subprocess.run([AHK, '/ErrorStdout', str(path)], capture_output=True, timeout=30)
    out = proc.stdout.decode('utf-8', 'replace')
    if proc.returncode != 0:
        raise AssertionError('AHK failed: ' + out)
    return out.strip().split('|')


@unittest.skipUnless(AHK and Path(AHK).exists(), 'AHK_V1_EXE not set')
class ClockCoreTest(unittest.TestCase):
    def test_allowance_switch_grace_and_break(self):
        got = run_ahk(
            'out .= ClockAllowance(0, 0) "|" ClockAllowance(3, 0) "|" ClockAllowance(0, 1799) "|"'
            ' ClockAllowance(0, 1800) "|" ClockAllowance(10, 3700)')
        # 10 switches * 5 s + 2 full half-hours * 300 s = 650
        self.assertEqual(got, ['0', '15', '0', '300', '650'])

    def test_counted_idle_never_negative(self):
        got = run_ahk(
            'out .= ClockCountedIdle(0, 0) "|" ClockCountedIdle(4, 5) "|" ClockCountedIdle(5, 5) "|"'
            ' ClockCountedIdle(400, 300)')
        self.assertEqual(got, ['0', '0', '0', '100'])

    def test_goal_off_does_nothing(self):
        got = run_ahk('r := GoalAdvance()\nout .= r "|" GoalCount "|" Celebrations')
        self.assertEqual(got, ['0', '0', '0'])

    def test_goal_reached_celebrates_and_starts_next_round(self):
        got = run_ahk(
            'GoalTarget := 3\n'
            'Loop, 7\n    hits .= GoalAdvance()\n'
            'out .= hits "|" GoalCount "|" GoalRounds "|" Celebrations')
        self.assertEqual(got, ['0010010', '1', '2', '2'])


if __name__ == '__main__':
    unittest.main()
