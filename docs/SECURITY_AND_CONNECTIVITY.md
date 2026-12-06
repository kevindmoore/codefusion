# Security, Permissions & Remote Connectivity

## 1. Security & Least-Privilege Defaults
- **Process Execution**: Explicit executable + argument arrays (`runInShell: false`). Reject unvalidated shell interpolation.
- **Credential & Log Hygiene**: Store tokens in `flutter_secure_storage` (macOS Keychain / Android Keystore); redact sensitive environment variables (`*_KEY`, `*_TOKEN`, `*_SECRET`) from logs and UI snapshots.
- **Permission Gates**: AI tool approvals and destructive Git/filesystem actions (worktree removal, branch merges, overwriting dirty files) require explicit user confirmation via `permission.respond`. Never silently enable `--dangerously-skip-permissions` or paid API fallbacks.
- **Untrusted Repo Protection**: Validate declarative module definitions and repository-local instructions before execution; apply provenance tainting when reading untrusted external content.

## 2. Remote Connectivity & Mobile Architecture
Full design: [REMOTE_ACCESS.md](REMOTE_ACCESS.md).

- **Loopback by default**: the Host listens on `127.0.0.1:7420` for the Mac's own app. Nothing else is reachable until the user turns a phone path on in Connect phone.
- **Same Wi-Fi**: an opt-in listener on all interfaces (port `7421`) that accepts only end-to-end encrypted sessions.
- **Relay**: an opt-in outbound connection to a relay (`services/relay`) for phones away from home. The relay forwards ciphertext only; anyone can run their own. No VPS, Tailscale or paid service is required.
- **Own tunnel**: a VPS reverse tunnel to the loopback port still works (`scripts/start_tunnel.sh`); it relies on the tunnel's TLS instead of end-to-end encryption.
- **E2EE**: `Noise_NK_25519_ChaChaPoly_SHA256` (`packages/connectivity`). The Host's static X25519 key lives in `~/.codefusion/host_identity.json` (`0600`); its public half is in the Connect phone QR code, so the phone pins it. Every session has fresh keys and per-direction counters; any bad record closes the session.
- **Authorization**: the access token is still required on every connection, sent inside the encrypted channel.
- **Revocation (planned)**: per-device keys and revoking a device. Today, rotating the access token (`~/.codefusion/host_token`) cuts off every phone; deleting `host_identity.json` forces every phone to scan again.
- **Mobile Client**: the main app on iOS/Android connects through the same `HostClient`, trying the Wi-Fi address first and the relay second.
