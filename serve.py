#!/usr/bin/env python3
"""Simple static file server for the FBX viewer."""

import argparse
import http.server
import os
import socket
import socketserver

ROOT = os.path.dirname(os.path.abspath(__file__))
DEFAULT_PORT = 8080


class Handler(http.server.SimpleHTTPRequestHandler):
    def __init__(self, *args, **kwargs):
        super().__init__(*args, directory=ROOT, **kwargs)

    def end_headers(self):
        self.send_header("Access-Control-Allow-Origin", "*")
        super().end_headers()


class ReusableTCPServer(socketserver.TCPServer):
    allow_reuse_address = True


def port_available(port: int) -> bool:
    with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as sock:
        sock.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
        try:
            sock.bind(("", port))
            return True
        except OSError:
            return False


def find_port(start: int, attempts: int = 20) -> int:
    for port in range(start, start + attempts):
        if port_available(port):
            return port
    raise OSError(f"No free port found in range {start}-{start + attempts - 1}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="Serve the FBX viewer")
    parser.add_argument(
        "-p",
        "--port",
        type=int,
        default=DEFAULT_PORT,
        help=f"Port to listen on (default: {DEFAULT_PORT})",
    )
    parser.add_argument(
        "--find-port",
        action="store_true",
        help="If the requested port is busy, use the next available port",
    )
    args = parser.parse_args()

    os.chdir(ROOT)

    port = args.port
    if args.find_port:
        port = find_port(args.port)
    elif not port_available(port):
        print(f"Port {port} is already in use.")
        print("Either stop the other process, or run:")
        print("  python3 serve.py --find-port")
        print(f"  python3 serve.py -p {port + 1}")
        raise SystemExit(1)

    with ReusableTCPServer(("", port), Handler) as httpd:
        print(f"Serving FBX viewer at http://localhost:{port}/")
        print("Press Ctrl+C to stop.")
        httpd.serve_forever()
