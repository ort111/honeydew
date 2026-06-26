#!/usr/bin/env python3
"""Local static server for the Honey Dew Lodge site mirror."""

import argparse
import functools
import http.server
import os
import socketserver


class HoneydewHandler(http.server.SimpleHTTPRequestHandler):
    """Serve static files and map / to index.html."""

    def do_GET(self):
        if self.path in ("", "/"):
            self.path = "/index.html"
        return super().do_GET()

    def end_headers(self):
        self.send_header("Cache-Control", "no-cache")
        super().end_headers()


def main():
    parser = argparse.ArgumentParser(description="Serve Honey Dew Lodge locally")
    parser.add_argument("--port", type=int, default=8081, help="Port (default: 8081)")
    args = parser.parse_args()

    site_dir = os.path.join(os.path.dirname(os.path.abspath(__file__)), "honeydewlodge.com")
    os.chdir(site_dir)

    handler = functools.partial(HoneydewHandler, directory=site_dir)
    with socketserver.TCPServer(("", args.port), handler) as httpd:
        print(f"Serving Honey Dew Lodge at http://localhost:{args.port}/")
        print(f"Document root: {site_dir}")
        print("Press Ctrl+C to stop.")
        try:
            httpd.serve_forever()
        except KeyboardInterrupt:
            print("\nStopped.")


if __name__ == "__main__":
    main()
