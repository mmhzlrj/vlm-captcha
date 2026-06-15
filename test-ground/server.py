"""验证码复刻测试场 — 8 种主流类型各一个 HTML 页面，路由分发。"""
import http.server
import socketserver
import os

PORT = 8765
ROOT = os.path.dirname(os.path.abspath(__file__))

class Handler(http.server.SimpleHTTPRequestHandler):
    def do_GET(self):
        if self.path.startswith('/captcha/'):
            ctype = self.path.split('/captcha/')[1].split('?')[0].rstrip('/')
            html_path = os.path.join(ROOT, 'pages', f'{ctype}.html')
            if os.path.exists(html_path):
                self.send_response(200)
                self.send_header('Content-Type', 'text/html; charset=utf-8')
                self.end_headers()
                with open(html_path, 'rb') as f:
                    self.wfile.write(f.read())
                return
        if self.path == '/' or self.path == '/index.html':
            self.send_response(200)
            self.send_header('Content-Type', 'text/html; charset=utf-8')
            self.end_headers()
            with open(os.path.join(ROOT, 'index.html'), 'rb') as f:
                self.wfile.write(f.read())
            return
        return super().do_GET()
    def log_message(self, *a, **kw):
        pass

if __name__ == '__main__':
    os.chdir(ROOT)
    with socketserver.TCPServer(('0.0.0.0', PORT), Handler) as httpd:
        print(f"Captcha test ground on :{PORT}", flush=True)
        httpd.serve_forever()
