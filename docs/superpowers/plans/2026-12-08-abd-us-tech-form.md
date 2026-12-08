# Abdominal US Technologist Form Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build a single-file web form that lets technologists record abdominal US findings with checkboxes and copy plain-text English findings.

**Architecture:**
- The page is driven by a declarative `ORGANS` config.
- The UI writes into one `state` object.
- A pure `buildFindings(state) -> string` renders the report text. Tests call it directly and also through UI clicks.

**Tech Stack:** Vanilla HTML/CSS/JS (no CDN). Tests use Node with Playwright (Edge channel), following the pattern of `tests/test_mammo_suspicious_form.cjs`.

**Spec:** `docs/superpowers/specs/2026-12-08-abd-us-tech-form-design.md`

## Global Constraints

- Single file `tool/abd-us-tech-form.html`, with no external resources.
- UI labels in Traditional Chinese (Taiwan) with English terms alongside; code and comments in English.
- No localStorage or cookies for case content.
- Output uses CRLF line endings, a `Section:` header line, then `- ` bullets.
- Mode headers are exactly `Upper abdominal sonography:` and `Urotract sonography:`.
- Prostate volume = L×W×H×0.52/1000 cc from mm inputs, shown with 1 decimal.

## Review Focus

- Selecting an abnormal option un-ticks 正常; unticking every abnormal option restores 正常.
- Empty numeric inputs never print `undefined` or `NaN`. The phrase drops its size clause instead.
- Others and Technologist notes sections are omitted when they are empty or contain only whitespace.
- Switching mode or sex hides sections and also excludes their stale state from the output.
- 清除 returns to the defaults: upper mode, every organ normal, notes empty.

---

### Task 1: Form, renderer and tests

**Files:**
- Create: `tool/abd-us-tech-form.html`
- Test: `tests/test_abd_us_tech_form.cjs`

**Interfaces:**
- Produces the following page globals:
  - `buildFindings(state)`
  - `collectState()`
  - `resetForm()`
- Produces the following DOM hooks:
  - `#output` (textarea)
  - `#copyBtn`
  - `#resetBtn`
  - `input[name=mode]` with values `upper` / `uro`
  - `input[name=sex]` with values `M` / `F`
  - `[data-opt="<organ>.<option>"]` on checkboxes
  - `[data-f="<organ>.<field>"]` on inputs and selects
  - `#notes`

- [ ] **Step 1: Write the failing tests**
  - Default state: the output starts with `Upper abdominal sonography:`; contains `Liver:\r\n- Normal size and echogenicity of the liver parenchyma`; contains `No US evidence of hydronephrosis`; has no `Others:`.
  - Fatty liver (mild) plus GB stones: contains `- Mildly increased echogenicity of the liver parenchyma` and `- Echogenic foci with acoustic shadowing in the gallbladder`, and does not contain the liver normal line.
  - Uro mode, male, prostate 42×34×50: contains `volume estimated to be 37.1 c.c.` and `Urinary bladder:`. Switching to female removes `Prostate:`.
  - Right inguinal hernia plus bilateral pleural effusion: an `Others:` section with both lines.
  - Notes `請醫師注意右腎` appear under `Technologist notes:` exactly as typed.
  - Empty size field: no `undefined`/`NaN` anywhere.
  - Reset brings back the default output.
- [ ] **Step 2: Run** `NODE_PATH=$LOCALAPPDATA/Temp/pwnode/node_modules node tests/test_abd_us_tech_form.cjs`. Expected: FAIL (the file is missing).
- [ ] **Step 3: Implement the page.**
  - Normal and abnormal phrases follow the spec.
  - Normal sentences are copied verbatim from the most frequent historical lines.
- [ ] **Step 4: Run the tests.** Expected: all pass with no page errors.
- [ ] **Step 5: Commit.**

### Task 2: Docs

**Files:**
- Modify: `README.md` (tool list), `tests/` run line

- [ ] Add a README entry with the GitHub Pages URL `https://jieyu166.github.io/rad-workflow/tool/abd-us-tech-form.html` and the test command. Commit.
