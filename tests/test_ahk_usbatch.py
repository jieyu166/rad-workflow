"""usbatch window (USBatch.ahk): crop a folder, then send prompt + images to a local stub server."""
import base64
from http.server import BaseHTTPRequestHandler, HTTPServer
import io
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile
import threading
import unittest

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
SCRIPTS = ROOT / 'ahk-scripts'
AHK = os.environ.get('AHK_V1_EXE', '')
RED, GREEN = (200, 0, 0), (0, 160, 0)
REPLY = '右腎囊腫 "1.2 cm"\n- C:\\new 100% {x} + ! #'


def slice_function(source, name):
    match = re.search(r'^' + re.escape(name) + r'\([^\n]*\)[^\n]*\{.*?^\}', source, re.S | re.M)
    if not match:
        raise AssertionError('function not found: ' + name)
    return match.group(0)


def make_image(path, size=(640, 480), pct=10):
    """Red strip on top (patient information), green below."""
    im = Image.new('RGB', size, GREEN)
    im.paste(RED, (0, 0, size[0], -(-size[1] * pct // 100)))
    im.save(path)


class Stub:
    def __init__(self, reply, status=200):
        stub = self
        self.requests = []

        class Handler(BaseHTTPRequestHandler):
            def do_POST(self):
                body = self.rfile.read(int(self.headers['Content-Length']))
                stub.requests.append((self.path, dict(self.headers), body))
                data = json.dumps(reply, ensure_ascii=False).encode()
                self.send_response(status)
                self.send_header('Content-Type', 'application/json')
                self.send_header('Content-Length', str(len(data)))
                self.end_headers()
                self.wfile.write(data)

            def log_message(self, *args):
                pass
        self.server = HTTPServer(('127.0.0.1', 0), Handler)
        self.url = 'http://127.0.0.1:%d' % self.server.server_port
        threading.Thread(target=self.server.serve_forever, daemon=True).start()

    def close(self):
        self.server.shutdown()
        self.server.server_close()


def run_ahk(tmp, driver, url='http://127.0.0.1:9', shot=False):
    """Runs the real module; only the two API addresses and window visibility are replaced."""
    source = (SCRIPTS / 'USBatch.ahk').read_text(encoding='utf-8-sig')
    for real, path in (('https://api.anthropic.com/v1/messages', '/claude'), ('https://api.openai.com/v1/responses', '/openai')):
        assert source.count(real) == 1
        source = source.replace(real, url + path)
    source = source.replace('Gui, USB:Show, w1000 h665', 'Gui, USB:Show, Hide w1000 h665')
    source = source.replace('Gui, USB:Show\n', 'Gui, USB:Show, Hide\n')
    loop = '    for i, name in names {\n'
    assert source.count(loop) == 1
    source = source.replace(loop, loop + '        Hook("crop")\n')
    (tmp / 'USBatch.ahk').write_text(source, encoding='utf-8-sig')
    shutil.copytree(SCRIPTS / 'usai-prompts' / 'batch', tmp / 'usai-prompts' / 'batch', dirs_exist_ok=True)
    us = (SCRIPTS / 'US.ahk').read_text(encoding='utf-8-sig')
    code = '\n'.join([
        '#NoEnv', '#NoTrayIcon', '#SingleInstance Off', 'FileEncoding, UTF-8',
        'API_KEY := "openai-key"', 'API_KEY3 := "claude-key"',
        'global TEST_OUT := A_ScriptDir . "\\out.txt"', 'Gosub, ShowUSBatch', driver, 'ExitApp',
        'Put(name, value) {\n FileAppend, % name . "=" . StrReplace(StrReplace(value, "`r"), "`n", "|") . "`n", %TEST_OUT%, UTF-8-RAW\n}',
        'Ctl(name, sub := "") {\n GuiControlGet, v, USB:%sub%, %name%\n return v\n}',
        'ActivateHIS() {\n}', HOOK,
        slice_function(us, 'B64EncodeFile').replace('{', '{\n Hook("encode")', 1),
        '#include %A_ScriptDir%\\USBatch.ahk'])
    script = tmp / 'test.ahk'
    script.write_text(code, encoding='utf-8-sig')
    proc = subprocess.run([AHK, '/ErrorStdOut', str(script)], capture_output=True, timeout=60)
    text = (proc.stdout + proc.stderr).decode('utf-8', 'replace')
    if proc.returncode or text.strip():
        raise AssertionError('AHK: %s %s' % (proc.returncode, text))
    return dict(line.split('=', 1) for line in (tmp / 'out.txt').read_text(encoding='utf-8').splitlines())


# Lets a test run a label in the middle of cropping or of building the request, as a real click would.
HOOK = '''Hook(point) {
    global HOOK_AT, HOOK_LABEL
    if (HOOK_AT != point)
        return
    HOOK_AT := ""
    SetTimer, %HOOK_LABEL%, -1
    Sleep, 100
}
CloseReopen:
    Gosub, USBGuiClose
    Gosub, ShowUSBatch
return
'''
CROP = 'USB_State.folder := "%s"\nGuiControl, USB:, USB_TopPct, %s\nGosub, USB_Crop\n'
SEND = '''GuiControl, USB:ChooseString, USB_Model, %s
GuiControl, USB:, USB_Confirmed, 1
Gosub, USB_ConfirmChanged
Put("enabled", Ctl("USB_BtnSend", "Enabled"))
Gosub, USB_Send
Loop, 100 {
    if (!IsObject(USB_State.whr))
        break
    Sleep, 100
}
Put("result", Ctl("USB_Result"))
Put("status", Ctl("USB_Status"))
'''


@unittest.skipUnless(AHK and Path(AHK).exists(), 'AHK_V1_EXE not set')
class USBatchTest(unittest.TestCase):
    def setUp(self):
        self._td = tempfile.TemporaryDirectory(prefix='usbatch-')
        self.addCleanup(self._td.cleanup)
        self.tmp = Path(self._td.name)
        self.folder = self.tmp / 'export'
        self.folder.mkdir()

    def cropped(self):
        return sorted(self.folder.glob('_deid_*/*'))

    def test_crop_removes_strip_and_keeps_originals(self):
        make_image(self.folder / 'IMG_10.jpg')
        make_image(self.folder / 'IMG_2.png', (1280, 961))
        make_image(self.folder / 'IMG_1.png', (4000, 1000))
        (self.folder / 'note.txt').write_text('x')
        (self.folder / 'other_patient').mkdir()
        make_image(self.folder / 'other_patient' / 'a.png')
        before = {p: p.read_bytes() for p in self.folder.rglob('*') if p.is_file()}
        got = run_ahk(self.tmp, CROP % (self.folder, 10) + '''
order := ""
for _, f in USB_State.files
    order .= f.source . ","
Put("order", order)
Put("send", Ctl("USB_BtnSend", "Enabled"))
''')
        self.assertEqual(got['order'], 'IMG_1.png,IMG_2.png,IMG_10.jpg,')
        self.assertEqual(got['send'], '0', 'must be confirmed before sending')
        files = self.cropped()
        self.assertEqual([f.name for f in files], ['001.jpg', '002.jpg', '003.jpg'])
        sizes = [Image.open(f).size for f in files]
        self.assertEqual(sizes, [(2000, 450), (1280, 864), (640, 432)])
        for f in files:
            im = Image.open(f).convert('RGB')
            self.assertEqual(len(im.getexif()), 0)
            for y in (0, 1, im.height - 1):
                r, g, b = im.getpixel((im.width // 2, y))
                self.assertLess(r, 40, '%s row %d still shows the strip' % (f.name, y))
                self.assertGreater(g, 120)
        for p, data in before.items():
            self.assertEqual(p.read_bytes(), data)

    def test_default_cut_on_the_pacs_export_layout(self):
        """Overlay rows measured on real 960x720 exports: accession ends at 79, Srs/Img 91-137, scan starts at 86."""
        im = Image.new('RGB', (960, 720))
        for y0, y1 in ((9, 82), (64, 79)):
            im.paste((255, 0, 0), (0, y0, 960, y1 + 1))
        im.paste((0, 200, 0), (750, 91, 960, 138))
        im.save(self.folder / 'a.png')
        got = run_ahk(self.tmp, 'Put("pct", Ctl("USB_TopPct"))\nPut("model", Ctl("USB_Model"))\n' + CROP.replace('GuiControl, USB:, USB_TopPct, %s\n', '') % self.folder)
        self.assertEqual(got['pct'], '12')
        self.assertEqual(got['model'], 'claude-opus-5-6', 'default model')
        out = Image.open(self.cropped()[0]).convert('RGB')
        self.assertEqual(out.size, (960, 633))
        self.assertLess(max(out.getpixel((x, y))[0] for x in range(0, 960, 7) for y in range(out.height)), 60)
        self.assertGreater(out.getpixel((850, 10))[1], 150, 'Srs/Img must stay')

    def test_only_the_report_part_is_inserted(self):
        got = run_ahk(self.tmp, 'Put("a", USB_ReportPart("Rt 1/2 x`n`n=====CHECK=====`nNeeds review:`n- y"))\nPut("b", USB_ReportPart("pl`tain`n"))\n')
        self.assertEqual(got, {'a': 'Rt 1/2 x', 'b': 'pl ain'})

    def test_bad_image_stops_everything(self):
        make_image(self.folder / '1.png')
        (self.folder / '2.png').write_bytes(b'not an image')
        got = run_ahk(self.tmp, CROP % (self.folder, 10) + '''
GuiControl, USB:, USB_Confirmed, 1
Gosub, USB_ConfirmChanged
Put("files", USB_State.files.Length())
Put("send", Ctl("USB_BtnSend", "Enabled"))
Put("status", Ctl("USB_Status"))
''')
        self.assertEqual((got['files'], got['send']), ('0', '0'))
        self.assertIn('2.png', got['status'])

    def test_recrop_clears_confirmation_and_ignores_old_output(self):
        make_image(self.folder / '1.png')
        got = run_ahk(self.tmp, CROP % (self.folder, 10) + '''
GuiControl, USB:, USB_Confirmed, 1
Gosub, USB_ConfirmChanged
Put("send1", Ctl("USB_BtnSend", "Enabled"))
Sleep, 1100
GuiControl, USB:, USB_TopPct, 0
Gosub, USB_Crop
Put("zero", USB_State.files.Length())
Put("send2", Ctl("USB_BtnSend", "Enabled"))
GuiControl, USB:, USB_TopPct, 20
Gosub, USB_Crop
Put("again", USB_State.files.Length())
Put("send3", Ctl("USB_BtnSend", "Enabled"))
''')
        self.assertEqual([got[k] for k in ('send1', 'zero', 'send2', 'again', 'send3')], ['1', '0', '0', '1', '0'])

    def check_images(self, blocks, get_label, get_data):
        self.assertEqual([get_label(b) for b in blocks[0:-1:2]], ['Image %d:' % (i + 1) for i in range(3)])
        for block, f in zip(blocks[1:-1:2], self.cropped()):
            data = base64.b64decode(get_data(block))
            self.assertEqual(data, f.read_bytes())
            self.assertEqual(Image.open(io.BytesIO(data)).format, 'JPEG')

    def send(self, model, reply, status=200, count=3):
        for i in range(count):
            make_image(self.folder / ('12345678_%d.png' % i))
        stub = Stub(reply, status)
        self.addCleanup(stub.close)
        extra = 'GuiControl, USB:, USB_PromptText, % Ctl("USB_PromptText") . "`n病人 ""A""\\B" . A_Tab . "end"\n'
        got = run_ahk(self.tmp, CROP % (self.folder, 10) + extra + SEND % model, stub.url)
        self.assertEqual(got['enabled'], '1')
        self.assertEqual(len(stub.requests), 1)
        path, headers, body = stub.requests[0]
        self.assertNotIn(b'12345678', body, 'original file names must not be sent')
        self.assertFalse(body.startswith(b'\xef\xbb\xbf'))
        return got, path, {k.lower(): v for k, v in headers.items()}, json.loads(body.decode('utf-8'))

    def test_claude_request_and_reply(self):
        reply = {'content': [{'type': 'thinking', 'thinking': 'hidden'}, {'type': 'text', 'text': REPLY}], 'stop_reason': 'end_turn'}
        got, path, headers, body = self.send('claude-opus-5-6', reply)
        self.assertEqual(path, '/claude')
        self.assertEqual(headers['x-api-key'], 'claude-key')
        self.assertNotIn('authorization', headers)
        self.assertEqual(body['model'], 'claude-opus-5-6')
        self.assertNotIn('thinking', body)
        blocks = body['messages'][0]['content']
        self.check_images(blocks, lambda b: b['text'], lambda b: b['source']['data'])
        prompt = blocks[-1]['text']
        self.assertTrue(prompt.startswith('You draft radiology ultrasound findings'))
        self.assertTrue(prompt.endswith('病人 "A"\\B\tend'), prompt[-40:])
        self.assertEqual(got['result'], REPLY.replace('\n', '|'))
        self.assertIn('完成', got['status'])

    def test_openai_request_and_reply(self):
        reply = {'status': 'completed', 'output': [{'type': 'reasoning', 'summary': []}, {'content': [{'type': 'output_text', 'text': REPLY}]}], 'text': {'format': {'type': 'text'}}}
        got, path, headers, body = self.send('gpt-5.6-terra', reply)
        self.assertEqual(path, '/openai')
        self.assertEqual(headers['authorization'], 'Bearer openai-key')
        self.assertIs(body['store'], False)
        self.check_images(body['input'][0]['content'], lambda b: b['text'], lambda b: b['image_url'].split('base64,')[1])
        self.assertEqual(got['result'], REPLY.replace('\n', '|'))

    def test_truncated_refused_and_http_errors_are_reported(self):
        text = [{'type': 'text', 'text': 'partial'}]
        for i, (reply, status, expected) in enumerate((
                ({'content': text, 'stop_reason': 'max_tokens'}, 200, '截斷'),
                ({'content': [], 'stop_reason': 'refusal'}, 200, '拒絕'),
                ({'error': {'message': 'bad key'}}, 401, 'HTTP 401：bad key'))):
            with self.subTest(expected):
                self.setUp()
                got = self.send('claude-sonnet-5-6', reply, status, count=1)[0]
                self.assertIn('錯誤', got['status'])
                self.assertIn(expected, got['status'])

    def test_unknown_stop_reason_is_not_reported_as_complete(self):
        reply = {'content': [{'type': 'text', 'text': 'partial'}], 'stop_reason': 'model_context_window_exceeded'}
        self.assertIn('錯誤', self.send('claude-opus-5-6', reply, count=1)[0]['status'])
        self.setUp()
        reply = {'status': 'incomplete', 'output': [{'status': 'completed', 'content': [{'type': 'output_text', 'text': 'partial'}]}]}
        self.assertIn('錯誤', self.send('gpt-6-astra', reply, count=1)[0]['status'])

    def test_partial_result_is_marked_and_cannot_be_inserted(self):
        make_image(self.folder / '1.png')
        stub = Stub({'content': [{'type': 'text', 'text': 'partial'}], 'stop_reason': 'max_tokens'})
        self.addCleanup(stub.close)
        got = run_ahk(self.tmp, CROP % (self.folder, 10) + SEND % 'claude-opus-5-6'
                      + 'Gosub, USB_Insert\nPut("insert", Ctl("USB_Status"))\n', stub.url)
        self.assertTrue(got['result'].startswith('【不完整'), got['result'])
        self.assertIn('不能插入', got['insert'])

    def test_new_crop_clears_the_previous_result(self):
        make_image(self.folder / '1.png')
        got = run_ahk(self.tmp, 'GuiControl, USB:, USB_Result, previous patient\n' + CROP % (self.folder, 10)
                      + 'Put("result", Ctl("USB_Result"))\n')
        self.assertEqual(got['result'], '')

    def interrupt_send(self, label):
        make_image(self.folder / '1.png')
        stub = Stub({'content': [{'type': 'text', 'text': 'late'}], 'stop_reason': 'end_turn'})
        self.addCleanup(stub.close)
        got = run_ahk(self.tmp, CROP % (self.folder, 10) + 'HOOK_AT := "encode", HOOK_LABEL := "%s"\n' % label
                      + SEND % 'claude-opus-5-6' + 'Sleep, 700\nPut("late", Ctl("USB_Result"))\n', stub.url)
        self.assertEqual(got['enabled'], '1')
        self.assertEqual(stub.requests, [], 'nothing may be sent after cancel or close')
        self.assertEqual(got['late'], '')
        return got

    def test_cancel_while_preparing_sends_nothing(self):
        self.assertIn('取消', self.interrupt_send('USB_Cancel')['status'])

    def test_close_while_preparing_sends_nothing(self):
        self.assertIn('請先選擇', self.interrupt_send('CloseReopen')['status'])

    def test_reopened_window_is_not_filled_by_the_old_crop(self):
        for i in range(2):
            make_image(self.folder / ('%d.png' % i))
        got = run_ahk(self.tmp, 'HOOK_AT := "crop", HOOK_LABEL := "CloseReopen"\n' + CROP % (self.folder, 10) + '''
Put("files", USB_State.files.Length())
Put("confirm", Ctl("USB_Confirmed", "Enabled"))
Put("crop", Ctl("USB_BtnCrop", "Enabled"))
Put("status", Ctl("USB_Status"))
''')
        self.assertEqual((got['files'], got['confirm'], got['crop']), ('0', '0', '1'))
        self.assertIn('請先選擇', got['status'])

    def test_reopening_a_hidden_window_keeps_its_work(self):
        make_image(self.folder / '1.png')
        got = run_ahk(self.tmp, CROP % (self.folder, 10) + '''
GuiControl, USB:, USB_Result, draft
Gui, USB:Hide
Gosub, ShowUSBatch
Put("files", USB_State.files.Length())
Put("result", Ctl("USB_Result"))
''')
        self.assertEqual(got, {'files': '1', 'result': 'draft'})

    def test_long_reply_and_many_images(self):
        long = '- 肝臟 finding line\n' * 3000
        got = self.send('claude-opus-5-6', {'content': [{'type': 'text', 'text': long}], 'stop_reason': 'end_turn'}, count=60)
        self.assertEqual(len(got[3]['messages'][0]['content']), 121)
        self.assertEqual(got[0]['result'].count('肝臟'), 3000)

    def test_no_local_name_shadows_a_global_of_other_scripts(self):
        # AHK v1 names are case-insensitive and "global x" at file level applies inside functions too.
        names = set()
        for path in list(SCRIPTS.glob('*.ahk')) + list((ROOT / 'hgh-bowel').glob('*.ahk')):
            if path.name == 'USBatch.ahk':
                continue
            for line in re.findall(r'^global\s+(.*)', path.read_text(encoding='utf-8-sig', errors='replace'), re.M | re.I):
                names |= {m.lower() for m in re.findall(r'(?:^|,)\s*(\w+)', line)}
        source = (SCRIPTS / 'USBatch.ahk').read_text(encoding='utf-8-sig')
        body = re.sub(r'"[^"\n]*"', '', source[source.index('USB_NewState() {'):])
        used = {w.lower() for w in re.findall(r'[A-Za-z_]\w*', body)}
        self.assertEqual(used & names, {'api_key', 'api_key3'}, 'only the two keys are shared on purpose')

    def test_every_prompt_is_listed_and_loads(self):
        names = sorted(p.stem for p in (SCRIPTS / 'usai-prompts' / 'batch').glob('*.md') if not p.name.startswith('_'))
        self.assertGreaterEqual(len(names), 4)
        got = run_ahk(self.tmp, 'Put("first", Ctl("USB_PromptText"))\n' + '\n'.join(
            'GuiControl, USB:ChooseString, USB_Prompt, %s\nGosub, USB_LoadPromptText\nPut("p%d", Ctl("USB_PromptText"))' % (n, i)
            for i, n in enumerate(names)))
        self.assertTrue(got['first'])
        self.assertEqual(len({got['p%d' % i] for i in range(len(names))}), len(names))


if __name__ == '__main__':
    unittest.main()
