"""Fixed-shift rules (user, 2026-12-31) merged with report timestamps in attendance_draft.py."""
import csv
import json
import subprocess
import sys
from datetime import date, datetime
from pathlib import Path

import pytest

RAD = Path(__file__).resolve().parents[1] / "radtracker"
sys.path.insert(0, str(RAD))
import attendance_draft as ad  # noqa: E402

# 2026-12-21 is a Monday


def run(tmp_path, stamps, *args, frm="2026-12-21", to="2026-12-27", log=None):
    logf = tmp_path / "week_log.yaml"             # never read the real log
    if log:
        logf.write_text(log, encoding="utf-8")
    src, out = tmp_path / "in.csv", tmp_path / "out.json"
    with open(src, "w", newline="", encoding="cp950") as f:
        w = csv.writer(f, delimiter="\t")
        w.writerow(["h"] * 32)
        for i, s in enumerate(stamps):
            t = datetime.strptime(s, "%Y-%m-%d %H:%M")
            row = [""] * 32
            row[0], row[13], row[14], row[17] = f"C{i}", t.strftime("%m/%d/%Y"), t.strftime("%H:%M"), "A80748"
            w.writerow(row)
    p = subprocess.run([sys.executable, str(RAD / "attendance_draft.py"), "--csv", str(src), "--from", frm,
                        "--to", to, "--week-log", str(logf), "--json", str(out), *args], capture_output=True)
    assert p.returncode == 0, p.stderr.decode("cp950", "replace")
    data = json.loads(out.read_text(encoding="utf-8"))
    return {d["work_day"]: d for d in data["days"]}, data


def span(d):
    return (d["checkin_date"][5:] + " " + d["checkin"], d["checkout_date"][5:] + " " + d["checkout"])


def test_tue_to_thu_fixed_even_without_reports(tmp_path):
    days, _ = run(tmp_path, ["2026-12-22 10:08", "2026-12-22 22:35"])
    assert span(days["2026-12-22"]) == ("12-22 08:00", "12-22 22:55")
    assert span(days["2026-12-23"]) == ("12-23 08:00", "12-23 17:00")
    assert days["2026-12-23"]["cases"] == 0
    assert set(days) == {"2026-12-22", "2026-12-23", "2026-12-24"}


def test_mon_fri_stay_report_based(tmp_path):
    days, _ = run(tmp_path, ["2026-12-21 10:26", "2026-12-21 19:19"])
    assert span(days["2026-12-21"]) == ("12-21 09:41", "12-21 19:39")
    assert "2026-12-25" not in days


def test_early_report_still_extends_shift(tmp_path):
    days, _ = run(tmp_path, ["2026-12-22 08:10"])
    assert span(days["2026-12-22"]) == ("12-22 07:25", "12-22 17:00")


def test_off_day_removes_fixed_shift(tmp_path):
    days, _ = run(tmp_path, ["2026-12-22 10:00"], "--off", "2026-12-23")
    assert "2026-12-23" not in days


def test_weekday_duty_runs_to_next_0800(tmp_path):
    days, data = run(tmp_path, ["2026-12-24 12:14", "2026-12-25 06:30", "2026-12-25 08:20"],
                     "--duty-yk", "2026-12-24")
    assert span(days["2026-12-24"]) == ("12-24 08:00", "12-25 08:00")
    assert days["2026-12-24"]["cases"] == 2           # 06:30 belongs to the duty night
    assert span(days["2026-12-25"]) == ("12-25 08:00", "12-25 08:40")  # never overlaps the duty


def test_duty_on_tuesday_merges_with_wednesday(tmp_path):
    _, data = run(tmp_path, ["2026-12-22 18:00"], "--duty-yk", "2026-12-22")
    assert data["punches"][0] == {"in": "2026-12-22 08:00", "out": "2026-12-23 17:00", "hours": 33.0}


def test_duty_on_monday_starts_at_1700(tmp_path):
    days, _ = run(tmp_path, ["2026-12-22 10:00"], "--duty-yk", "2026-12-21")
    assert span(days["2026-12-21"]) == ("12-21 17:00", "12-22 08:00")


@pytest.mark.parametrize("given", ["2026-12-26", "2026-12-27"])
def test_weekend_duty_sat_noon_to_mon_0800(tmp_path, given):
    days, data = run(tmp_path, ["2026-12-26 13:00", "2026-12-27 02:00"], "--duty-yk", given)
    assert span(days["2026-12-26"]) == ("12-26 12:00", "12-27 08:00")
    assert span(days["2026-12-27"]) == ("12-27 08:00", "12-28 08:00")
    assert data["punches"][-1] == {"in": "2026-12-26 12:00", "out": "2026-12-28 08:00", "hours": 44.0}


def test_duty_carries_in_from_before_the_range(tmp_path):
    days, _ = run(tmp_path, ["2026-12-28 06:00", "2026-12-28 09:00"], "--duty-yk", "2026-12-27",
                  frm="2026-12-28", to="2026-12-31")
    assert span(days["2026-12-28"]) == ("12-28 08:15", "12-28 09:20")


def test_jiali_saturday(tmp_path):
    days, _ = run(tmp_path, ["2026-12-26 21:00"], "--jiali", "2026-12-26")
    d = days["2026-12-26"]
    assert span(d) == ("12-26 09:00", "12-26 21:20")
    assert "空檔" in d["notes"]                       # 12:00 -> 21:00 must be confirmed by hand


LOG = """
2026-W52:
  from: 2026-12-21
  to: 2026-12-27
  duty_yk: %s
  jiali: []
  off_days: [2026-12-22]
"""


def test_week_log_applies_without_flags(tmp_path):
    days, data = run(tmp_path, ["2026-12-24 12:14"], log=LOG % "[2026-12-24]")
    assert span(days["2026-12-24"]) == ("12-24 08:00", "12-25 08:00")
    assert "2026-12-22" not in days
    assert data["warnings"] == [] and data["duty_yk"] == ["2026-12-24"]


def test_week_log_unknown_field_warns(tmp_path):
    _, data = run(tmp_path, ["2026-12-24 12:14"], log=LOG % "null")
    assert len(data["warnings"]) == 1 and "duty_yk" in data["warnings"][0]


def test_unlogged_week_warns(tmp_path):
    _, data = run(tmp_path, ["2026-12-30 12:14"], log=LOG % "[]", frm="2026-12-28", to="2027-01-03")
    assert len(data["warnings"]) == 1 and "2026-12-28" in data["warnings"][0]


def test_jiali_must_be_saturday():
    with pytest.raises(ValueError):
        ad.fixed_shifts(date(2026, 12, 21), date(2026, 12, 27), [], [date(2026, 12, 27)], [])


def test_weekday_holiday_duty_is_rejected():
    with pytest.raises(ValueError):
        ad.fixed_shifts(date(2026, 12, 28), date(2027, 1, 3), [date(2027, 1, 1)], [], [date(2027, 1, 1)])
