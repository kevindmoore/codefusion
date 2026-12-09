# Remote Access: Phone to Host without a VPS

How a phone reaches the CodeFusion Host on a Mac, for users who do not run
their own server.

## The problem

The Host listens on `127.0.0.1:7420`, so only apps on the same Mac can reach
it. Until now a phone reached it through an SSH reverse tunnel to a VPS with a
domain and Caddy (`scripts/start_tunnel.sh`). That works, but most users have
no VPS.

## The design

The Mac is always the server. Two ways for a phone to reach it:

| Where the phone is | Path | Needs |
| --- | --- | --- |
| Same Wi-Fi as the Mac | Phone connects straight to the Mac (`ws://<Mac LAN IP>:7421`) | Nothing |
| Anywhere else | Mac and phone both connect out to a relay, which forwards frames | One relay for all users |

Home routers and mobile carriers block incoming connections, so away from
home something on the internet has to pass messages along. The relay is that
something: a small program that forwards bytes. It never sees content, because
everything is end-to-end encrypted between the phone and the Mac. One relay
serves every user; anyone can run their own.

The existing VPS tunnel stays available as an advanced option.

## End-to-end encryption

`packages/connectivity` implements `Noise_NK_25519_ChaChaPoly_SHA256`
(Noise rev. 34), checked against third-party test vectors.

- **Host identity.** The Host has a long-term X25519 key pair in
  `~/.codefusion/host_identity.json` (mode `0600`). Its public key is in the
  QR code, so the phone knows which Mac it is talking to before connecting.
- **Handshake.** NK: the phone sends `e, es`; the Host answers `e, ee`. Only
  the holder of the Host's private key can complete it, and every session gets
  fresh keys. Prologue: `codefusion-e2ee/1`. Both handshake payloads are the
  single version byte `0x01`.
- **Frames.** Every WebSocket frame is binary with a kind byte: `0x01` hello
  (Noise message 1), `0x02` ready (message 2), `0x03` record. A record is one
  Noise transport message whose plaintext is `flags(1) || data`; flag bit 0
  marks a message's last record. Long messages span several full records.
- **Failures.** Any bad tag, replay, reorder, wrong frame kind or framing
  error closes the connection with code `4403`. Nothing from a bad record is
  delivered.
- **Authorization.** NK proves the Host to the phone, not the phone to the
  Host. After the handshake the phone sends `host.authenticate` with the
  access token, exactly as on a local connection, but now inside the
  encrypted channel.

## Away from home: free tunnel with automatic re-discovery

Added 2026-12-06 (Kevin: no domain changes, no server of his, no
Tailscale, easy for any user). The Host runs Cloudflare's free quick tunnel
(`cloudflared`, no account). Its address changes whenever it restarts, so:

- The Host seals the new `wss://` address with ChaCha20-Poly1305 under a key
  derived from the Host access token (`TunnelBeacon`) and posts it to a
  public ntfy board (`BeaconBoard`, default `https://ntfy.sh`, no account)
  under a topic also derived from the token. It posts on every new address
  and again every 4 hours, since the board keeps posts for 12 hours.
- A paired phone already holds the token. When none of its saved addresses
  answer, `HostClient.discoverUri` reads the newest post it can open, tries
  that address, and saves it in place of the old tunnel address.
- The board sees only a random-looking topic and ciphertext. A forged post
  can't take over: the phone still completes the Noise handshake against the
  pinned Host key and sends the token inside it.
- Limits: quick tunnels have no uptime guarantee (Cloudflare positions them
  for testing). The relay remains the fallback design if that changes.

## Same-Wi-Fi mode

- The Host keeps its plain loopback listener for the Mac's own app.
- When the user turns on "Allow phones on this network", it also listens on
  all interfaces at port `7421` (configurable). That listener accepts only
  encrypted sessions; a plain request never reaches the Host protocol.
- The Connect phone QR lists the Mac's private-network addresses.
- Resource limits (added 2026-12-06 after review). This listener is reachable
  by anyone on the network, and from the internet while the tunnel is on, so
  it must not let an unauthenticated peer exhaust memory:
  - **Frame size.** `dart:io` (and `shelf_web_socket`) buffer a whole
    WebSocket frame before anyone can look at it, so the 64 KiB record check
    used to run only after a frame of any size (gigabytes) was in memory.
    The listener now upgrades connections itself
    (`LimitedWebSocketUpgrade`) and reads the raw bytes through
    `WebSocketFrameLimiter`, which checks each frame header and destroys the
    socket as soon as one announces more than one record (64 KiB + 1), or a
    fragmented message adds up to more. No payload of such a frame is read.
  - **Messages before the token.** NK lets any peer finish the handshake, and
    a session then accepted messages up to 32 MiB before `host.authenticate`.
    Phone sessions (Wi-Fi, tunnel and relay) now start at 16 KiB per message;
    the Host raises the limit to 32 MiB once the access token is accepted.
  - **Pending connections.** At most 8 connections may be in the handshake
    and 32 phone sessions open at once; more get HTTP 503.
  - The tunnel's ntfy board responses are read up to 1 MiB.

## Relay protocol v1

The relay is `services/relay`, a Dart program run behind a TLS reverse proxy
(Caddy). `hostId` is the first 16 bytes of
SHA-256(`codefusion-relay-host-id-v1` || Host public key), base64url without
padding (22 chars). It is in the QR code and not secret; because it comes
from the key, only the holder of the Host's private key can register it
(`RelayHostProof` in `packages/connectivity`).

Registration: the Host opens `/v1/host?id=<hostId>&key=<publicKey>`. The
relay refuses (HTTP 400/403, before upgrading) a missing key or one the id
doesn't come from. It then sends `{"type":"challenge","key":<fresh X25519
public key>,"nonce":<32 bytes>}`; the Host answers `{"type":"proof","mac":
HMAC-SHA256(X25519(hostSecret, relayKey), label || hostId || nonce ||
relayKey || hostKey)}`. A wrong or missing proof within 10 s closes the
socket with `4401`; a good one gets `{"type":"registered"}` and only then
replaces any older control socket. Session ids are random and sent only to
the proven control socket, so `/v1/host/session` needs no separate proof.

| Endpoint | Who | Behavior |
| --- | --- | --- |
| `GET /health` | anyone | `200 {"status":"ok"}` |
| `WS /v1/host?id=<hostId>&key=<publicKey>` | Host, control | Key challenge first (above). One per hostId; a newly proven one replaces the old (old closed `4409`). Relay sends text `{"type":"session","sid":"<sid>"}` when a phone arrives. |
| `WS /v1/client?id=<hostId>` | phone | Closed `4404` if the Host is not connected. Otherwise the relay creates a session, buffers the phone's frames, and notifies the Host. Closed `4504` if the Host does not attach within 15 s. |
| `WS /v1/host/session?id=<hostId>&sid=<sid>` | Host, data | Attaches to a waiting session (`4404` if none). The relay flushes the buffer, then forwards frames both ways unchanged (text stays text, binary stays binary). |

Limits: 8 concurrent sessions per hostId (`4429`), 256 KiB or 64 frames
buffered before the Host attaches (`4413`), 1 MiB per frame (`4413`), and a
cap on registered hosts (`4429`). Bad ids or unknown paths get HTTP 400/404
before any upgrade. A new control socket is re-told about sessions still
waiting, so none is lost to a replaced connection. When one side of a
session closes, the relay closes the other, passing the close code on if it
is 1000 or 3000-4999 and using 1000 otherwise (WebSocket clients refuse
other 1xxx codes). Relay shutdown closes everything with `4503`.

Frame sizes are checked on the raw bytes before `dart:io` buffers a frame:
a frame over twice the 1 MiB limit drops the socket at its header; one
between the limit and twice it closes the session with `4413`. Control
sockets accept 4 KiB frames, and at most 256 may be waiting on their proof.

Known gaps, none of which expose content:

- **No per-IP limits:** no rate or connection limits per client address yet.
- **No backpressure:** a slow phone makes the relay buffer the Host's frames.

## Deployment of the shared relay

See `services/relay/README.md`.
