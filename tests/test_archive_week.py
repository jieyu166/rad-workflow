"""Tests for radtracker/archive_week.py: default skip vs --force overwrite on re-runs."""
import importlib.util
from pathlib import Path

import pytest

SCRIPT = Path(__file__).resolve().parents[1] / "radtracker" / "archive_week.py"


@pytest.fixture
def aw(tmp_path, monkeypatch):
    spec = importlib.util.spec_from_file_location("archive_week_under_test", SCRIPT)
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    monkeypatch.setattr(mod, "OUTPUT_DIR", tmp_path)
    return mod


def _setup(tmp_path, new_text="new", old_text="old"):
    (tmp_path / "weekly_report.html").write_text(new_text, encoding="utf-8")
    week = tmp_path / "W48"
    week.mkdir()
    (week / "weekly_report.html").write_text(old_text, encoding="utf-8")
    return week


def test_moves_when_target_empty(aw, tmp_path):
    (tmp_path / "weekly_report.json").write_text("{}", encoding="utf-8")
    aw.archive(48)
    assert (tmp_path / "W48" / "weekly_report.json").read_text(encoding="utf-8") == "{}"
    assert not (tmp_path / "weekly_report.json").exists()


def test_default_skips_existing_and_keeps_old(aw, tmp_path, capsys):
    week = _setup(tmp_path)
    aw.archive(48)
    assert (week / "weekly_report.html").read_text(encoding="utf-8") == "old"
    assert (tmp_path / "weekly_report.html").exists()
    assert "--force" in capsys.readouterr().out


def test_force_replaces_existing(aw, tmp_path):
    week = _setup(tmp_path)
    aw.archive(48, force=True)
    assert (week / "weekly_report.html").read_text(encoding="utf-8") == "new"
    assert not (tmp_path / "weekly_report.html").exists()


def test_dry_run_changes_nothing(aw, tmp_path):
    week = _setup(tmp_path)
    aw.archive(48, dry_run=True, force=True)
    assert (week / "weekly_report.html").read_text(encoding="utf-8") == "old"
    assert (tmp_path / "weekly_report.html").read_text(encoding="utf-8") == "new"
