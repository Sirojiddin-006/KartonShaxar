#!/usr/bin/env python3
"""Karton shahar accounts: login, password, 30-day sessions. Python stdlib only.

Runs on 127.0.0.1 behind nginx (`location /api/` -> http://127.0.0.1:8091). The game (desktop and
/play) talks to it over HTTPS; the game server asks it whether a session token is valid
(scripts/net.gd, `--auth=URL`).

  karton_auth.py serve [--db PATH] [--port 8091]
  karton_auth.py adduser NAME PASSWORD [--db PATH]     # create or reset a password
  karton_auth.py users [--db PATH]

API (POST, JSON body, JSON answer; errors are {"error": "<Uzbek text>"} with 4xx):
  /api/register {name, password}  -> {name, token, expires}
  /api/login    {name, password}  -> {name, token, expires}
  /api/session  {token}           -> {name, expires}      (also extends the session)
  /api/logout   {token}           -> {ok: true}
Passwords are stored as scrypt hashes, tokens only as SHA-256. A session lasts SESSION_DAYS
from its last use.
"""
import argparse
import hashlib
import hmac
import json
import os
import re
import secrets
import sqlite3
import sys
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

SESSION_DAYS = 30
NAME_RE = re.compile(r"^[\w.\-]{3,16}$")
MIN_PASSWORD = 4
MAX_BODY = 1024
# scrypt cost: ~50 ms per hash here, so guessing is slow but logging in is not.
SCRYPT = {"n": 2 ** 14, "r": 8, "p": 1, "dklen": 32}
# Per client address: failed logins and new accounts in a sliding window.
LIMITS = {"login": (10, 600), "register": (5, 3600)}
DEFAULT_DB = "/opt/karton/auth/accounts.db"

lock = threading.Lock()
attempts: dict = {}


def connect(path):
	db = sqlite3.connect(path, check_same_thread=False)
	db.execute("PRAGMA journal_mode=WAL")
	db.execute("""CREATE TABLE IF NOT EXISTS users (
		id INTEGER PRIMARY KEY, name TEXT NOT NULL UNIQUE COLLATE NOCASE,
		salt BLOB NOT NULL, hash BLOB NOT NULL, created INTEGER NOT NULL, last_login INTEGER)""")
	db.execute("""CREATE TABLE IF NOT EXISTS sessions (
		token TEXT PRIMARY KEY, user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
		created INTEGER NOT NULL, expires INTEGER NOT NULL)""")
	db.commit()
	return db


def hash_password(password: str, salt: bytes) -> bytes:
	return hashlib.scrypt(password.encode("utf-8"), salt=salt, **SCRYPT)


def token_key(token: str) -> str:
	return hashlib.sha256(token.encode("utf-8")).hexdigest()


def set_password(db, name: str, password: str) -> None:
	salt = os.urandom(16)
	digest = hash_password(password, salt)
	with lock:
		row = db.execute("SELECT id FROM users WHERE name = ?", (name,)).fetchone()
		if row:
			db.execute("UPDATE users SET salt = ?, hash = ? WHERE id = ?", (salt, digest, row[0]))
			db.execute("DELETE FROM sessions WHERE user_id = ?", (row[0],))
		else:
			db.execute("INSERT INTO users (name, salt, hash, created) VALUES (?, ?, ?, ?)",
				(name, salt, digest, int(time.time())))
		db.commit()


def new_session(db, user_id: int) -> tuple:
	token = secrets.token_urlsafe(32)
	now = int(time.time())
	expires = now + SESSION_DAYS * 86400
	with lock:
		db.execute("DELETE FROM sessions WHERE expires < ?", (now,))
		db.execute("INSERT INTO sessions (token, user_id, created, expires) VALUES (?, ?, ?, ?)",
			(token_key(token), user_id, now, expires))
		db.execute("UPDATE users SET last_login = ? WHERE id = ?", (now, user_id))
		db.commit()
	return token, expires


def limited(kind: str, address: str, record: bool) -> bool:
	"""True when `address` used up its `kind` attempts; `record` counts one more."""
	count, window = LIMITS[kind]
	now = time.time()
	with lock:
		recent = [t for t in attempts.get((kind, address), []) if now - t < window]
		if record:
			recent.append(now)
		attempts[(kind, address)] = recent
		return len(recent) > count


class Api(BaseHTTPRequestHandler):
	db = None
	server_version = "karton-auth"
	sys_version = ""

	def log_message(self, fmt, *args):
		sys.stderr.write("%s %s\n" % (self.client_address_text(), fmt % args))

	def client_address_text(self) -> str:
		# nginx passes the visitor (Cloudflare's header first).
		return (self.headers.get("CF-Connecting-IP") or self.headers.get("X-Real-IP")
			or self.client_address[0])

	def answer(self, code: int, data: dict) -> None:
		body = json.dumps(data, ensure_ascii=False).encode("utf-8")
		self.send_response(code)
		self.send_header("Content-Type", "application/json; charset=utf-8")
		self.send_header("Content-Length", str(len(body)))
		self.send_header("Cache-Control", "no-store")
		self.end_headers()
		self.wfile.write(body)

	def do_GET(self):
		if self.path == "/api/health":
			self.answer(200, {"ok": True})
		else:
			self.answer(404, {"error": "Topilmadi."})

	def do_POST(self):
		length = int(self.headers.get("Content-Length") or 0)
		if length <= 0 or length > MAX_BODY:
			return self.answer(400, {"error": "So‘rov noto‘g‘ri."})
		try:
			data = json.loads(self.rfile.read(length).decode("utf-8"))
			assert isinstance(data, dict)
		except Exception:
			return self.answer(400, {"error": "So‘rov noto‘g‘ri."})
		route = {"/api/register": self.register, "/api/login": self.login,
			"/api/session": self.session, "/api/logout": self.logout}.get(self.path)
		if route is None:
			return self.answer(404, {"error": "Topilmadi."})
		route(data)

	def credentials(self, data):
		name = str(data.get("name", "")).strip()
		password = str(data.get("password", ""))
		return name, password

	def register(self, data):
		name, password = self.credentials(data)
		if not NAME_RE.match(name):
			return self.answer(400, {"error": "Login 3–16 belgi: harf, raqam, _ . -"})
		if len(password) < MIN_PASSWORD or len(password) > 128:
			return self.answer(400, {"error": "Parol kamida %d belgi bo‘lsin." % MIN_PASSWORD})
		address = self.client_address_text()
		if limited("register", address, False):
			return self.answer(429, {"error": "Juda ko‘p urinish. Keyinroq qayta urining."})
		with lock:
			taken = self.db.execute("SELECT 1 FROM users WHERE name = ?", (name,)).fetchone()
		if taken:
			return self.answer(409, {"error": "Bu login band."})
		limited("register", address, True)
		set_password(self.db, name, password)
		self.login(data)

	def login(self, data):
		name, password = self.credentials(data)
		address = self.client_address_text()
		if limited("login", address, False):
			return self.answer(429, {"error": "Juda ko‘p urinish. 10 daqiqadan keyin qayta urining."})
		with lock:
			row = self.db.execute("SELECT id, name, salt, hash FROM users WHERE name = ?", (name,)).fetchone()
		# Hash even for an unknown name, so the answer time does not tell which names exist.
		digest = hash_password(password, row[2] if row else b"karton-shahar-00")
		if not row or not hmac.compare_digest(digest, row[3]):
			limited("login", address, True)
			return self.answer(401, {"error": "Login yoki parol noto‘g‘ri."})
		token, expires = new_session(self.db, row[0])
		self.answer(200, {"name": row[1], "token": token, "expires": expires})

	def session(self, data):
		key = token_key(str(data.get("token", "")))
		now = int(time.time())
		with lock:
			row = self.db.execute("""SELECT users.name FROM sessions JOIN users ON users.id = sessions.user_id
				WHERE sessions.token = ? AND sessions.expires >= ?""", (key, now)).fetchone()
			if row:
				expires = now + SESSION_DAYS * 86400
				self.db.execute("UPDATE sessions SET expires = ? WHERE token = ?", (expires, key))
				self.db.commit()
		if not row:
			return self.answer(401, {"error": "Sessiya tugagan. Qayta kiring."})
		self.answer(200, {"name": row[0], "expires": expires})

	def logout(self, data):
		with lock:
			self.db.execute("DELETE FROM sessions WHERE token = ?", (token_key(str(data.get("token", ""))),))
			self.db.commit()
		self.answer(200, {"ok": True})


def main():
	parser = argparse.ArgumentParser(description="Karton shahar accounts")
	parser.add_argument("command", choices=["serve", "adduser", "users"])
	parser.add_argument("args", nargs="*")
	parser.add_argument("--db", default=os.environ.get("KARTON_AUTH_DB", DEFAULT_DB))
	parser.add_argument("--port", type=int, default=8091)
	parser.add_argument("--bind", default="127.0.0.1")
	options = parser.parse_args()
	os.makedirs(os.path.dirname(os.path.abspath(options.db)), exist_ok=True)
	db = connect(options.db)
	if options.command == "adduser":
		if len(options.args) != 2 or not NAME_RE.match(options.args[0]):
			sys.exit("usage: adduser NAME PASSWORD (name: 3-16 of letters, digits, _ . -)")
		set_password(db, options.args[0], options.args[1])
		print("ok:", options.args[0])
		return
	if options.command == "users":
		for name, created, last in db.execute("SELECT name, created, last_login FROM users ORDER BY id"):
			print(name, time.strftime("%Y-%m-%d", time.localtime(created)),
				time.strftime("%Y-%m-%d %H:%M", time.localtime(last)) if last else "-")
		return
	Api.db = db
	server = ThreadingHTTPServer((options.bind, options.port), Api)
	print("karton-auth on %s:%d, db %s" % (options.bind, options.port, options.db), flush=True)
	server.serve_forever()


if __name__ == "__main__":
	main()
