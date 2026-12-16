#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
AstrBot Dashboard 抗卡死反向代理
--------------------------------------------------
背景：AstrBot 主事件循环偶尔被重任务阻塞数十秒，
      导致 6185 端口直接 abort（浏览器 ERR_CONNECTION_ABORTED）。
方案：本代理独立进程运行，监听 6186，把请求转发到 127.0.0.1:6185。
      - 上游慢/卡时，代理自身不阻塞（ThreadingHTTPServer）
      - 连接被上游中断时，代理返回 502/504 的可读提示，而不是直接 abort
      - 支持 HTTP GET/POST/PUT/DELETE、请求体、长超时
用法：python3 dashboard_proxy.py
访问：http://<设备IP>:6186/
"""
import http.server
import socketserver
import socket
import sys
import urllib.request
import urllib.error
import time

UPSTREAM_HOST = "127.0.0.1"
UPSTREAM_PORT = 6185
LISTEN_HOST = "0.0.0.0"
LISTEN_PORT = 6186
UPSTREAM_TIMEOUT = 120  # 秒，给足上游恢复时间


class ProxyHandler(http.server.BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"
    server_version = "AstrBotProxy/1.0"

    def log_message(self, fmt, *args):
        sys.stderr.write("[proxy %s] %s\n" % (time.strftime("%H:%M:%S"), fmt % args))
        sys.stderr.flush()

    # ---- 公共转发 ----
    def _forward(self):
        t0 = time.time()
        body = None
        cl = self.headers.get("Content-Length")
        if cl:
            try:
                n = int(cl)
                if n > 0:
                    body = self.rfile.read(n)
            except Exception:
                body = None

        url = "http://%s:%d%s" % (UPSTREAM_HOST, UPSTREAM_PORT, self.path)
        req = urllib.request.Request(url, data=body, method=self.command)

        # 复制请求头（剔除 hop-by-hop 及 Host）
        for k, v in self.headers.items():
            lk = k.lower()
            if lk in ("host", "connection", "keep-alive", "proxy-connection",
                      "transfer-encoding", "upgrade", "content-length"):
                continue
            req.add_header(k, v)

        try:
            resp = urllib.request.urlopen(req, timeout=UPSTREAM_TIMEOUT)
            data = resp.read()
            status = resp.status
            headers = resp.headers
        except urllib.error.HTTPError as e:
            data = e.read() if hasattr(e, "read") else b""
            status = e.code
            headers = e.headers
        except (urllib.error.URLError, socket.timeout, ConnectionError, OSError) as e:
            # 上游卡死/中断：返回可读错误而不是直接断连
            msg = ("AstrBot 后端暂时无响应（可能正在执行重任务）。\n"
                   "上游错误: %s\n请稍后刷新，或等待后端恢复。\n" % e).encode("utf-8")
            self.send_response(504)
            self.send_header("Content-Type", "text/plain; charset=utf-8")
            self.send_header("Content-Length", str(len(msg)))
            self.send_header("Connection", "close")
            self.end_headers()
            self.wfile.write(msg)
            self.log_message("504 upstream error: %s (%s) %.2fs", self.path, e, time.time() - t0)
            return

        self.send_response(status)
        hdr_skip = ("connection", "keep-alive", "transfer-encoding",
                    "content-encoding", "content-length")
        for k, v in headers.items():
            if k.lower() in hdr_skip:
                continue
            self.send_header(k, v)
        self.send_header("Content-Length", str(len(data)))
        self.send_header("Connection", "close")
        self.end_headers()
        try:
            self.wfile.write(data)
        except Exception as e:
            self.log_message("client write failed: %s", e)
        self.log_message("%s %s -> %d (%d bytes) %.2fs",
                         self.command, self.path, status, len(data), time.time() - t0)

    do_GET = _forward
    do_POST = _forward
    do_PUT = _forward
    do_DELETE = _forward
    do_PATCH = _forward
    do_HEAD = _forward
    do_OPTIONS = _forward


class ThreadingServer(socketserver.ThreadingMixIn, http.server.HTTPServer):
    daemon_threads = True
    allow_reuse_address = True


def main():
    srv = ThreadingServer((LISTEN_HOST, LISTEN_PORT), ProxyHandler)
    sys.stderr.write("AstrBot proxy listening on %s:%d -> %s:%d\n"
                     % (LISTEN_HOST, LISTEN_PORT, UPSTREAM_HOST, UPSTREAM_PORT))
    sys.stderr.flush()
    try:
        srv.serve_forever()
    except KeyboardInterrupt:
        pass


if __name__ == "__main__":
    main()
