
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
import json
import threading
import time
import socket

HOST = "0.0.0.0"
PORT = 8765

BASE_DIR = Path(__file__).resolve().parent
CSS_FILE = BASE_DIR / "server.css"

bounty_data = {
    "players": [],
    "updated": 0
}

lock = threading.Lock()


def get_local_ip():
    s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    try:
        s.connect(("8.8.8.8", 80))
        return s.getsockname()[0]
    except OSError:
        return "127.0.0.1"
    finally:
        s.close()


HTML = r"""
<!DOCTYPE html>
<html lang="es">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Jailbreak Bounties</title>
<link rel="stylesheet" href="/server.css">
</head>
<body>

<h1>Jailbreak Bounties</h1>

<p id="status">Esperando datos...</p>

<table>
<thead>
<tr>
<th>#</th>
<th>Criminal</th>
<th>Bounty</th>
</tr>
</thead>

<tbody id="players">
<tr><td colspan="3">Esperando datos...</td></tr>
</tbody>
</table>

<script>
async function update() {
    try {
        const response = await fetch('/data', {cache: 'no-store'});
        const data = await response.json();

        document.getElementById('status').textContent =
            `Jugadores: ${data.players.length} · Última actualización: ` +
            (data.updated
                ? new Date(data.updated * 1000).toLocaleTimeString()
                : 'sin datos');

        document.getElementById('players').innerHTML =
            data.players.map((p, i) => `
                <tr>
                    <td>${i + 1}</td>
                    <td>${escapeHTML(p.DisplayName || p.Name || 'Desconocido')}</td>
                    <td class="bounty">$${Number(p.Bounty).toLocaleString()}</td>
                </tr>
            `).join('') ||
            '<tr><td colspan="3">Sin jugadores</td></tr>';

    } catch (error) {
        document.getElementById('status').textContent =
            'Error de conexión';
    }
}

function escapeHTML(value) {
    return String(value).replace(/[&<>"']/g, c => ({
        '&': '&amp;',
        '<': '&lt;',
        '>': '&gt;',
        '"': '&quot;',
        "'": '&#39;'
    }[c]));
}

update();
setInterval(update, 1000);
</script>

</body>
</html>
"""


class Handler(BaseHTTPRequestHandler):

    def send_content(self, content, content_type):
        self.send_response(200)
        self.send_header("Content-Type", content_type)
        self.send_header("Cache-Control", "no-store")
        self.end_headers()
        self.wfile.write(content)

    def do_GET(self):

        if self.path == "/":
            self.send_content(
                HTML.encode("utf-8"),
                "text/html; charset=utf-8"
            )

        elif self.path == "/server.css":
            try:
                css = CSS_FILE.read_bytes()
                self.send_content(css, "text/css; charset=utf-8")
            except FileNotFoundError:
                self.send_error(404, "No se encuentra server.css")

        elif self.path == "/data":
            with lock:
                content = json.dumps(bounty_data).encode("utf-8")

            self.send_content(
                content,
                "application/json; charset=utf-8"
            )

        else:
            self.send_error(404)

    def do_POST(self):

        if self.path != "/update":
            self.send_error(404)
            return

        try:
            length = int(self.headers.get("Content-Length", 0))

            if length <= 0 or length > 1_000_000:
                raise ValueError("Tamaño de datos inválido")

            incoming = json.loads(self.rfile.read(length))

            if not isinstance(incoming, list):
                raise ValueError("Se esperaba una lista")

            with lock:
                bounty_data["players"] = incoming
                bounty_data["updated"] = time.time()

            self.send_content(
                b'{"ok":true}',
                "application/json"
            )

            print(f"Recibidos {len(incoming)} jugadores")

        except Exception as error:
            self.send_error(400, str(error))

    def log_message(self, format, *args):
        pass


ip = get_local_ip()

print("================================")
print("     BOUNTY MONITOR INICIADO")
print("================================")
print(f"PC / Real: http://127.0.0.1:{PORT}/update")
print(f"TV Box:    http://{ip}:{PORT}")
print(f"CSS:       {'Encontrado' if CSS_FILE.exists() else 'NO ENCONTRADO'}")
print("================================")

ThreadingHTTPServer((HOST, PORT), Handler).serve_forever()