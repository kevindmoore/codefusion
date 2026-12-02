# Security, Permissions & Remote Connectivity

## 1. Security & Least-Privilege Defaults
- **Process Execution**: Explicit executable + argument arrays (`runInShell: false`). Reject unvalidated shell interpolation.
- **Credential & Log Hygiene**: Store tokens in `flutter_secure_storage` (macOS Keychain / Android Keystore); redact sensitive environment variables (`*_KEY`, `*_TOKEN`, `*_SECRET`) from logs and UI snapshots.
- **Permission Gates**: AI tool approvals and destructive Git/filesystem actions (worktree removal, branch merges, overwriting dirty files) require explicit user confirmation via `permission.respond`. Never silently enable `--dangerously-skip-permissions` or paid API fallbacks.
- **Untrusted Repo Protection**: Validate declarative module definitions and repository-local instructions before execution; apply provenance tainting when reading untrusted external content.

## 2. Remote Connectivity & Mobile Architecture
Modeled on Paseo's Apache-2.0 architecture:
- **Zero-Exposure Local & Relay Transport**:
  - Host binds loopback by default; remote mobile access uses authenticated WebSockets over LAN or an optional self-hostable E2E encrypted relay (never requiring Tailscale or mandatory paid relays).
  - **Pairing**: `ConnectionOfferV2` QR code / URL fragment (`#offer=...`) containing `serverId` and `daemonPublicKeyB64` (X25519).
  - **E2EE**: `Noise_NK_25519_ChaChaPoly_SHA256` handshake + counter-nonced ChaCha20-Poly1305 frames via Dart `cryptography`.
  - **Revocation**: Host stores per-device public keys/grants in Drift; revoking a device immediately terminates its session and rejects reconnects.
- **Mobile Client (`apps/mobile`)**: Connects to the same Host WebSocket protocol for project switching, conversation monitoring, permission approvals, inline diff review, runner start/stop/hot-reload, logs, and deep-linked notifications.
