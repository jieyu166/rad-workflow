#!/usr/bin/env python3
"""Draft clock-in/out times from report timestamps (for manual 刷卡補登).

Work-session model (2026-07-23, per user):
  - 深夜報告視為前一天的延續：00:00 - (night-cutoff) 的簽發歸前一個工作日
  - 收工通常不超過 04:00，早上最早 06:00 開始 -> cutoff 預設 05:00 落在兩者之間
  - 簽到不早於 06:00（早上最早開始時間）
  - 簽退可跨日（例：工作日 07/19 的簽退落在 07/20 02:34）

固定班表（2026-12-31，per user；不論有沒有簽報告都算上班）：
  - 週二至週四 08:00-17:00（國定假日/請假用 --off 排除）
  - 永康平日值班 (--duty-yk)：當天 17:00 -> 隔天 08:00
  - 永康假日值班 (--duty-yk 給週六或週日)：週六 12:00 -> 週一 08:00
  - 佳里週六 (--jiali)：週六 09:00-12:00
  每日簽到/簽退 = 固定班表與報告推算時段的外緣（較早簽到、較晚簽退）

補登頁是「日期+時間」逐筆送出、由系統依打卡狀態自動判定簽到/簽退，
所以跨日的簽退直接用它自己的日期補登即可。

Output is a review table only -- no web submission.
"""

import argparse
import csv
import json
import sys
from collections import defaultdict
from datetime import datetime, timedelta, time
from pathlib import Path

ENCODING = "cp950"
REPORTER = "A80748"

# 0-indexed CSV columns (see claude.md)
COL_CASE_ID = 0
COL_REPORT_DATE = 13
COL_REPORT_TIME = 14
COL_REPORTER_ID = 17

WEEKDAY_TW = ["一", "二", "三", "四", "五", "六", "日"]


GAP_WARN_HR = 3  # flag idle time between the fixed shift and the reports


def fixed_shifts(date_from, date_to, duty_yk, jiali, off):
    """Return {work_day: (start, end)}. Each day ends at most at the next 08:00."""
    def at(day, hour):
        return datetime.combine(day, time(hour))

    one = timedelta(days=1)
    duty = set()
    for d in duty_yk:
        if d.weekday() >= 5:                       # weekend duty is always the Sat+Sun pair
            sat = d - timedelta(days=d.weekday() - 5)
            duty |= {sat, sat + one}
        elif d in off:
            raise ValueError(f"{d}: weekday-holiday duty hours are undefined, ask the user")
        else:
            duty.add(d)
    for d in jiali:
        if d.weekday() != 5:
            raise ValueError(f"{d}: --jiali must be a Saturday")

    shifts = {}
    day = date_from - one                          # one day earlier: duty night carries in
    while day <= date_to:
        spans = []
        wd = day.weekday()
        if wd in (1, 2, 3) and day not in off:
            spans.append((at(day, 8), at(day, 17)))
        if day in jiali:
            spans.append((at(day, 9), at(day, 12)))
        if day in duty:
            start = 12 if wd == 5 else 8 if wd == 6 else 17
            spans.append((at(day, start), at(day + one, 8)))
        if spans:
            shifts[day] = (min(s for s, _ in spans), max(e for _, e in spans))
        day += one
    return shifts


def load_week_log(path, date_from, date_to):
    """Read what the user said at planning time. Returns ((duty, jiali, off), warnings)."""
    fields = ("duty_yk", "jiali", "off_days")  # a bare "off" key is a YAML boolean
    got, warns = [set(), set(), set()], []
    if not Path(path).is_file():
        return got, [f"{path} 不存在，值班／佳里／假日未套用"]
    import yaml
    log = yaml.safe_load(Path(path).read_text(encoding="utf-8")) or {}
    covered = set()
    for week, e in log.items():
        for i, key in enumerate(fields):
            got[i] |= set(e.get(key) or [])
        if e["from"] > date_to or e["to"] < date_from:
            continue
        covered |= {e["from"] + timedelta(days=n) for n in range((e["to"] - e["from"]).days + 1)}
        unknown = [k for k in fields if e.get(k) is None]
        if unknown:
            warns.append(f"{week} 尚未確認：{'、'.join(unknown)}，請問使用者")
    n_days = (date_to - date_from).days + 1
    missing = [d for d in (date_from + timedelta(days=n) for n in range(n_days)) if d not in covered]
    if missing:
        warns.append(f"{missing[0]} 至 {missing[-1]} 有日期沒有規劃紀錄，請問使用者並補進 {Path(path).name}")
    return got, warns


def merge_punches(rows):
    """Join back-to-back work days into the real clock-in/clock-out pairs."""
    fmt = "%Y-%m-%d %H:%M"
    out = []
    for r in rows:
        a = datetime.strptime(f"{r['checkin_date']} {r['checkin']}", fmt)
        b = datetime.strptime(f"{r['checkout_date']} {r['checkout']}", fmt)
        if out and a <= out[-1][1]:
            out[-1][1] = max(out[-1][1], b)
        else:
            out.append([a, b])
    return [{"in": a.strftime(fmt), "out": b.strftime(fmt),
             "hours": round((b - a).total_seconds() / 3600, 1)} for a, b in out]


def _parse_dt(date_str, time_str):
    date_str, time_str = date_str.strip(), time_str.strip()
    if not date_str or not time_str:
        return None
    for fmt in ("%m/%d/%Y %H:%M", "%Y/%m/%d %H:%M", "%m/%d/%Y %H:%M:%S"):
        try:
            return datetime.strptime(f"{date_str} {time_str}", fmt)
        except ValueError:
            continue
    return None


def load_sessions(paths, reporter, night_cutoff, shifts=None):
    """Group report timestamps into work days (night reports -> previous day)."""
    shifts = shifts or {}
    days = defaultdict(lambda: {"stamps": [], "cases": set(), "night": 0})
    total = 0
    for path in paths:
        raw = Path(path).read_bytes().decode(ENCODING, errors="replace")
        reader = csv.reader(raw.splitlines(), delimiter="\t")
        next(reader, None)
        for row in reader:
            if len(row) <= COL_REPORTER_ID:
                continue
            if row[COL_REPORTER_ID].strip() != reporter:
                continue
            stamp = _parse_dt(row[COL_REPORT_DATE], row[COL_REPORT_TIME])
            if stamp is None:
                continue
            total += 1
            prev = stamp.date() - timedelta(days=1)
            on_duty = prev in shifts and stamp < shifts[prev][1]   # duty night runs to 08:00
            is_night = stamp.hour < night_cutoff or on_duty
            work_day = prev if is_night else stamp.date()
            b = days[work_day]
            b["stamps"].append(stamp)
            b["cases"].add(row[COL_CASE_ID].strip())
            if is_night:
                b["night"] += 1
    return days, total


def build_rows(days, checkin_buf, checkout_buf, earliest_start,
               date_from, date_to, night_cutoff, shifts=None):
    shifts = shifts or {}
    rows = []
    for day in sorted(set(days) | set(shifts)):
        if date_from and day < date_from:
            continue
        if date_to and day > date_to:
            continue
        d = days.get(day) or {"stamps": [], "cases": set(), "night": 0}
        stamps = sorted(d["stamps"])
        shift = shifts.get(day)
        flags = []
        first = last = None
        if stamps:
            first, last = stamps[0], stamps[-1]
            checkin = first - timedelta(minutes=checkin_buf)
            floor = datetime.combine(day, earliest_start)
            if checkin < floor:
                checkin = floor
                flags.append(f"簽到夾到{earliest_start.strftime('%H:%M')}")
            checkout = last + timedelta(minutes=checkout_buf)
        if shift:
            flags.append(f"固定班{shift[0].strftime('%H:%M')}-{shift[1].strftime('%H:%M')}")
            if stamps:
                after = [t for t in stamps if t > shift[1]]
                gap = (after[0] - shift[1]).total_seconds() / 3600 if after else 0
                if gap >= GAP_WARN_HR:
                    flags.append(f"班後空檔{gap:.1f}hr需確認")
                checkin, checkout = min(checkin, shift[0]), max(checkout, shift[1])
                if shift[1].date() > day:          # duty night: hand over at 08:00 sharp
                    checkout = shift[1]
            else:
                checkin, checkout = shift
                flags.append("無簽發")
        prev_shift = shifts.get(day - timedelta(days=1))
        if prev_shift and checkin < prev_shift[1]:
            checkin = prev_shift[1]

        cross = checkout.date() > day
        if cross:
            flags.append("簽退跨日")
        # 只反映「簽報告」時間；若當天上午在做臨床卻沒簽報告，簽到會被低估
        if checkin.hour >= 12:
            flags.append("簽到偏晚需確認")
        if d["night"]:
            flags.append(f"深夜{d['night']}筆")
        if len(stamps) == 1:
            flags.append("僅1筆")
        if day.weekday() >= 5:
            flags.append("假日")

        rows.append({
            "work_day": day.isoformat(),
            "weekday": WEEKDAY_TW[day.weekday()],
            "cases": len(d["cases"]),
            "reports": len(stamps),
            "first_report": first.strftime("%H:%M") if first else "-",
            "last_report": ("-" if last is None
                            else last.strftime("%m/%d %H:%M") if last.date() > day
                            else last.strftime("%H:%M")),
            "checkin_date": checkin.date().isoformat(),
            "checkin": checkin.strftime("%H:%M"),
            "checkout_date": checkout.date().isoformat(),
            "checkout": checkout.strftime("%H:%M"),
            "checkout_cross_day": cross,
            "span_hr": round((checkout - checkin).total_seconds() / 3600, 1),
            "night_reports": d["night"],
            "notes": "/".join(flags),
        })
    return rows


def _w(t):
    return sum(2 if ord(c) > 0x2E80 else 1 for c in str(t))


def _pad(t, w, a="<"):
    p = max(0, w - _w(t))
    return (" " * p + str(t)) if a == ">" else (str(t) + " " * p)


def print_table(rows, checkin_buf, checkout_buf, earliest_start, night_cutoff):
    if not rows:
        print("No records matched.")
        return
    print(f"簽到 = 最早報告 -{checkin_buf}min（不早於 {earliest_start.strftime('%H:%M')}）"
          f"｜簽退 = 最晚報告 +{checkout_buf}min")
    print("固定班表：二至四 08:00-17:00；永康平日值班 17:00-隔天08:00；"
          "永康假日值班 六12:00-一08:00；佳里週六 09:00-12:00")
    print(f"深夜規則：00:00-{night_cutoff:02d}:00 的簽發歸前一工作日（簽退跨日）")
    print("-" * 100)
    hdr = [("work_day", "工作日", 11, "<"), ("weekday", "週", 4, "<"),
           ("cases", "件數", 6, ">"), ("first_report", "最早報告", 10, ">"),
           ("last_report", "最晚報告", 13, ">"), ("checkin", "簽到", 8, ">"),
           ("checkout_disp", "簽退", 13, ">"), ("span_hr", "時數", 6, ">"),
           ("notes", "備註", 24, "<")]
    print("".join(_pad(h[1], h[2], h[3]) + " " for h in hdr))
    print("-" * 100)
    for r in rows:
        r = dict(r)
        r["checkout_disp"] = (f"{r['checkout_date'][5:]} {r['checkout']}"
                              if r["checkout_cross_day"] else r["checkout"])
        print("".join(_pad(r[h[0]], h[2], h[3]) + " " for h in hdr))
    print("-" * 100)
    print(f"共 {len(rows)} 個工作日；件數合計 {sum(r['cases'] for r in rows)}")
    print("此表為草稿，請人工檢視後再手動補登（跨日簽退用它自己的日期送出）")


def main():
    p = argparse.ArgumentParser(
        description="從報告時間戳推算每日草稿簽到/簽退（供人工補登，不碰網頁）")
    p.add_argument("--csv", nargs="+", required=True)
    p.add_argument("--reporter", default=REPORTER)
    p.add_argument("--checkin-buffer", type=int, default=45,
                   help="簽到往前推分鐘數（預設 45）")
    p.add_argument("--checkout-buffer", type=int, default=20,
                   help="簽退往後推分鐘數（預設 20）")
    p.add_argument("--night-cutoff", type=int, default=5,
                   help="00:00 到此小時的簽發歸前一工作日（預設 5，即 <05:00）")
    p.add_argument("--earliest-start", default="06:00",
                   help="簽到不早於此時刻（預設 06:00）")
    p.add_argument("--from", dest="date_from")
    p.add_argument("--to", dest="date_to")
    p.add_argument("--duty-yk", nargs="*", default=[], metavar="YYYY-MM-DD",
                   help="永康值班日（給週六或週日＝整個假日班）")
    p.add_argument("--jiali", nargs="*", default=[], metavar="YYYY-MM-DD", help="佳里上班的週六")
    p.add_argument("--off", nargs="*", default=[], metavar="YYYY-MM-DD",
                   help="國定假日或請假日（排除週二至四固定班）")
    p.add_argument("--week-log", default=str(Path(__file__).with_name("week_log.yaml")),
                   help="規劃時記錄的每週狀況（預設 week_log.yaml；上面三個參數會與它合併）")
    p.add_argument("--json")
    p.add_argument("--out-csv")
    a = p.parse_args()

    def _d(v):
        return datetime.strptime(v, "%Y-%m-%d").date() if v else None

    es = datetime.strptime(a.earliest_start, "%H:%M").time()
    lists = [[_d(v) for v in x] for x in (a.duty_yk, a.jiali, a.off)]
    days, total = load_sessions(a.csv, a.reporter, a.night_cutoff)
    if not days:
        print(f"找不到報告醫師 {a.reporter} 的紀錄，請確認 CSV 與工號。")
        return 1

    d_from, d_to = _d(a.date_from) or min(days), _d(a.date_to) or max(days)
    logged, warns = load_week_log(a.week_log, d_from, d_to)
    lists = [sorted(set(x) | y) for x, y in zip(lists, logged)]
    try:
        shifts = fixed_shifts(d_from, d_to, *lists)
    except ValueError as e:
        p.error(str(e))
    days, total = load_sessions(a.csv, a.reporter, a.night_cutoff, shifts)
    rows = build_rows(days, a.checkin_buffer, a.checkout_buffer, es,
                      d_from, d_to, a.night_cutoff, shifts)
    punches = merge_punches(rows)
    print_table(rows, a.checkin_buffer, a.checkout_buffer, es, a.night_cutoff)

    for x in warns:
        print(f"[注意] {x}")
    print("實際打卡（相連的班已合併）：")
    for x in punches:
        print(f"  {x['in']} - {x['out']}  {x['hours']}hr")
    print(f"  合計 {sum(x['hours'] for x in punches):.1f}hr")

    if a.json:
        Path(a.json).parent.mkdir(parents=True, exist_ok=True)
        Path(a.json).write_text(json.dumps({
            "reporter": a.reporter,
            "generated": datetime.now().isoformat(),
            "checkin_buffer_min": a.checkin_buffer,
            "checkout_buffer_min": a.checkout_buffer,
            "night_cutoff_hour": a.night_cutoff,
            "earliest_start": a.earliest_start,
            "source_csv": list(a.csv),
            "total_report_rows": total,
            **{k: [d.isoformat() for d in v if d_from <= d <= d_to]
               for k, v in zip(("duty_yk", "jiali", "off"), lists)},
            "warnings": warns,
            "total_hours": round(sum(x["hours"] for x in punches), 1),
            "punches": punches,
            "days": rows,
        }, ensure_ascii=False, indent=2), encoding="utf-8")
        print(f"JSON saved: {a.json}")

    if a.out_csv:
        Path(a.out_csv).parent.mkdir(parents=True, exist_ok=True)
        with open(a.out_csv, "w", newline="", encoding="utf-8-sig") as f:
            w = csv.writer(f)
            w.writerow(["工作日", "週", "件數", "最早報告", "最晚報告",
                        "簽到日期", "簽到", "簽退日期", "簽退", "時數", "備註"])
            for r in rows:
                w.writerow([r["work_day"], r["weekday"], r["cases"],
                            r["first_report"], r["last_report"],
                            r["checkin_date"], r["checkin"],
                            r["checkout_date"], r["checkout"],
                            r["span_hr"], r["notes"]])
        print(f"CSV saved: {a.out_csv}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
