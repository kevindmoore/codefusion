# Third-Party Notices and Attribution

CodeFusion is implemented in Dart and Flutter and adapts architectural patterns and algorithms from the following permissively licensed open-source projects:

- **T3 Code** (`https://github.com/pingdotgg/t3code`, commit `177005df6218c4bc340540cced89671cd5af18b1`)  
  License: MIT License — Copyright (c) 2026 T3 Tools Inc.  
  Adapted concepts: Multi-provider adapter normalization, two-phase Git diffing, non-invasive index checkpoints, external IDE CLI argument conventions.

- **Paseo** (`https://github.com/getpaseo/paseo`, commit `dc66f296dac36805d6ab5f860a14185928cf2efa`)  
  License: Apache License 2.0 — Copyright (c) 2025-present Mohamed Boudra  
  Adapted concepts: Persistent daemon separation, `ConnectionOffer` `#offer=` pairing URI scheme, counter-nonced ChaCha20-Poly1305 E2EE channel, sequence-based reconnect sync.  
  Ported code: the `Noise_NK_25519_ChaChaPoly_SHA256` state machine in `packages/connectivity/lib/src/noise/` is a Dart port of `packages/relay/src/noise/` (cipher state, symmetric state, NK handshake), and its record framing follows Paseo's `docs/relay-endpoint-security.md`.

- **Noise test vectors** (`packages/connectivity/test/fixtures/nk-25519-chachapoly-sha256.json`, as vendored by Paseo)  
  Sources: `cacophony.txt` and `noise-c-basic.txt` from `https://github.com/rweather/noise-c/tree/master/tests/vector` (noise-c is MIT License — Copyright (C) 2016 Southern Storm Software, Pty Ltd.; the cacophony vectors originate from the Cacophony Haskell implementation).  
  Used only as test data to check the Noise implementation byte for byte.

- **LifeOS** (`https://github.com/danielmiessler/LifeOS`, commit `94bd8f25a2d4375f7e98be17b3a87acee3691be5`)  
  License: MIT License — Copyright (c) 2025-2026 Daniel Miessler  
  Adapted concepts: Optional intelligence wrapper detection, per-provider capability matrix, context compilation.

- **Prometeu** (`https://github.com/prometeucorp/prometeu`, commit `2a4210cc2e40c98cbadcffeea12e2a2480787b1e`)  
  License: MIT License — Copyright (c) 2026 Gustavo Brancaglione  
  Adapted concepts: Canonical conversation event streaming and unified-to-split diff alignment.

- **CDesktop** (`https://github.com/cdesktop-ai/cdesktop`, commit `75bd015e88f9797d785c9fabcfca03c7151fd5cc`)  
  License: Apache License 2.0 — Copyright 2026 cdesktop contributors  
  Adapted concepts: Worktree lifecycle safety guards and panel layout structure.
