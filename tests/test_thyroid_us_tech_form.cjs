// Run: node tests/test_thyroid_us_tech_form.cjs (requires playwright and Edge)
const { chromium } = require('playwright');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const html = fs.readFileSync(path.join(__dirname, '../tool/thyroid-us-tech-form.html'), 'utf8');
const PAGE_URL = 'http://thyroid-form.localhost/tool/thyroid-us-tech-form.html';
const SCREENSHOT_DIR = process.env.THYROID_SCREENSHOT_DIR || '';

const out = p => p.evaluate(() => getOutput());
const box = (p, side, item) => p.locator(`[data-opt="${side}.${item}"]`);
const loc = (p, side, item) => p.locator(`[data-loc="${side}.${item}"]`);
// Normal/abnormal radios for lymph nodes and salivary glands: data-st="ln.R" value=normal|abnormal
const st = (p, key, value) => p.locator(`[data-st="${key}"][value="${value}"]`);
const stLoc = (p, key) => p.locator(`[data-stloc="${key}"]`);

const DEFAULT = [
    'Thyroid sonography:',
    '',
    'Right thyroid lobe:',
    '- No cyst or nodule noted',
    '',
    'Left thyroid lobe:',
    '- No cyst or nodule noted',
    '',
    'Isthmus:',
    '- No cyst or nodule noted',
    '',
    'Neck lymph nodes:',
    '- No abnormal lymph node in bilateral neck',
    '',
    'Salivary glands:',
    '- No abnormality of bilateral salivary glands',
].join('\r\n');

(async () => {
    const browser = await chromium.launch({ headless: true, channel: process.env.LDCT_BROWSER || 'msedge' });
    let failed = 0;
    let passed = 0;
    async function test(name, run) {
        const page = await browser.newPage({ viewport: { width: 1400, height: 1000 } });
        const errors = [];
        page.on('pageerror', e => errors.push(e.message));
        await page.route('**/*', route => (route.request().url() === PAGE_URL
            ? route.fulfill({ status: 200, contentType: 'text/html; charset=utf-8', body: html })
            : route.abort()));
        try {
            await page.goto(PAGE_URL);
            await run(page);
            assert.deepEqual(errors, [], 'page errors');
            passed++;
            console.log('PASS', name);
        } catch (e) {
            failed++;
            console.log('FAIL', name, '\n  ', e.message.split('\n').slice(0, 6).join('\n   '));
        } finally {
            await page.close();
        }
    }

    await test('layout: right lobe left, lymph then salivary then other findings below', async p => {
        const r = await p.locator('[data-side="R"]').boundingBox();
        const l = await p.locator('[data-side="L"]').boundingBox();
        const lnR = await p.locator('[data-stbox="ln.R"]').boundingBox();
        const lnL = await p.locator('[data-stbox="ln.L"]').boundingBox();
        const sg = await p.locator('[data-stbox="sg.R"]').boundingBox();
        const other = await p.locator('#otherNeck').boundingBox();
        const m = await p.locator('[data-side="M"]').boundingBox();
        assert.ok(r.x < m.x && m.x < l.x && Math.abs(r.y - l.y) < 5 && Math.abs(m.y - r.y) < 5, 'right | isthmus | left');
        assert.ok(lnR.y > r.y + r.height && lnR.x < lnL.x, 'lymph below, right first');
        assert.ok(sg.y > lnR.y, 'salivary below lymph');
        assert.ok(other.y > sg.y, 'other findings below salivary');
    });

    await test('default output is all normal', async p => {
        assert.equal(await out(p), DEFAULT);
        assert.ok(await st(p, 'ln.R', 'normal').isChecked());
        assert.ok(await st(p, 'sg.L', 'normal').isChecked());
    });

    await test('thyroid cyst and nodule with location; typing auto-checks', async p => {
        await box(p, 'R', 'cyst').check();
        await loc(p, 'L', 'nodule').fill('upper pole, 1.2 cm');
        assert.ok(await box(p, 'L', 'nodule').isChecked());
        const t = await out(p);
        assert.ok(t.includes('Right thyroid lobe:\r\n- Cyst\r\n\r\nLeft thyroid lobe:\r\n- Nodule: upper pole, 1.2 cm\r\n'), t);
        await box(p, 'L', 'nodule').uncheck();
        assert.ok((await out(p)).includes('Left thyroid lobe:\r\n- No cyst or nodule noted'));
    });

    await test('isthmus size, cyst and nodule', async p => {
        await p.locator('#isthmusSize').fill('0.4 cm');
        await loc(p, 'M', 'nodule').fill('0.6 cm');
        assert.ok(await box(p, 'M', 'nodule').isChecked());
        let t = await out(p);
        assert.ok(t.includes('Left thyroid lobe:\r\n- No cyst or nodule noted\r\n\r\nIsthmus:\r\n- Size: 0.4 cm\r\n- Nodule: 0.6 cm\r\n\r\nNeck lymph nodes:'), t);
        await box(p, 'M', 'nodule').uncheck();
        await box(p, 'M', 'cyst').check();
        t = await out(p);
        assert.ok(t.includes('Isthmus:\r\n- Size: 0.4 cm\r\n- Cyst\r\n'), t);
        await p.locator('#isthmusSize').fill('  ');
        assert.ok((await out(p)).includes('Isthmus:\r\n- Cyst\r\n'));
    });

    await test('abnormal lymph node on one side', async p => {
        await stLoc(p, 'ln.L').fill('level III, 1.0 cm');
        assert.ok(await st(p, 'ln.L', 'abnormal').isChecked(), 'typing selects abnormal');
        let t = await out(p);
        assert.ok(t.includes('Neck lymph nodes:\r\n- Right: No abnormal lymph node\r\n- Left: Abnormal lymph node: level III, 1.0 cm\r\n'), t);
        await st(p, 'ln.L', 'normal').check();
        t = await out(p);
        assert.ok(t.includes('Neck lymph nodes:\r\n- No abnormal lymph node in bilateral neck'), t);
    });

    await test('abnormal salivary gland and other neck findings', async p => {
        await st(p, 'sg.R', 'abnormal').check();
        await stLoc(p, 'sg.R').fill('parotid, 0.8 cm hypoechoic nodule');
        await p.locator('#otherNeck').fill('Thyroglossal duct cyst suspected\n\n');
        const t = await out(p);
        assert.ok(t.includes('Salivary glands:\r\n- Right: Abnormal: parotid, 0.8 cm hypoechoic nodule\r\n- Left: Normal'), t);
        assert.ok(t.endsWith('Other neck findings:\r\n- Thyroglossal duct cyst suspected'), JSON.stringify(t.slice(-80)));
    });

    await test('per-side thyroid notes verbatim; blank omitted', async p => {
        await p.locator('[data-notes="R"]').fill('病人曾開刀\n右葉較小');
        await p.locator('[data-notes="L"]').fill('  ');
        const t = await out(p);
        assert.ok(t.includes('Right thyroid lobe:\r\n- No cyst or nodule noted\r\n- 備註: 病人曾開刀\r\n  右葉較小'), t);
        assert.ok(!t.includes('Left thyroid lobe:\r\n- No cyst or nodule noted\r\n- 備註'), t);
        assert.ok(!/[\r\n]/.test(t.replace(/\r\n/g, '')), 'only CRLF');
    });

    await test('reset restores defaults', async p => {
        await box(p, 'R', 'nodule').check();
        await st(p, 'ln.R', 'abnormal').check();
        await p.locator('#otherNeck').fill('x');
        await p.locator('#isthmusSize').fill('0.3 cm');
        await p.locator('#resetBtn').click();
        assert.equal(await out(p), DEFAULT);
        assert.equal(await p.locator('#otherNeck').inputValue(), '');
        assert.equal(await p.locator('#isthmusSize').inputValue(), '');
    });

    await test('copy keeps CRLF and no storage is used', async p => {
        await p.context().grantPermissions(['clipboard-read', 'clipboard-write'], { origin: 'http://thyroid-form.localhost' });
        await loc(p, 'R', 'nodule').fill('mid pole');
        await stLoc(p, 'ln.R').fill('level II');
        await p.locator('#copyBtn').click();
        assert.equal(await p.evaluate(() => navigator.clipboard.readText()), await out(p));
        assert.equal(await p.evaluate(() => localStorage.length + document.cookie.length), 0);
        if (SCREENSHOT_DIR) await p.screenshot({ path: path.join(SCREENSHOT_DIR, 'thyroid-form.png'), fullPage: true });
    });

    await browser.close();
    console.log(`\n${passed} passed, ${failed} failed`);
    process.exit(failed ? 1 : 0);
})();
