# Encryption and export compliance

What CodeFusion encrypts and how, for App Store Connect's export compliance
questions and for the French encryption declaration (ANSSI). This is a
technical description, not legal advice. Fill in the `<…>` fields yourself.

## Product

| | |
| --- | --- |
| Name | CodeFusion |
| Version | 0.1.0 |
| Bundle ID | com.mastertechsoftware.codefusion |
| Supplier | `<legal name, address, contact email>` |
| Platforms | iOS, Android (phone app); macOS (desktop app and Host) |
| Price | Free |
| Source | Open source: https://github.com/kevindmoore/codefusion |
| Distribution | Mass market: App Store, Google Play, GitHub download |

CodeFusion is a developer tool. The macOS app runs AI coding tools on the
user's own Mac. The phone app is a remote control for that Mac: it shows the
conversation and sends the user's instructions.

## Why it uses encryption

Only to keep the user's own data private and authentic in transit between
the user's phone and the user's Mac. It doesn't encrypt files on disk, and
it offers the user no encryption functions of their own. Users can't change
the algorithms or key lengths.

## Cryptographic functions

| Use | Algorithm | Key length | Implementation |
| --- | --- | --- | --- |
| Phone ↔ Mac channel (end-to-end) | Noise Protocol Framework, pattern `Noise_NK_25519_ChaChaPoly_SHA256` | — | Own Dart code following the public Noise spec (rev. 34) |
| Key agreement | X25519 (Curve25519 ECDH) | 256-bit | `cryptography` Dart package 2.x (open source, Apache-2.0) |
| Data encryption | ChaCha20-Poly1305 (AEAD, RFC 8439) | 256-bit key | same |
| Hashing / key derivation | SHA-256, HMAC-SHA256, HKDF | 256-bit | same |
| Host proof to the relay server (authentication only) | X25519 + HMAC-SHA256 | 256-bit | same |
| Transport security for `wss://` | TLS 1.2/1.3 | standard suites | Dart SDK's built-in TLS (BoringSSL) |
| Storing the access token on the device | OS keychain / keystore | OS-defined | Apple Keychain, Android Keystore, via `flutter_secure_storage` |

All algorithms are published standards. Nothing is proprietary.

## Relay server

When the phone isn't on the same network as the Mac, traffic passes through
a relay server (WebSocket). The relay forwards encrypted Noise messages and
can't read them: the keys exist only on the phone and the Mac.

## App Store Connect answers

| Question | Answer |
| --- | --- |
| Does your app use encryption? | Yes |
| Proprietary or non-standard algorithms? | No |
| Standard algorithms instead of, or in addition to, Apple's? | Yes |
| Qualifies for a Category 5, Part 2 exemption? | Yes: mass market, EAR §740.17(b)(1), ECCN 5D992.c |
| Available in France? | Only after the ANSSI declaration is filed (see below) |

## France (ANSSI declaration)

France requires a declaration before supplying software with encryption
there (Décret 2007-663). It's filed with ANSSI, which issues an
acknowledgment; that acknowledgment is the document App Store Connect asks
for.

- Form: "Déclaration de fourniture d'un moyen de cryptologie" on
  https://cyber.gouv.fr (regulation of cryptography section). The form is in
  French.
- Use the product and cryptographic function tables above for the technical
  sections.
- Until the acknowledgment arrives, leave France out of the App Store
  availability and add it afterward. No new build is needed.

## Info.plist

Once the answers are final, `ios/Runner/Info.plist` gets
`ITSAppUsesNonExemptEncryption`, so the questions aren't asked again for
every build.
