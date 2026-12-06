# CodeFusion Relay

The relay lets a phone reach a CodeFusion Host when the two cannot connect
directly (the phone is away from the Mac's Wi-Fi). The Host and the phone
both connect out to the relay, and it forwards WebSocket frames between them.
Everything it forwards is end-to-end encrypted (Noise NK), so the relay never
sees content, holds no secrets and stores nothing. One relay can serve every
user. The protocol is "Relay protocol v1" in
[`docs/REMOTE_ACCESS.md`](../../docs/REMOTE_ACCESS.md).

## Run locally

```sh
cd services/relay
dart pub get
dart run bin/codefusion_relay.dart --port 8080   # or RELAY_PORT / RELAY_ADDRESS
curl http://127.0.0.1:8080/health                 # {"status":"ok"}
```

By default it listens on `127.0.0.1` only: a TLS reverse proxy (Caddy) in
front serves the public `wss://` address.

## Deploy to a Linux VPS

Build a Linux binary on the Mac. The output folder must exist first:

```sh
cd services/relay
mkdir -p build
dart compile exe bin/codefusion_relay.dart \
  --target-os linux --target-arch x64 -o build/codefusion-relay
```

Use `--target-arch arm64` for an ARM server.

The commands below run on the VPS. Type them in your own terminal session on
the VPS; they are not run from the Mac.

Copy the binary from the Mac, then install it on the VPS:

```sh
# On the Mac:
scp build/codefusion-relay user@your-vps:/tmp/

# On the VPS:
sudo useradd --system --no-create-home --shell /usr/sbin/nologin codefusion-relay
sudo install -m 0755 /tmp/codefusion-relay /usr/local/bin/codefusion-relay
```

Create `/etc/systemd/system/codefusion-relay.service`:

```ini
[Unit]
Description=CodeFusion relay
After=network-online.target
Wants=network-online.target

[Service]
User=codefusion-relay
Group=codefusion-relay
ExecStart=/usr/local/bin/codefusion-relay --address 127.0.0.1 --port 8080
Restart=always
RestartSec=2
NoNewPrivileges=true
ProtectSystem=strict
ProtectHome=true
PrivateTmp=true

[Install]
WantedBy=multi-user.target
```

```sh
sudo systemctl daemon-reload
sudo systemctl enable --now codefusion-relay
systemctl status codefusion-relay
curl http://127.0.0.1:8080/health
```

Add a site to the Caddyfile (Caddy gets the TLS certificate and passes
WebSocket upgrades through on its own), then reload Caddy:

```caddy
relay.example.com {
	reverse_proxy 127.0.0.1:8080
}
```

```sh
sudo systemctl reload caddy
curl https://relay.example.com/health
```

Hosts and phones then use `https://relay.example.com` as the relay address.

## Close codes

| Code | Meaning |
| --- | --- |
| 1000 | Normal close; also sent when the other side left with a code that cannot be forwarded (no status, dropped connection) |
| 3000-4999 from a peer | Forwarded unchanged to the other side of the session |
| 4404 | Host offline, or unknown or already attached session |
| 4409 | Replaced by a newer control connection for the same Host |
| 4413 | Too much buffered before the Host attached, or a frame over 1 MiB |
| 4429 | Too many sessions for this Host, or the relay's Host limit reached |
| 4503 | Relay shutting down |
| 4504 | The Host did not attach within 15 s |

## Tests

```sh
dart test
```

The tests use real sockets, including a full Noise session through the relay.
