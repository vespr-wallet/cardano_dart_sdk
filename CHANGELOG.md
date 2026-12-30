## 6.1.3

Web workers built with Flutter 3.50.4 | Dart 3.14.4, Squadron 7.4.5, cbor 6.5.7, cardano_dart_types 4.1.1, bip32_ed25519 0.6.3 and pinenacl 0.7.0

### Change

- Dependencies: allows pinenacl 0.7 (`>=0.6.0 <0.8.0`, was `^0.6.0`). pub picks 0.7 together with bip32_ed25519 0.6.3, the first release that allows it; pinenacl 0.6 keeps working. Keys, addresses and signatures are the same with both
- The web workers are rebuilt with pinenacl 0.7.0 and bip32_ed25519 0.6.3

## 6.1.2

Web workers built with Flutter 3.50.4 | Dart 3.14.4, Squadron 7.4.5, cbor 6.5.7 and cardano_dart_types 4.1.1

### Fix

- cbor ^6.5.7 (was ^6.5.5). The decoder now throws `CborMalformedException` (a `FormatException`) for two kinds of malformed CBOR it used to accept while dropping the tag: a tag followed by a break instead of a data item (shamblett/cbor#99), and a tagged chunk inside an indefinite-length byte or text string. `CborMalformedException` also reports the position again: `offset` is set and the message reads "Malformed CBOR at <offset>: ..." (shamblett/cbor#98). Well-formed CBOR decodes and encodes the same; equality and hashing are unchanged
- The web workers are rebuilt with cbor 6.5.7

### Change

- Note on 6.1.1: since cardano_dart_types 4.1.1, an invalid bech32 address throws a `FormatException` that names the kind of error in its message, where it used to throw a different exception per kind of error (`InvalidChecksum`, `MixedCase`, `TooShortHrp` and so on, none of them a `FormatException`)
- Dependencies: dev tooling, build_runner ^2.17.2 (was ^2.17.1), not part of the package. On its own it produces byte-identical web workers

## 6.1.1

Web workers built with Flutter 3.50.4 | Dart 3.14.4, Squadron 7.4.5, cbor 6.5.5 and cardano_dart_types 4.1.1

### Change

- cardano_dart_types 4.1.1 (was 4.1.0): invalid hex or bech32 input throws a `FormatException` with a short, fixed message. The web workers are rebuilt with it
- Tooling: Flutter 3.50.4 / Dart 3.14.4 for development and CI. `make build` with Dart 3.14.4 produces the same web workers: the wasm, mjs and loader are byte-identical, and the dart2js worker differs only in its header comment (`compiler version: 3.14.4.`), so the toolchain alone doesn't change how they behave
- Dependencies: dev tooling lockfile refresh (analyzer 14.8.0, _fe_analyzer_shared 112.0.0), not part of the package. `make build` produces byte-identical web workers

## 6.1.0

Web workers built with Flutter 3.50.3 | Dart 3.14.3, Squadron 7.4.5, cbor 6.5.5 and cardano_dart_types 4.1.0

### Feature

- `TxVerifier.verify` checks a server-built transaction against the `TxIntent` of the app flow that asked for it, before signing, and returns `TxVerified` or `TxRefused` with every `TxViolation` (a `TxViolationKind` with a stable `wireName`, the transaction's index and the payment, output, certificate or withdrawal index). Deny by default:
  - each declared payment is paid by its own output, to the exact address with the exact tokens and the exact lovelace; a payment requested below the output's min-ADA may carry from min-ADA up to `TxLimits.paymentMinAdaSlackLovelace` (5 ADA) more. Min-ADA is computed from the output's own bytes and `TxLimits.coinsPerUtxoByte` (4310)
  - every other output, and the collateral return, goes to the wallet's receive address; no output and no collateral return carries a datum or a reference script
  - the fee is at most `TxLimits.maxFeeLovelace` (default 2 ADA); the TTL is required and at most `TxLimits.maxTtlAhead` past the current slot, which the caller passes (no default); a network id must be the receive address's
  - certificates and withdrawals only as declared, for the wallet's own stake credential: stake registration and deregistration, pool delegation to a given pool, vote delegation to a given DRep (Always Abstain included), as required or optional certificates (a combined Conway certificate needs each of its parts); the wallet's rewards withdrawn in full if any, or an exact amount. Certificates and withdrawals for any other credential are refused, and so are DRep, committee and pool certificates
  - votes, proposals, mint, required signers, a treasury donation, a current treasury value, reference inputs, a script data hash and auxiliary data (metadata) are refused
- `TxVerifier.verifyBundle` verifies the transactions of a multi-transaction flow, each against the intent at its position, and refuses a bundle whose length differs from the intents'

### Change

- cardano_dart_types 4.1.0 (was 4.0.2), for `TxEffects` and `TxEffectsWallet`. The web workers are rebuilt with it

## 6.0.4

Web workers built with Flutter 3.50.3 | Dart 3.14.3, Squadron 7.4.5, cbor 6.5.5 and cardano_dart_types 4.0.2

### Fix

- cbor ^6.5.5 (was ^6.5.4). 6.5.5 (shamblett/cbor#96) makes the decoder throw `CborMalformedException` ("Unexpected end of input", a `FormatException`) when the input ends inside an item. Before, CBOR whose first item was complete but whose remaining bytes were a cut-off item decoded as the first item alone, with the cut-off rest dropped silently. Input that decoded before decodes the same; equality and hashing are unchanged, so cardano_dart_types' duplicate key check on the transaction body behaves as before
- The web workers are rebuilt with cbor 6.5.5 and Dart 3.14.3

### Change

- Tooling: Flutter 3.50.3 / Dart 3.14.3 for development and CI
- Dependencies: dev tooling lockfile refresh (cli_util 0.6.2, http_parser 4.1.3), not part of the package
- Dependencies: dev tooling refresh, test ^1.34.0 (was ^1.33.0; lockfile test_api 0.7.16, test_core 0.6.22, shelf_packages_handler 3.0.3, shelf_static 1.2.1, node_preamble dropped), not part of the package
- Tests: browser runs (`dart test -P js`, `-P wasm`, `-p chrome`) pass again and run in CI. A test-only HTML template serves the worker assets at the path the worker pool expects, and the signing tests compare serialized witness sets instead of CBOR length/tag details. No library change

## 6.0.3

Web workers built with Flutter 3.50.1 | Dart 3.14.0, Squadron 7.4.5, cbor 6.5.4 and cardano_dart_types 4.0.2

### Change

- cardano_dart_types 4.0.2 (was 4.0.1). 4.0.2 requires cbor ^6.5.4 itself, the version whose byte string equality lets its duplicate key check on the transaction body catch a map key written once as `h'…'` and once as chunks of the same bytes. This SDK has required cbor ^6.5.4 since 6.0.2, so parsing and signing behave as in 6.0.2; the pinned cardano_dart_types now states that requirement too
- The web workers are rebuilt with cardano_dart_types 4.0.2; the build output is byte-identical to 6.0.2's, since 4.0.2 changes no library code

## 6.0.2

Web workers built with Flutter 3.50.1 | Dart 3.14.0, Squadron 7.4.5, cbor 6.5.4 and cardano_dart_types 4.0.1

### Fix

- cbor ^6.5.4 (was ^6.5.3). 6.5.4 (shamblett/cbor#95) gives an indefinite-length (chunked) byte string the hash and equality of its bytes, as a definite-length one already had. Before, a map key written once as `h'…'` and once as chunks of the same bytes, or twice as chunks, decoded as two keys, so cardano_dart_types 4.0.1's duplicate key check on the transaction body missed it, while the ledger reads one key. Parsing now refuses such a body with `TransactionBodyDuplicateKeyException`, in Dart and in the web workers
- The web workers are rebuilt with cbor 6.5.4

### Change

- Dependencies: dev tooling lockfile refresh (coverage 1.16.2, built_value 8.13.1 with built_collection 6.0.0, cli_util 0.6.1), not part of the package

## 6.0.1

Web workers built with Flutter 3.50.1 | Dart 3.14.0, Squadron 7.4.5, cbor 6.5.3 and cardano_dart_types 4.0.1

### Fix

- A mainnet wallet signs a transaction that nothing binds to a network: inputs, but no body network id, Shelley output or withdrawal. Sending the whole balance to a Byron address builds one (no change output, and Byron addresses do not carry the network), and since 5.3.0 `prepareTxsForSigning` and transaction signing refused it with `TransactionNotBoundToWalletNetworkException`. Its signature could be replayed on a testnet, which is accepted. A testnet wallet still refuses it, since the signature could spend the user's mainnet UTxOs while the testnet summary shows nothing leaving. A transaction bound to another network than the wallet's is still refused on both
- The web workers are rebuilt with this fix

## 6.0.0

Web workers built with Flutter 3.50.1 | Dart 3.14.0, Squadron 7.4.5, cbor 6.5.3 and cardano_dart_types 4.0.1

### ⚠️ BREAKING CHANGES

- **Updated cardano_dart_types to 4.0.1** (the SDK pins it exactly, and consumers take the version the SDK pins):
  - `CardanoTransaction.isValidDi` is now `bool?`, null for a transaction without the isValid flag (the ledger treats it as valid). Code reading it as a `bool` has to handle null; the SDK itself does not read it

### Fix

- cardano_dart_types 4.0.0: parsing refuses a transaction body key it does not read (`TransactionBodyUnknownKeyException`, a `TransactionBodyParseException`), such as the Dijkstra era's sub-transactions (23) or direct deposits (25), and a post-Alonzo output key other than 0 to 3 or a tagged one (`TransactionOutputUnknownKeyException`, a `TransactionOutputParseException`). Before, such a key was left out of the parsed body and of the summary shown before signing, while the witnesses signed the original bytes with it. The signing APIs take a parsed transaction, so such a transaction no longer reaches them
- cardano_dart_types 4.0.0: transactions without the isValid flag (`[body, witnessSet, auxiliaryData]`, the format Dijkstra recommends for submission) parse; one with auxiliary data used to fail with a type error. Signing treats them as valid; only `isValidDi == false` is refused
- cbor ^6.5.3 (was ^6.5.1). 6.5.2 dropped tags on decoded integers, so a tagged body key such as `1234(7)` was read as plain key 7 and slipped past cardano_dart_types 4.0.0's refusal of tagged keys. 6.5.3 keeps those tags, and cardano_dart_types 4.0.1 requires it. It also encodes the tags of indefinite-length byte and text strings, which 6.5.2 left out, so a transaction built in code with such a tagged value gets another body hash and signature. A parsed transaction keeps the hash of its body bytes, so its signatures are unchanged
- The web workers are rebuilt with cardano_dart_types 4.0.1 and cbor 6.5.3, since they bundle their own copy of the parser

### Change

- Tooling: Flutter 3.50.1 (still Dart 3.14.0) for development and CI
- CI: the PR workflow fails on unformatted Dart code (`dart format --set-exit-if-changed`); formatted the `example/` files that failed. No code changes

## 5.5.0

Web workers built with Flutter 3.50.0 | Dart 3.14.0, Squadron 7.4.5 and cardano_dart_types 3.3.0

### Change

- The web workers are rebuilt with Dart 3.14.0, and bundle cbor 6.5.2 (fixes DateTime offsets and microseconds; Cardano transactions use no CBOR dates) and Squadron 7.4.5 (no runtime changes). No API or dependency constraint changes
- The wasm worker, used when the app itself runs as wasm, now needs a browser with WebAssembly JS String Builtins and exception handling with `exnref` (Chrome 137+, Firefox 134+), like any app built to wasm with Dart 3.14. Apps built to JavaScript use the JavaScript worker and are not affected

## 5.4.0

Web workers built with Flutter 3.47.7 | Dart 3.13.5, Squadron 7.4.4 and cardano_dart_types 3.3.0

### Fix

- cardano_dart_types 3.3.0: a parsed transaction's body hash is of the body bytes as given, which is the transaction id, so witnesses fit a body that does not re-serialize to its bytes (non-minimal integer or length heads, chunked strings). A duplicate map key in the body is refused with `TransactionBodyDuplicateKeyException`
- On web, `SigningUtils.prepareTxsForSigning` sent transactions to the worker re-serialized, so the worker hashed the re-serialization. The summary and the signatures were then of another hash than the transaction id. Transactions now go to the worker with `CardanoTransaction.marshal`, which keeps the hash

## 5.3.1

Web workers built with Flutter 3.47.7 | Dart 3.13.5, Squadron 7.4.4 and cardano_dart_types 3.2.1

### Fix

- cardano_dart_types 3.2.1: `CardanoTransactionBody.copyWith` no longer keeps the parse-time body hash when fields change, so `blake2bHash256Hex()` of an edited body hashes its own serialization

## 5.3.0

Web workers built with Flutter 3.47.7 | Dart 3.13.5, Squadron 7.4.4 and cardano_dart_types 3.2.0

### Fix

- cardano_dart_types 3.2.0: `prepareTxsForSigning` refuses a transaction whose collateral puts more than 15 ADA of the wallet at risk, or any of its tokens (`CollateralExposureTooHighException`, surfaced through the worker boundary). The collateral is not part of the summary and is lost if a script fails, which the requester can arrange. The message tells the requester what to change

- `prepareTxsForSigning` and transaction signing refuse a transaction that is not bound to the wallet network (`TransactionNotBoundToWalletNetworkException`, surfaced through the worker boundary): one whose body network id, Shelley output addresses or withdrawal reward addresses include another network, or one with inputs and none of them. Keys are the same on every network and the signer also signs for keys the transaction requests (required signers, native scripts, withdrawals), so a requester could hand a testnet wallet a body spending the user's mainnet UTxOs, summarised as moving nothing, and submit the witness on mainnet. The ledger rejects any of them on another network, so one on the wallet's network makes the signature unusable elsewhere
- Native script pub key blobs select a wallet key only when they equal its credential. They were matched as a substring of the address hex, so a short or empty blob selected the first payment and change keys
- `example/wallet_factory_example.dart` no longer prints the generated mnemonic on failure

## 5.2.1

Web workers built with Flutter 3.47.7 | Dart 3.13.5, Squadron 7.4.4 and cardano_dart_types 3.1.2

### Fix

- The wasm worker starts its nested workers (the address derivation pool used when signing) through `wallet_tasks.web.g.loader.js`, like the app does. 5.1.0 and 5.2.0 compiled the worker before pointing its activator at the loader, so nested workers used Squadron's blob loader, whose `import()` of the `.mjs` Chrome 155+ blocks in MV3 extensions (CSP): signing with a seed-phrase wallet failed with "Failed to load Web Worker … (legacy runtime)". `gen_js_workers.sh` now patches the activator before compiling and fails if the compiled worker lacks the loader entry

## 5.2.0

Web workers built with Flutter 3.47.7 | Dart 3.13.5, Squadron 7.4.4 and cardano_dart_types 3.1.2

### Fix

- `prepareTxsForSigning` matches transaction inputs to wallet UTxOs by transaction hash hex and index. Inputs whose hash carries CBOR tags or a different length type than the wallet's copy were not recognised, so their signing address was not required and the UTxO stayed available to the next transaction in the batch
- `prepareTxsForSigning` refuses a transaction with `isValidDi == false` (`TransactionMarkedInvalidException` from `diff()`, surfaced through the worker boundary) instead of summarising it. The flag is not part of the signed body, so a requester could present a transaction as failing phase-2 validation, get the body signed on a collateral-only summary, and submit it with the flag switched to true; a wallet also has no reason to sign a transaction that, as marked, would only forfeit its collateral

### Change

- Updated cardano_dart_types to 3.1.2: `diff()` deregistration flags follow the last certificate that registers or deregisters the wallet's credential, and `diff()` takes a `txDiManagement` option that refuses transactions marked invalid by default (the worker passes `TxDiManagement.safeAlwaysReject` explicitly)

## 5.1.0 (retracted)

Published before the fix series was complete and retracted on pub.dev. Its compiled web workers were still built with cardano_dart_types 3.1.0, so neither the refusal of transactions marked invalid nor the deregistration-flag fix applied in web builds, and the UTxO matching fix was missing on every platform. 5.2.0 is the complete release of these changes.

## 5.0.0

Web workers built with Flutter 3.47.7 | Dart 3.13.5, Squadron 7.4.4 and cardano_dart_types 3.1.0

### ⚠️ BREAKING CHANGES

- **Updated cardano_dart_types to 3.1.0**:
  - `VotingProcedures.voting` is now `Map<Voter, (Map<GovActionId, VotingProcedure>, CborLengthType)>`
- Removed deprecated `signDataLegacy` worker method and the `useLegacy` flag of `CardanoWallet.signData` (v2 is always used)

### Fix

- Parsed transactions now re-serialize byte-exact (length types, set tags and key order are preserved), so signatures match the submitted body

### Change

- Bumped squadron to ^7.4.4 (workers regenerated with squadron_builder 9.3.2) and cbor to ^6.5.1
- Refreshed lint rules for Dart 3.13 (dropped deprecated/removed rules, added new stable ones)

## 4.0.1+1

Web workers built with Flutter 3.41.4 | Dart 3.11.1 and cardano_dart_types 3.0.0

### Fix

- Web WASM Worker loading (dart ^3.11.0 was not working because of a change in dart2wasm)

### Change

- Bumped dart sdk to ^3.11.0 because the web wasm workers will likely not work with older dart version (due to latest fix)

## 4.0.1

Retracted (same changes like 4.0.1+1, except the min dart version was not bumped)

## 4.0.0

Web workers built with Flutter 3.38.7 and cardano_dart_types 3.0.0

### ⚠️ BREAKING CHANGES

- **Updated cardano_dart_types to 3.0.0** - This is a major version update that changes several APIs:
  - `CardanoTransactionOutput` now uses `address` (Address type) instead of `addressBytes` (Uint8List)
  - `CardanoTransactionInput` now uses `transactionHash` (TransactionHash type) instead of string
  - `MultiAsset` now uses `policyId` (PolicyId type) instead of string
  - `Asset` now uses `assetName` (AssetName type) instead of `hexName` string
  - `Value`, `CardanoTransactionBody` and related types now use `CborInt` instead of `BigInt` for numeric fields (use `.toCborInt()` extension to convert)

### Changed

- Updated cardano_dart_types from 2.12.1 to 3.0.0
- Updated cbor from ^6.3.7 to ^6.5.0
- Updated Flutter from 3.38.5 to 3.38.7
- Re-generated web workers

## 3.2.1

Web workers built with Flutter 3.38.5 and cardano_dart_types 2.12.1

### Bug Fixes

- Fixed `writeIntList`/`readIntList` crashing on dart2js (Int64 accessor not supported) - fix coming from updated cardano_dart_types

### Changed

- Updated cardano_dart_types to 2.12.1
- Re-generated web workers

## 3.2.0

Web workers built with Flutter 3.38.5 and cardano_dart_types 2.12.0

### Added

- Enterprise address signing support in `signData()` - can now sign with enterprise addresses using payment credentials

### Changed

- Updated Flutter to 3.38.5
- Updated cardano_dart_types to 2.12.0
- Re-generated web workers

## 3.1.1

Web workers built with Flutter 3.38.3 and cardano_dart_types 2.11.2

### Bug Fixes
- Re-serializing transactions with non-asc order for the TX Body CBOR entries now works correctly (original order is retained instead of serializing with ascending order for the keys)
- Re-serializing correctly retains empty metadata hash in tx body

## 3.1.0

Web workers built with Flutter 3.38.3 and cardano_dart_types 2.11.0

### Bug Fixes

- Some inconsistency where web could generate invalid tx signatures while mobile would generate a valid signature (for the same transaction) - Fix coming from the updated cardano_dart_types version.

### 🔧 Changed

- Updated Flutter to 3.38.3
- Updated cardano_dart_types to 2.11.0
- Updated Squadron to 7.4.0
- Updated Squadron Builder to 9.0.0+1
- Re-generated web workers

## 3.0.0

Web workers Built with Flutter 3.35.7

### ⚠️ BREAKING CHANGES

- **API Change**: `prepareTxsForSigning()` moved to `SigningUtils.prepareTxsForSigning()`

  ```dart
  // Before
  await prepareTxsForSigning(txs: [...], ...);
  // After
  await SigningUtils.prepareTxsForSigning(txs: [...], ...);
  ```

- **Minimum Dart SDK increased to 3.9.0** (from 3.6.0)

### ✨ Added

- New `CardanoSigner` model for managing signing operations
- New `SigningUtils` helper methods: `prepareCoseHeaders()`, `prepareBytesToSign()`, `prepareDataSignature()`
- Improved `signData()` with better address/credential matching (legacy mode available via `useLegacy: true` if needed)
- Chrome Extension Manifest V3 compatibility (web workers now work in browser extensions)

### 🔧 Changed

- Updated Squadron to 7.2.0
- Updated cardano_dart_types to 2.10.0

### 🐛 Fixed

- Fixed enterprise address matching in signing operations
- Fixed DRep credential handling
- Fixed `accountIndex` serialization in `CardanoWalletImpl`

## 2.5.4

Web workers Built with Flutter 3.32.8

Changes

- [CHORE] Updated Flutter version
- [CHORE] Updated Cardano Dart Types version

## 2.5.3

- [Web workers] Built with Flutter 3.32.5
- Exposed blake2b hashing utils
- Updated cardano dart types version

## 2.5.2

Flutter 3.32.5

- Updated squadron major version
- Removed freezed deps

## [2.5.1+1] - May 6, 2025

Flutter 3.32.5

- Updated flutter version
- Re-generated JS files with latest flutter/dart
- Improved readme

## [2.5.1] - May 6, 2025

Flutter 3.29.3

New

- signData also works with old dRep id (creds without the header byte)

## [2.5.0] - April 20, 2025

Flutter 3.29.3

New

- signData also works with dRep keys
- signData now accepts both hex and bech32 encoding for requested signer

Breaking Changes

- signData has some re-named args

Important Changes

- Message signing no longer adds keyId to the protected headers

## [2.4.14] - January 3, 2025

Flutter 3.27.1

Changes

- Updated and fixed lints
- Updated types

## [2.4.13] - 9th of December, 2024

Flutter 3.27.0-0.2.pre

# Changes

- Fixed some issue with signData not checking if the rewards account matches expected one

## [2.4.12] - 20th of November, 2024

Flutter 3.27.0-0.2.pre

# Changes

- Updated min squadron dependency (older version not working)

## [2.4.11] - 19th of November, 2024

Flutter 3.27.0-0.2.pre

# Changes

- Updated cardano types dependency (fixing some tx parsing)

## [2.4.10] - 17th of November, 2024

Flutter 3.27.0-0.1.pre

# Changes

- Updated cardano types dependency (added xpub in [CardanoWallet])
- Updated squadron

## [2.4.9] - 5th of November, 2024

Flutter 3.27.0-0.1.pre

# Changes

- Updated cardano types dependency
- Updated squadron

## [2.4.8] - 29th of October, 2024

Flutter 3.27.0-0.1.pre

# Changes

- Updated cardano types dependency

## [2.4.7] - 7th of October, 2024

Flutter 3.26.0-0.1.pre

# Changes

- Updated types to fix redeemer as map (conway era)

## [2.4.6] - 3rd of October, 2024

Flutter 3.26.0-0.1.pre • channel beta • https://github.com/flutter/flutter.git
Framework • revision ee624bc4fd (3 weeks ago) • 2024-09-10 17:41:06 -0500
Engine • revision 059e4e6d8f
Tools • Dart 3.6.0 (build 3.6.0-216.1.beta) • DevTools 2.39.0

# Changes

- Updated types to fix some compile-time bug

## [2.4.5] - 3rd of October, 2024

Flutter 3.26.0-0.1.pre • channel beta • https://github.com/flutter/flutter.git
Framework • revision ee624bc4fd (3 weeks ago) • 2024-09-10 17:41:06 -0500
Engine • revision 059e4e6d8f
Tools • Dart 3.6.0 (build 3.6.0-216.1.beta) • DevTools 2.39.0

# Changes

- Updated types to fix an encoding bug

## [2.4.4] - 3rd of October, 2024

Flutter 3.26.0-0.1.pre • channel beta • https://github.com/flutter/flutter.git
Framework • revision ee624bc4fd (3 weeks ago) • 2024-09-10 17:41:06 -0500
Engine • revision 059e4e6d8f
Tools • Dart 3.6.0 (build 3.6.0-216.1.beta) • DevTools 2.39.0

# Changes

- Fixed a bug with worker pool causing deadlock | hanging requests

## [2.4.3] - 3rd of October, 2024

Flutter 3.26.0-0.1.pre • channel beta • https://github.com/flutter/flutter.git
Framework • revision ee624bc4fd (3 weeks ago) • 2024-09-10 17:41:06 -0500
Engine • revision 059e4e6d8f
Tools • Dart 3.6.0 (build 3.6.0-216.1.beta) • DevTools 2.39.0

# Changes

- Updated types to fix some serialization issue

## [2.4.2] - 29th of September, 2024

Flutter 3.26.0-0.1.pre • channel beta • https://github.com/flutter/flutter.git
Framework • revision ee624bc4fd (3 weeks ago) • 2024-09-10 17:41:06 -0500
Engine • revision 059e4e6d8f
Tools • Dart 3.6.0 (build 3.6.0-216.1.beta) • DevTools 2.39.0

# Changes

- Updated squadron builder

## [2.4.1] - 29th of September, 2024

Flutter 3.26.0-0.1.pre • channel beta • https://github.com/flutter/flutter.git
Framework • revision ee624bc4fd (3 weeks ago) • 2024-09-10 17:41:06 -0500
Engine • revision 059e4e6d8f
Tools • Dart 3.6.0 (build 3.6.0-216.1.beta) • DevTools 2.39.0

# Changes

- Changed squadron worker pool to automatically decide whether to use js or wasm for worker(s)

## [2.4.0] - 29th of September, 2024

Flutter 3.26.0-0.1.pre • channel beta • https://github.com/flutter/flutter.git
Framework • revision ee624bc4fd (3 weeks ago) • 2024-09-10 17:41:06 -0500
Engine • revision 059e4e6d8f
Tools • Dart 3.6.0 (build 3.6.0-216.1.beta) • DevTools 2.39.0

# Changes

- Updated squadron to v6 and moved web workers to wasm

## [2.3.0] - 26th of September, 2024

Flutter 3.24.3 • channel stable • https://github.com/flutter/flutter.git
Framework • revision 2663184aa7 (2 weeks ago) • 2024-09-11 16:27:48 -0500
Engine • revision 36335019a8
Tools • Dart 3.5.3 • DevTools 2.37.3

# Changes

- Updated cardano_dart_types to 2.6.0

## [2.2.0] - 4th of September, 2024

Flutter 3.24.1 • channel stable • https://github.com/flutter/flutter.git
Framework • revision 5874a72aa4 (5 days ago) • 2024-08-20 16:46:00 -0500
Engine • revision c9b9d5780d
Tools • Dart 3.5.1 • DevTools 2.37.2

# Changes

- Updated cardano_dart_types to 2.5.1

## [2.1.2] - 4th of September, 2024

Flutter 3.24.1 • channel stable • https://github.com/flutter/flutter.git
Framework • revision 5874a72aa4 (5 days ago) • 2024-08-20 16:46:00 -0500
Engine • revision c9b9d5780d
Tools • Dart 3.5.1 • DevTools 2.37.2

# Changes

- Updated cardano_dart_types to 2.4.5

## [2.1.1] - 4th of September, 2024

Flutter 3.24.1 • channel stable • https://github.com/flutter/flutter.git
Framework • revision 5874a72aa4 (5 days ago) • 2024-08-20 16:46:00 -0500
Engine • revision c9b9d5780d
Tools • Dart 3.5.1 • DevTools 2.37.2

# Changes

- Updated cardano_dart_types to 2.4.4

## [2.1.0] - 30th of August, 2024

Flutter 3.24.1 • channel stable • https://github.com/flutter/flutter.git
Framework • revision 5874a72aa4 (5 days ago) • 2024-08-20 16:46:00 -0500
Engine • revision c9b9d5780d
Tools • Dart 3.5.1 • DevTools 2.37.2

# Breaking Changes

- Updated cardano_dart_types to 2.4.3 which has causes breaking changes

# Changes

- Sign TX with drep/committee keys if vote(s) and proposal(s) require it

## [2.0.0] - 26th of August, 2024

Flutter 3.24.1 • channel stable • https://github.com/flutter/flutter.git
Framework • revision 5874a72aa4 (5 days ago) • 2024-08-20 16:46:00 -0500
Engine • revision c9b9d5780d
Tools • Dart 3.5.1 • DevTools 2.37.2

# Changes

- Bumped version to 2.x.y so it aligns with cardano types
- Updated cardano_dart_types to 2.1.0 which has some small breaking changes

## [1.9.7] - 25th of August, 2024

Flutter 3.24.1 • channel stable • https://github.com/flutter/flutter.git
Framework • revision 5874a72aa4 (5 days ago) • 2024-08-20 16:46:00 -0500
Engine • revision c9b9d5780d
Tools • Dart 3.5.1 • DevTools 2.37.2

# Changes

- Updated to cardano_dart_types 2.0.1

## [1.9.6] - 12th of August, 2024

Flutter 3.24.0 • channel stable • https://github.com/flutter/flutter.git
Framework • revision 80c2e84975 (10 days ago) • 2024-07-30 23:06:49 +0700
Engine • revision b8800d88be
Tools • Dart 3.5.0 • DevTools 2.37.2

# Changes

- Updated to cardano_dart_types 2.0.0

## [1.9.5] - 12th of August, 2024

Flutter 3.24.0 • channel stable • https://github.com/flutter/flutter.git
Framework • revision 80c2e84975 (10 days ago) • 2024-07-30 23:06:49 +0700
Engine • revision b8800d88be
Tools • Dart 3.5.0 • DevTools 2.37.2

# Changes

- Added more functionality to CardanoPubAccount extension

## [1.9.4] - 10th of August, 2024

Flutter 3.24.0 • channel stable • https://github.com/flutter/flutter.git
Framework • revision 80c2e84975 (10 days ago) • 2024-07-30 23:06:49 +0700
Engine • revision b8800d88be
Tools • Dart 3.5.0 • DevTools 2.37.2

# Fixes

- Fixed hexCredentialsDerivation background task

## [1.9.2 and 1.9.3] - 10th of August, 2024

Flutter 3.24.0 • channel stable • https://github.com/flutter/flutter.git
Framework • revision 80c2e84975 (10 days ago) • 2024-07-30 23:06:49 +0700
Engine • revision b8800d88be
Tools • Dart 3.5.0 • DevTools 2.37.2

# Changes

- Changes in CardanoPubAccount extension methods

## [1.9.1] - 9th of August, 2024

Flutter 3.24.0 • channel stable • https://github.com/flutter/flutter.git
Framework • revision 80c2e84975 (10 days ago) • 2024-07-30 23:06:49 +0700
Engine • revision b8800d88be
Tools • Dart 3.5.0 • DevTools 2.37.2

# Changes

- Corrected bug not allowing legacy addresses in required signers

## [1.9.0] - 9th of August, 2024

Flutter 3.24.0 • channel stable • https://github.com/flutter/flutter.git
Framework • revision 80c2e84975 (10 days ago) • 2024-07-30 23:06:49 +0700
Engine • revision b8800d88be
Tools • Dart 3.5.0 • DevTools 2.37.2

# Changes

- Added deriveCredentialsHex for CardanoPubAccount extensions
- Updated to Flutter 3.24.0 and re-ran code gen

## [1.8.13] - 23rd of July, 2024

Flutter 3.24.0-0.2.pre • channel beta • https://github.com/flutter/flutter.git
Framework • revision 7c6b7e9ca4 (8 days ago) • 2024-07-30 14:26:44 +0700
Engine • revision 6e4deceb38
Tools • Dart 3.5.0 (build 3.5.0-323.2.beta) • DevTools 2.37.2

# Changes

- Changed to use hosted dependency for types

## [1.8.12] - 23rd of July, 2024

Flutter 3.24.0-0.2.pre • channel beta • https://github.com/flutter/flutter.git
Framework • revision 7c6b7e9ca4 (8 days ago) • 2024-07-30 14:26:44 +0700
Engine • revision 6e4deceb38
Tools • Dart 3.5.0 (build 3.5.0-323.2.beta) • DevTools 2.37.2

# Changes

- Updated cardano_dart_types dep
- Updated flutter/dart version and re-ran code gen

## [1.8.11] - 23rd of July, 2024

Flutter 3.23.0-0.1.pre • channel beta • https://github.com/flutter/flutter.git
Framework • revision 2feea7a407 (7 weeks ago) • 2024-06-06 10:19:10 +0700
Engine • revision bb10c54666
Tools • Dart 3.5.0 (build 3.5.0-180.3.beta) • DevTools 2.36.0

# Changes

- Pointing again to latest CBOR library version

## [1.8.10] - 18th of July, 2024

Dart SDK version: 3.5.0-180.3.beta (beta) (Wed Jun 5 15:06:15 2024 +0000) on "macos_arm64"

# BugFix

- Updated to cbor fork fixing JS web worker issues

## [1.8.9] - 18th of July, 2024

Dart SDK version: 3.5.0-180.3.beta (beta) (Wed Jun 5 15:06:15 2024 +0000) on "macos_arm64"

# BugFix

- Fixed wrong marshalers being used

## [1.8.8] - 10th of July, 2024

# BugFix

- Re-ran code-gen for web workers to fix cbor int parsing

## [1.8.7] - 10th of July, 2024

# BugFix

- Updated min cbor version to the one without Int parsing bug

## [1.8.6] - 8th of July, 2024

# BugFix

- Fixed squadron web workers type issue

## [1.8.3] - 27 / 06 / 2024

# Changes

- Updated cardano types version

## [1.8.2] - 27 / 06 / 2024

# Changes

- Re-generated web workers

# WIP - Conway era

- We don't currently attempt to find the keys to sign voting_procedure, proposal_procedure, treasury_value and treasury_donation

## [1.8.1] - 27 / 06 / 2024

# NOTE : Contains breaking changes

# Changes

- Updated cardano_dart_types to 1.8.1 to add conway era support
- Now signing using constitutional committee cold creds and drep id creds

# WIP - Conway era

- We don't currently attempt to find the keys to sign voting_procedure, proposal_procedure, treasury_value and treasury_donation

## [1.7.4] - 03 / 06 / 2024

# Changes

- Updated ShelleyTransactionOutput to give visibility for PreAlonzo and PostAlonzo (useful for switch statements)

## [1.7.3] - 21 / 05 / 2024

# Changes

- Added optional accountIndex for WalletFactory.fromMnemonics

# BugFix

- Fixed bug where HdWallet was expecting accountIndex to be passed as hardened

## [1.7.2] - 20 / 05 / 2024

# BugFix

- Fixed bug where CBOR -> TX -> CBOR was generating a different result when the keys in TxBody's CborMap were not ascending order

# Technical/Internal Changes

- Added some extensions to make the serialization of some tx data more readable

## [1.7.1] - 14 / 05 / 2024

# Changes

- Exported `Lazy`

# BugFix

- Fixed `Lazy` implementation (was throwing on nullable type resolving to null)

## [1.7.0] - 27 / 04 / 2024

# Changes

- Migrated to use dart3 switch instead of the deprecated `.map` generated by freezed
- Conway Part 1: Exposing dRep and constitutional committee keys

# Breaking Changes

- ShelleyAddress is now CardanoAddress

## [1.6.2] - 14 / 01 / 2024

# Changes

- Updated bip39 to a fork (original lib was not maintained and uses old deps)
- Made a small fix for json generated code to use anyMap (to work with web workers)
- Minor fix to squadron to automatically generate corect path for js worker file

## [1.6.1] - 10 / 12 / 2023

# New

- Added web support using web workers

# Changes

- Refactored all usage of compute/isolates to squadron to add web support

## [1.6.0] - 13 / 11 / 2023

# Breaking

- Renamed bech32Encode to addressBech32Encode
- Added generic bech32Encode taking hrp

# New

- Added return for bech32 credentials to ShelleyAddress

## [1.5.0] - 07 / 11 / 2023

- Added support for multi-tx signingd
- Added APIs for calculating the TX diff to show summary of what user agrees to sign

## [1.4.0] - 30 / 10 / 2023

- Changed ShelleyValue and ShelleyMultiAsset equality/hashcode to ignore order of assets

## [1.3.2] - 30 / 10 / 2023

- Added deserializeHex for ShelleyTransactionOutput

## [1.3.1] - 30 / 10 / 2023

- Updated deps + re-ran all code gen
- Fixed all linting issues

## [1.3.0] - 16 / 08 / 2023

- Changed cbor to local fork to add dart 3.1 / flutter 3.13.0 support

## [1.2.9] - 3 / 08 / 2023

- When signing TXs, check against credentials instead of bech32 addresses (this would allow matching with enterprise/franken addresses)

## [1.2.8] - 3 / 08 / 2023

- Fixed transaction output serialization (was causing invalid txs to be created)
- forJson encoding now encodes vkeys as 'addr_vk' bech32 instead of hex

## [1.2.7] - 20 / 07 / 2023

- Fixed witness sets addition (maintain cbor length type when adding two witness sets) ; Not doing this was causing TXs to be rejected by the network

## [1.2.6] - 19 / 07 / 2023

- Don't add empty witnesses when encoding the witness set (was causing the tx cbor to become too big to submit for the estimated fee)

## [1.2.5] - 19 / 07 / 2023

- Changed how witnesses are deserialized / serialized to maintain equality pre and post serialization

## [1.2.4] - 14 / 07 / 2023

- Allow native scripts to request signature.

## [1.2.3] - 14 / 07 / 2023

- Fixed bug where CBOR outputs were not serialized correctly if input was CborInt (lovelace only). This was leading to invalid tx signatures.

## [1.2.2] - 20 / 06 / 2023

- Started using ReusableIsolate and IsolatePool when signing TXs and deriving addresses to improve performance (tests now take half the time after this change)

## [1.2.1] - 18 / 06 / 2023

- Reverted to using cbor library instead of vespr-wallet/cbor fork (merged vespr changes to handle definite/indefinite lengths into main library)

## [1.2.0] - 17 / 06 / 2023

- Fixed UTxO parsing to use actual TransactionOuput instead of an incomplete version of the same thing

## [1.1.17] - 17 / 06 / 2023

- Fixed UTxO parsing when datum hash is present

## [1.1.16] - 15 / 06 / 2023

- Allowing full staking address in required signers

## [1.1.15] - 6 / 05 / 2023

- Updated so that address can also be legacy byron address (Ae2 and DdzFF)

## [1.1.14] - 23 / 04 / 2023

- Fixed hashing for CBORMetadata, causing tons of issues

## [1.1.13] - 15 / 04 / 2023

- Maintining length type (definite/indefinite) for plutus data when decoding and re-encoding
- Cross-reference for wallet's stake address when certificate is present before signing with stake address

## [1.1.12] - 23 / 02 / 2023

- Fixed equality check for CBORMetadata
- Made ShelleyTransactionBody CborEncodable
- Fixed serializing for cbor datum in outputs
- Enabled cbor to alternative when encoding/decoding
- Added tags to plutus bytes
- Fixed parsing/serializing for post alonzo output

## [1.1.11] - 17 / 02 / 2023

- Small cleanup for signing data
- Search for requested signers also in payment and change credentials

## [1.1.10] - 08 / 02 / 2023

- Small cleanup
- Added ShelleyAddress factory from payment and/or stake credentials

## [1.1.9] - 16 / 01 / 2023

- Made more classes CborEncodable
- Added extension to easily convert CborEncodable to json/hex
- Sign transaction now returns WitnessSet directly

## [1.1.8] - 16 / 01 / 2023

- Fixed rewards withdrawals cbor serialization

## [1.1.7] - 14 / 01 / 2023

- ShelleyAddress now exposes fields for credentials / stake credentials / stake bech32 address ( + added tests )
- Removed requirement of providing hrp when it can be derived
- Fixed native scripts parsing from cbor
- Take into consideration requested signers from transaction body

## [1.1.6] - 18 / 12 / 2022

- Fixed hex asset name for json encoding

## [1.1.5] - 28 / 11 / 2022

- Added option for mnemonics size on new wallets

## [1.1.4] - 26 / 11 / 2022

- Added wallet method to export account public key (can be used to derive all other public keys)
- Some style changes

## [1.1.3] - 04 / 11 / 2022

- Avoid altering body when deserializing from HEX

## [1.1.2] - 03 / 11 / 2022

- Added transformation to comput asset fingerprint

## [1.1.1] - 01 / 11 / 2022

- Added `+` and `-` operators for ShelleyValue
- Added tests for the new ShelleyValue operators

# [1.1.0] - 27 / 10 / 2022

- Added api to sign any data message (COSE standard)
- Minor api improvements for Wallet

## [1.0.8 - 1.0.9] - 19 / 10 / 2022

- Changed metadata to accept any cbor
- Moved more utils to transformations file
- Added clarifications for encoding on all strings
- Added bech32 hrp deriving from address bytes

## [1.0.7] - 16 / 10 / 2022

- Setup ShelleyValue parsing to/from hex
- Setup Transformations between hex<->utf8 and hex<->bech32

## [1.0.6] - 10 / 10 / 2022

- Cleaned up code and migrated most of it to freezed
- Added support for full parsing of cardano transactions CBOR (except for some pool specific actions)

## [1.0.5] - 24 / 09 / 2022

- Added bech32 string verification in cardano_sdk_utils
- Cleaned and validated all dependencies
- Removed logger

BREAKING CHANGES

- Renamed `addSignatures` to `copyWithAdditionalSignatures` for ShelleyTransaction to better reflect the action performed

## [1.0.4] - 06 / 09 / 2022

- Changed some readonly lists to be UnmodifiableListView to avoid confusion
- Added method to transaction to create a copy with extra signatures

## [1.0.3] - 05 / 09 / 2022

- Added support for rewards withdrawal
- Added unit tests for signing transactions

## [1.0.2] - 03 / 09 / 2022

- Inspected and updated dependencies
- Added certificate parsing for staking registration and delegation
