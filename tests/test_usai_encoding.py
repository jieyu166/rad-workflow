"""usaigui must decode the LLM reply as UTF-8 even when the server names no charset. Local stub only."""
import http.server
import json
import os
import subprocess
import tempfile
import threading
import unittest
from pathlib import Path

from test_usai_models import function, SOURCE

HELPERS = ['USAICancelJob', 'BuildOpenAIResponsesJSON', 'JEscape', 'ParseOpenAIResponse', 'RegGet', 'JsonUnescape',
           'DecodeUnicodeEscapes', 'HexToInt', 'UnicodeChar']
TEXT = "Rt 1/2: 19.6 \u00d7 10.0 mm at 1 o\u2019clock. \u4e3b\u8981\u9451\u5225\u8a3a\u65b7\uff1a\u6d78\u6f64\u6027\u4e73\u764c\u3002"

CODE = r'''#NoEnv
#NoTrayIcon
#SingleInstance Off
Gui, USAIG:New
Gui, USAIG:Add, Edit, vUSAIResult w600 h200
Gui, USAIG:Add, Text, vUSAIStatus
Gui, USAIG:Add, Button, vUSAIAnalyzeBtn, Analyze
StartOpenAIBackgroundJob("TEST_KEY", "test-model", "PROMPT", [])
g_USAI_StartTick := A_TickCount
Loop, 200 {
    if FileExist(g_USAI_Job.result)
        break
    Sleep, 50
}
Gosub, CheckOpenAIResult
GuiControlGet, shown, USAIG:, USAIResult
FileAppend, %shown%, OUTPUT, UTF-8
USAICancelJob()
ExitApp
'''


@unittest.skipUnless(Path(os.environ.get('AHK_V1_EXE', '')).is_file(), 'AHK_V1_EXE not set')
class EncodingTests(unittest.TestCase):
    def analyze(self, status, body, content_type):
        class Handler(http.server.BaseHTTPRequestHandler):
            def do_POST(self):
                self.rfile.read(int(self.headers['Content-Length']))
                self.send_response(status)
                self.send_header('Content-Type', content_type)
                self.send_header('Content-Length', str(len(body)))
                self.end_headers()
                self.wfile.write(body)

            def log_message(self, *args):
                pass

        server = http.server.HTTPServer(('127.0.0.1', 0), Handler)
        threading.Thread(target=server.serve_forever, daemon=True).start()
        self.addCleanup(server.server_close)
        self.addCleanup(server.shutdown)
        source = SOURCE.read_text(encoding='utf-8-sig')
        start = function(source, 'StartOpenAIBackgroundJob')
        real = 'https://api.openai.com/v1/responses'
        self.assertEqual(start.count(real), 1)
        start = start.replace(real, 'http://127.0.0.1:%d/' % server.server_port)
        callback = source[source.index('CheckOpenAIResult:\n'):source.index('\nUSAIPromptFileName(')]
        with tempfile.TemporaryDirectory(prefix='usai-enc-') as td:
            out = Path(td) / 'out.txt'
            parts = '\n'.join([start, callback] + [function(source, n) for n in HELPERS])
            script = Path(td) / 't.ahk'
            script.write_text(CODE.replace('OUTPUT', str(out)) + parts.replace('A_Temp', '"' + td + '"'), encoding='utf-8-sig')
            r = subprocess.run([os.environ['AHK_V1_EXE'], '/ErrorStdOut', str(script)], capture_output=True, timeout=25)
            self.assertEqual(r.returncode, 0, (r.stdout + r.stderr).decode(errors='replace'))
            return out.read_text(encoding='utf-8-sig')

    def test_reply_is_utf8_with_or_without_charset(self):
        body = json.dumps({'status': 'completed', 'output': [{'content': [{'type': 'output_text', 'text': TEXT}]}]},
                          ensure_ascii=False).encode('utf-8')
        for content_type in ('application/json', 'application/json; charset=utf-8'):
            with self.subTest(content_type):
                self.assertEqual(self.analyze(200, body, content_type), TEXT)

    def test_error_reply_is_readable(self):
        got = self.analyze(400, '{"error":{"message":"\u984d\u5ea6\u4e0d\u8db3"}}'.encode('utf-8'), 'application/json')
        self.assertTrue(got.startswith('HTTP_ERROR 400'), got)
        self.assertIn('\u984d\u5ea6\u4e0d\u8db3', got)

    def test_empty_error_reply_still_reports_the_status(self):
        self.assertTrue(self.analyze(502, b'', 'text/html').startswith('HTTP_ERROR 502'))


if __name__ == '__main__':
    unittest.main()
