#!/usr/bin/env python3
"""Freebuff bridge for iPhone Organiser.

A tiny local server on your Mac. Freebuff (or you, with curl) posts items to it
and the app pulls them into the Inbox.

    python3 bridge/freebuff_bridge.py            # serves on all interfaces, port 7317
    python3 bridge/freebuff_bridge.py --port 7317

Endpoints
    GET  /health   -> {"status": "ok", "name": "freebuff-bridge", "queued": 2}
    GET  /items    -> {"items": [ ... ]}  (does not clear the queue)
    POST /items    -> add one item (JSON body, see below)
    DELETE /items  -> empty the queue

Item shape
    {
      "title": "Two deadlines clash on Thursday",   (required)
      "body": "Move the UCAS draft by a day.",
      "source": "freebuff",
      "kind": "signal",            email|chat|issue|pullRequest|reminder|note|article|assignment|signal
      "due": "2026-12-10T17:00:00Z",
      "url": "https://example.com/plan"
    }

The queue is kept in bridge/queue.json, so it survives a restart.
"""

import argparse
import json
import os
import uuid
from datetime import datetime, timezone
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

HERE = os.path.dirname(os.path.abspath(__file__))
QUEUE_FILE = os.path.join(HERE, "queue.json")
MAX_ITEMS = 200
ALLOWED_KINDS = {
    "email", "chat", "meeting", "issue", "pullRequest",
    "notification", "reminder", "note", "article", "assignment", "signal",
}


def load_queue():
    if not os.path.exists(QUEUE_FILE):
        return []
    try:
        with open(QUEUE_FILE, "r", encoding="utf-8") as handle:
            data = json.load(handle)
        return data if isinstance(data, list) else []
    except (OSError, ValueError):
        return []


def save_queue(items):
    with open(QUEUE_FILE, "w", encoding="utf-8") as handle:
        json.dump(items[-MAX_ITEMS:], handle, indent=2)


def normalise(payload):
    if not isinstance(payload, dict):
        raise ValueError("Body must be a JSON object.")
    title = str(payload.get("title") or "").strip()
    if not title:
        raise ValueError("A title is required.")
    kind = str(payload.get("kind") or "signal")
    if kind not in ALLOWED_KINDS:
        kind = "signal"
    item = {
        "id": str(payload.get("id") or uuid.uuid4()).upper(),
        "title": title[:300],
        "body": str(payload.get("body") or "")[:4000],
        "source": str(payload.get("source") or "freebuff")[:60],
        "kind": kind,
        "created": datetime.now(timezone.utc).isoformat(),
    }
    if payload.get("due"):
        item["due"] = str(payload["due"])
    if payload.get("url"):
        item["url"] = str(payload["url"])
    return item


class Handler(BaseHTTPRequestHandler):
    server_version = "FreebuffBridge/1.0"

    def log_message(self, fmt, *args):
        print("%s - %s" % (self.address_string(), fmt % args))

    def send_json(self, status, payload):
        body = json.dumps(payload).encode("utf-8")
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Cache-Control", "no-store")
        self.end_headers()
        self.wfile.write(body)

    def read_json(self):
        length = int(self.headers.get("Content-Length") or 0)
        raw = self.rfile.read(length) if length else b""
        if not raw:
            return {}
        return json.loads(raw.decode("utf-8"))

    def do_GET(self):
        path = self.path.split("?")[0].rstrip("/") or "/"
        if path == "/health":
            self.send_json(200, {
                "status": "ok",
                "name": "freebuff-bridge",
                "queued": len(load_queue()),
            })
            return
        if path == "/items":
            self.send_json(200, {"items": load_queue()})
            return
        self.send_json(404, {"status": "error", "message": "Unknown path. Try /health or /items."})

    def do_POST(self):
        path = self.path.split("?")[0].rstrip("/") or "/"
        if path not in ("/items", "/item"):
            self.send_json(404, {"status": "error", "message": "Post to /items."})
            return
        try:
            payload = self.read_json()
            body = payload.get("items") if isinstance(payload, dict) and isinstance(payload.get("items"), list) else payload
            incoming = body if isinstance(body, list) else [body]
            items = load_queue()
            added = 0
            for entry in incoming:
                items.append(normalise(entry))
                added += 1
            save_queue(items)
            self.send_json(201, {"status": "ok", "added": added, "queued": len(load_queue())})
        except (ValueError, json.JSONDecodeError) as error:
            self.send_json(400, {"status": "error", "message": str(error)})

    def do_DELETE(self):
        path = self.path.split("?")[0].rstrip("/") or "/"
        if path == "/items":
            save_queue([])
            self.send_json(200, {"status": "ok", "queued": 0})
            return
        self.send_json(404, {"status": "error", "message": "Delete /items."})


def main():
    parser = argparse.ArgumentParser(description="Freebuff bridge for iPhone Organiser")
    parser.add_argument("--port", type=int, default=7317)
    parser.add_argument("--host", default="0.0.0.0", help="0.0.0.0 lets your iPhone reach it on the LAN")
    args = parser.parse_args()

    server = ThreadingHTTPServer((args.host, args.port), Handler)
    print("Freebuff bridge on http://%s:%d" % (args.host, args.port))
    print("In the app: Settings → Freebuff → http://<your-mac>.local:%d" % args.port)
    print("Try: curl -X POST http://127.0.0.1:%d/items -d '{\"title\":\"Hello from the bridge\"}'" % args.port)
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        print("\nStopped.")


if __name__ == "__main__":
    main()
