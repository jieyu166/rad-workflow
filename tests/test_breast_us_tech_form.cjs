// Run: node tests/test_breast_us_tech_form.cjs (requires playwright and Edge)
const { chromium } = require('playwright');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const html = fs.readFileSync(path.join(__dirname, '../tool/breast-us-tech-form.html'), 'utf8');
const PAGE_URL = 'http://breast-form.localhost/tool/breast-us-tech-form.html';
const SCREENSHOT_DIR = process.env.BREAST_SCREENSHOT_DIR || '';

const out = p => p.evaluate(() => getOutput());
const box = (p, side, item) => p.locator(`[data-opt="${side}.${item}"]`);
const loc = (p, side, item) => p.locator(`[data-loc="${side}.${item}"]`);

(async () => {
    const browser = await chromium.launch({ headless: true, channel: process.env.LDCT_BROWSER || 'msedge' });
    let failed = 0;
    let passed = 0;
    async function test(name, run) {
        const page = await browser.newPage({ viewport: { width: 1400, height: 900 } });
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

    await test('right breast column is on the left of the left breast column', async p => {
        const r = await p.locator('[data-side="R"]').boundingBox();
        const l = await p.locator('[data-side="L"]').boundingBox();
        assert.ok(r.x < l.x, `R x=${r.x} L x=${l.x}`);
        assert.ok(Math.abs(r.y - l.y) < 5, 'side by side');
    });

    await test('default output lists both breasts with no finding', async p => {
        const t = await out(p);
        assert.equal(t, 'Breast sonography:\r\n\r\nRight breast:\r\n- No cyst, nodule or dilated duct noted\r\n\r\nLeft breast:\r\n- No cyst, nodule or dilated duct noted'
            + '\r\n\r\nAxillary lymph nodes:\r\n- No abnormal lymph node in bilateral axillae');
    });

    await test('checked items print with typed location', async p => {
        await box(p, 'R', 'cyst').check();
        await loc(p, 'R', 'cyst').fill('10 o\'clock, 2 cm FN');
        await box(p, 'L', 'duct').check();
        const t = await out(p);
        assert.ok(t.includes('Right breast:\r\n- Cyst: 10 o\'clock, 2 cm FN\r\n\r\nLeft breast:'), t);
        assert.ok(t.includes('Left breast:\r\n- Dilated duct\r\n') || t.endsWith('Left breast:\r\n- Dilated duct'), t);
        assert.ok(!t.includes('Right breast:\r\n- No cyst'), t);
    });

    await test('typing a location auto-checks the item; unchecking drops it', async p => {
        await loc(p, 'L', 'nodule').fill('2 o\'clock');
        assert.ok(await box(p, 'L', 'nodule').isChecked());
        assert.ok((await out(p)).includes('Left breast:\r\n- Nodule: 2 o\'clock'));
        await box(p, 'L', 'nodule').uncheck();
        assert.ok(!(await out(p)).includes('Nodule'));
    });

    await test('per-side notes are copied verbatim and blank notes omitted', async p => {
        await p.locator('[data-notes="R"]').fill('病人自述右乳硬塊\n已標記');
        await p.locator('[data-notes="L"]').fill('   ');
        const t = await out(p);
        assert.ok(t.includes('Right breast:\r\n- No cyst, nodule or dilated duct noted\r\n- 備註: 病人自述右乳硬塊\r\n  已標記'), t);
        assert.ok(!t.includes('Left breast:\r\n- 備註'), t);
        assert.ok(!/[\r\n]/.test(t.replace(/\r\n/g, '')), 'only CRLF');
    });

    await test('notes alone keep the no-finding line; reset restores default', async p => {
        const initial = await out(p);
        await box(p, 'R', 'nodule').check();
        await p.locator('[data-notes="L"]').fill('x');
        await p.locator('#resetBtn').click();
        assert.equal(await out(p), initial);
        assert.equal(await p.locator('[data-notes="L"]').inputValue(), '');
        assert.equal(await p.locator('[data-loc]').evaluateAll(els => els.filter(e => e.value).length), 0);
    });

    await test('lymph node section sits below the breasts, right on the left', async p => {
        const breast = await p.locator('[data-side="R"]').boundingBox();
        const r = await p.locator('[data-ln="R"]').boundingBox();
        const l = await p.locator('[data-ln="L"]').boundingBox();
        assert.ok(r.y > breast.y + breast.height, 'below breasts');
        assert.ok(r.x < l.x, 'right axilla on the left');
    });

    await test('abnormal lymph node on one side with location', async p => {
        await p.locator('[data-lnloc="L"]').fill('level I, 1.5 cm, loss of fatty hilum');
        assert.ok(await p.locator('[data-lnopt="L"]').isChecked());
        let t = await out(p);
        assert.ok(t.endsWith('Axillary lymph nodes:\r\n- Right: No abnormal lymph node\r\n- Left: Abnormal lymph node: level I, 1.5 cm, loss of fatty hilum'), t);
        await p.locator('[data-lnopt="R"]').check();
        t = await out(p);
        assert.ok(t.includes('- Right: Abnormal lymph node\r\n'), t);
        await p.locator('[data-lnopt="L"]').uncheck();
        await p.locator('[data-lnopt="R"]').uncheck();
        assert.ok((await out(p)).endsWith('- No abnormal lymph node in bilateral axillae'));
    });

    await test('91 screening follow-up flag goes right after the header', async p => {
        await p.locator('#flag91').check();
        let t = await out(p);
        assert.ok(t.startsWith('Breast sonography:\r\n- 91 乳篩後續檢查 (screening mammography follow-up)\r\n\r\nRight breast:'), t);
        await p.locator('#flag91').uncheck();
        assert.ok(!(await out(p)).includes('91'));
        await p.locator('#flag91').check();
        await p.locator('#resetBtn').click();
        assert.ok(!(await p.locator('#flag91').isChecked()));
    });

    await test('copy keeps CRLF and no storage is used', async p => {
        await p.context().grantPermissions(['clipboard-read', 'clipboard-write'], { origin: 'http://breast-form.localhost' });
        await loc(p, 'R', 'nodule').fill('9 o\'clock');
        await loc(p, 'L', 'cyst').fill('3 o\'clock');
        await p.locator('#copyBtn').click();
        const clip = await p.evaluate(() => navigator.clipboard.readText());
        assert.equal(clip, await out(p));
        assert.equal(await p.evaluate(() => localStorage.length + document.cookie.length), 0);
        if (SCREENSHOT_DIR) await p.screenshot({ path: path.join(SCREENSHOT_DIR, 'breast-form.png'), fullPage: true });
    });

    await browser.close();
    console.log(`\n${passed} passed, ${failed} failed`);
    process.exit(failed ? 1 : 0);
})();
