// Run: node tests/test_abd_us_tech_form.cjs (requires playwright and Edge)
const { chromium } = require('playwright');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const html = fs.readFileSync(path.join(__dirname, '../tool/abd-us-tech-form.html'), 'utf8');
const PAGE_URL = 'http://abd-form.localhost/tool/abd-us-tech-form.html';
const SCREENSHOT_DIR = process.env.ABD_SCREENSHOT_DIR || '';

const out = p => p.evaluate(() => getOutput());
const opt = (p, key) => p.locator(`[data-opt="${key}"]`).check();
const field = (p, key, row = 0) => p.locator(`[data-f="${key}"]`).nth(row);
// Radios are visually hidden inside segmented labels, so click the label.
const pick = (p, key, value, row = 0) =>
    p.locator(`label:has(> [data-f="${key}"][value="${value}"])`).nth(row).click();
const radio = (p, name, value) => p.locator(`label:has(> input[name=${name}][value=${value}])`).click();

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

    await test('default output is all-normal upper abdomen', async p => {
        const t = await out(p);
        assert.ok(t.startsWith('Upper abdominal sonography:\r\n'), t.slice(0, 60));
        assert.ok(t.includes('Liver:\r\n- Normal size and echogenicity of the liver parenchyma'));
        assert.ok(t.includes('Biliary trees:\r\n- No evidence of biliary tract dilatation'));
        assert.ok(t.includes('Gallbladder:\r\n- Well distended with smooth wall'));
        assert.ok(t.includes('Pancreas:\r\n- Normal size and echogenicity of the visible pancreas'));
        assert.ok(t.includes('Spleen:\r\n- Normal size and echogenicity'));
        assert.ok(t.includes('- No US evidence of hydronephrosis'));
        assert.ok(!t.includes('Others:'));
        assert.ok(!t.includes('Urinary bladder:'));
        assert.ok(!t.includes('Technologist notes:'));
        assert.ok(!/[\r\n]/.test(t.replace(/\r\n/g, '')), 'only CRLF line breaks');
    });

    await test('fatty liver and gallstones replace normal lines', async p => {
        await opt(p, 'liver.fatty');
        await opt(p, 'gb.stone');
        const t = await out(p);
        assert.ok(t.includes('- Mildly increased echogenicity of the liver parenchyma'));
        assert.ok(t.includes('- Echogenic foci with acoustic shadowing in the gallbladder'));
        assert.ok(!t.includes('Normal size and echogenicity of the liver parenchyma'));
        assert.ok(!t.includes('Well distended with smooth wall'));
        await pick(p, 'liver.fatty.grade', 'moderate');
        assert.ok((await out(p)).includes('- Moderately increased echogenicity of the liver parenchyma'));
    });

    await test('normal button clears abnormal options of that organ', async p => {
        await opt(p, 'liver.fatty');
        await opt(p, 'liver.coarse');
        await p.locator('[data-normal="liver"]').click();
        const t = await out(p);
        assert.ok(t.includes('Liver:\r\n- Normal size and echogenicity of the liver parenchyma'));
        assert.equal(await p.locator('[data-opt^="liver."]:checked').count(), 0);
    });

    await test('liver nodules repeat rows with size and Srs/Img', async p => {
        await opt(p, 'liver.nodule');
        await field(p, 'liver.nodule.seg').fill('6');
        await field(p, 'liver.nodule.size').fill('1.2');
        await field(p, 'liver.nodule.img').fill('1/23');
        await p.locator('[data-add="liver.nodule"]').click();
        await pick(p, 'liver.nodule.echo', 'hypo', 1);
        await field(p, 'liver.nodule.seg', 1).fill('8');
        const t = await out(p);
        assert.ok(t.includes('- A hyperechoic nodule in segment 6 of the liver, measuring 1.2 cm (Srs/Img:1/23)'), t);
        assert.ok(t.includes('- A hypoechoic nodule in segment 8 of the liver\r\n'), t);
    });

    await test('empty numeric fields never leak undefined or NaN', async p => {
        for (const k of ['liver.cyst', 'liver.nodule', 'gb.polyp', 'kidneys.stone', 'kidneys.cyst', 'spleen.enlarged', 'panc.cyst', 'bili.cbd'])
            await opt(p, k);
        await radio(p, 'mode', 'uro');
        await radio(p, 'sex', 'M');
        await opt(p, 'others.adrenal');
        const t = await out(p);
        assert.ok(!/undefined|NaN|null/.test(t), t);
        assert.ok(t.includes('- Gallbladder polyp\r\n'), t);
        assert.ok(t.includes('- Enlarged spleen\r\n'), t);
    });

    await test('kidney sizes, hydronephrosis and bilateral stones', async p => {
        await field(p, 'kidneys._.r').fill('10.4');
        await field(p, 'kidneys._.l').fill('9.8');
        let t = await out(p);
        assert.ok(t.includes('Kidneys:\r\n- Kidney length (right: 10.4 cm; left: 9.8 cm)\r\n- No US evidence of hydronephrosis'), t);
        await opt(p, 'kidneys.hydro');
        await pick(p, 'kidneys.hydro.side', 'L');
        await opt(p, 'kidneys.stone');
        await pick(p, 'kidneys.stone.side', 'B');
        await field(p, 'kidneys.stone.size').fill('1.8');
        t = await out(p);
        assert.ok(t.includes('- Mild dilatation of the left renal collecting system'), t);
        assert.ok(t.includes('- Echogenic foci with posterior acoustic shadowing in both kidneys, up to 1.8 cm'), t);
        assert.ok(!t.includes('No US evidence of hydronephrosis'), t);
    });

    await test('urotract male shows bladder and prostate with volume', async p => {
        await radio(p, 'mode', 'uro');
        await radio(p, 'sex', 'M');
        await field(p, 'prostate._.l').fill('42');
        await field(p, 'prostate._.w').fill('34');
        await field(p, 'prostate._.h').fill('50');
        await opt(p, 'prostate.calc');
        await opt(p, 'bladder.wall');
        let t = await out(p);
        assert.ok(t.startsWith('Urotract sonography:\r\n'));
        assert.ok(t.includes('Urinary bladder:\r\n- Mild urinary bladder wall thickening'), t);
        assert.ok(t.includes('Prostate:\r\n- Prostate measuring 42x34x50 mm in size with volume estimated to be 37.1 c.c.\r\n- Echogenic foci within prostate parenchyma'), t);
        await radio(p, 'sex', 'F');
        t = await out(p);
        assert.ok(!t.includes('Prostate'), t);
        await radio(p, 'mode', 'upper');
        t = await out(p);
        assert.ok(!t.includes('Urinary bladder'), t);
    });

    await test('hernia and pleural effusion go to Others', async p => {
        await opt(p, 'others.hernia');
        await pick(p, 'others.hernia.side', 'R');
        await opt(p, 'others.effusion');
        await pick(p, 'others.effusion.side', 'B');
        await opt(p, 'others.free');
        await field(p, 'others.free.text').fill('   ');
        const t = await out(p);
        assert.ok(t.includes('Others:\r\n- Bilateral pleural effusion\r\n- Right inguinal hernia'), t);
        assert.ok(!/- \s*\r\n/.test(t), 'blank free-text line must be dropped');
    });

    await test('technologist notes are copied verbatim', async p => {
        await p.locator('#notes').fill('請醫師注意右腎\n病人無法憋尿');
        let t = await out(p);
        assert.ok(t.endsWith('Technologist notes:\r\n請醫師注意右腎\r\n病人無法憋尿'), JSON.stringify(t.slice(-60)));
        await p.locator('#notes').fill('  \n ');
        t = await out(p);
        assert.ok(!t.includes('Technologist notes:'));
    });

    await test('reset restores defaults', async p => {
        const initial = await out(p);
        await radio(p, 'mode', 'uro');
        await opt(p, 'liver.fatty');
        await p.locator('#notes').fill('x');
        await p.locator('#resetBtn').click();
        assert.equal(await out(p), initial);
        assert.equal(await p.locator('#notes').inputValue(), '');
        assert.ok(await p.locator('input[name=mode][value=upper]').isChecked());
    });

    await test('copy button puts output on clipboard and no storage is used', async p => {
        await p.context().grantPermissions(['clipboard-read', 'clipboard-write'], { origin: 'http://abd-form.localhost' });
        await opt(p, 'gb.postop');
        await p.locator('#copyBtn').click();
        const clip = await p.evaluate(() => navigator.clipboard.readText());
        assert.equal(clip, await out(p));
        assert.ok(clip.includes('- Post-surgical changes, gallbladder not visualized'));
        assert.equal(await p.evaluate(() => localStorage.length + document.cookie.length), 0);
        if (SCREENSHOT_DIR) await p.screenshot({ path: path.join(SCREENSHOT_DIR, 'abd-form.png'), fullPage: true });
    });

    await browser.close();
    console.log(`\n${passed} passed, ${failed} failed`);
    process.exit(failed ? 1 : 0);
})();
