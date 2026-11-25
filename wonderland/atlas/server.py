import json
from http.server import BaseHTTPRequestHandler, HTTPServer
from typing import Any

from wonderland.atlas.registry import AtlasRegistry


class AetherHUDHandler(BaseHTTPRequestHandler):
    registry: AtlasRegistry = AtlasRegistry()

    def do_GET(self) -> None:
        if self.path == "/api/atlas/entities":
            entities = [e.__dict__ for e in self.registry.query()]
            body = json.dumps(entities, indent=2).encode("utf-8")
            self.send_response(200)
            self.send_header("Content-Type", "application/json")
            self.send_header("X-Aura-Accent", "#B00040")
            self.end_headers()
            self.wfile.write(body)
        else:
            self.send_response(404)
            self.end_headers()
            self.wfile.write(b"Not Found")

    def log_message(self, format: str, *args: Any) -> None:
        # Suppress default stdout logging for clean execution
        pass


def run_hud_server(port: int = 8484) -> None:
    server = HTTPServer(("127.0.0.1", port), AetherHUDHandler)
    server.serve_forever()
