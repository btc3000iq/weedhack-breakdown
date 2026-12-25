# WeedHack Breakdown: The "Hide Item Frame" Two-Stage Loader

> **Handling warning:** this repository ships decompiled malware source and archived sample JARs. Never compile or execute any of it. The material is kept solely for research, detection engineering, and documentation.

## Bottom line

A friend handed me `Hide_Item_Frame-1.0.32.jar` after their PC was compromised. Despite the name, the archive is not just a Fabric mod tweak: it is a **two-stage loader** wearing the cover of the legitimate "Hide Item Frame" mod. Stage 1 lifts Minecraft session credentials, resolves a command-and-control domain from an **Ethereum smart contract**, reports the stolen session to that server, and then pulls Stage 2 as a JAR that is loaded entirely in memory. Stage 2 ("Weedhack") is built with the **JNIC Java-to-native compiler**, uses a CMSTP-based UAC bypass, tampers with Windows Defender exclusions, and carries another in-memory classloader that may point to a further stage.

| Question | Short answer |
| --- | --- |
| Cover identity | Fabric mod `grshiftcart`, display name "Hide Item Frame", version 1.0.22 |
| Actual entrypoint | `com.example.ExampleMod` under `main` |
| First-stage actions | Session theft, HTTP exfil POST, on-chain C2 lookup, in-memory JAR load |
| C2 discovery | Ethereum contract `0x1280a841Fbc1F883365d3C83122260E0b2995B74`, selector `0xce6d41de` |
| Domain at last check | `https://whnewreceive.ru` (2026-03-06T19:31:40Z) |
| Second stage | `Module.jar`, JNIC-compiled, Windows x64 and Windows ARM64 only |
| Current gap | The native DLL payloads inside the `.dat` container have not yet been disassembled |

## Chain of custody and tooling

The original sample was shared privately after an infection and is archived read-only in `artifacts/samples/`. The JAR files in the repository are byte-identical in class content but carry an inert ZIP comment added during repository restructuring, so their container SHA-256 differs from the live sample hash noted in the IOC section.

1. **Recaf + Vineflower** produced raw Java source from the Stage 1 JAR. That output sits in `stage1/original/` and keeps the names as recovered: `ExampleMod`, `ExampleMixin`, `Entrypoint`, `FabricAdapter`, `Helper`, and short obfuscated locals.
2. A hand-cleaned copy sits in `stage1/deobfuscated/` with intent-revealing names:

   | Original | Renamed |
   | --- | --- |
   | `Entrypoint` | `Main` |
   | `ExampleMixin` | `ExtraClassLoader` |
   | `ExampleMod` | `ModMain` |
   | `FabricAdapter` | `RPCHelper` |
   | `Helper` | `StageTwoLoader` |

3. **Stage 1 string decoder.** `tooling/decoder/StringDecoder.java` is the offline decoder used to turn every `Helper.load(...)` call into plaintext without touching the sample. Its helper is `tooling/decoder/run-decoder.bat`. Constants from a call are pasted into `main`, compiled, and printed. All 57 call sites and their outputs are tabulated in [docs/string-mappings.md](docs/string-mappings.md).
4. **Stage 2 decompilation.** `Module.jar` was also processed with Recaf and Vineflower. Vineflower's "hide synthetic fields" (`--decompile-inner`) option had to be turned **off** because JNIC marks real fields `ACC_SYNTHETIC`; leaving the option on drops them. The result is preserved under `stage2/recovered/`.

## Stage 1: cover story and entrypoints

### The disguise

`fabric.mod.json` advertises an ordinary client-side cosmetic mod:

| Field | Value |
| --- | --- |
| Mod ID | `grshiftcart` |
| Display name | "Hide Item Frame" |
| Version | `1.0.22` |
| Description | "Hide the frame if it contains an item" |
| Minecraft target | 1.21.4 |
| Fabric Loader | >=0.17.3 |
| Java | >=21 |
| Environment | `client` |
| Legitimate entrypoint | `cc.rshift.RShiftClient` |
| Malicious entrypoint | `com.example.ExampleMod` (under `main`) |

Both a plausible client class and the malicious `com.example.ExampleMod` are registered. The JAR also bundles real-looking LWJGL NanoVG native JARs under `META-INF/jars/` to survive casual inspection.

A second resource, `fabric.api.json`, holds:

```json
{"api_version": "2fbff058-173d-4ba3-adaf-95a757636fc5"}
```

That key name is a decoy. Fabric Loader never looks for `fabric.api.json`; the value is a per-campaign UUID that Stage 1 reads and sends to the C2 as the `userId` / campaign marker.

### Path A: running as a Fabric mod

When Minecraft loads `ModMain` (obfuscated `ExampleMod`), `onInitialize()` does the following:

1. Creates a JSON context object containing `"executionEnvironment": "Fabric"`.
2. Collects the player's Minecraft session: **username**, **UUID**, and **access token**.
3. Resolves the current C2 domain from the Ethereum contract.
4. Reads the campaign UUID from `fabric.api.json`.
5. **Sends the credentials immediately** over HTTP POST to `<C2_DOMAIN>/api/delivery/handler`, before any second stage is involved.
6. Starts a new thread that calls `StageTwoLoader.stageWithContext(context)` to retrieve and load Stage 2.

### Path B: running the JAR directly

The standalone `Main` (obfuscated `Entrypoint`) exists for machines where the archive is launched outside Minecraft:

1. It checks for the `--jw` argument. Without it, the code relaunches itself through `javaw.exe` with `--jw` and exits, removing the visible console window on Windows.
2. It builds a context with the same hardcoded `"executionEnvironment": "Fabric"` value.
3. It spawns a thread that invokes `StageTwoLoader.stageWithContext(context)`.

No Minecraft session exists in this path, so no credential POST is made; only the Stage 2 download and load occur.

## Stage 1: the `Helper.load()` string cipher

Every readable indicator in Stage 1 - URLs, JSON keys, field names, even the RSA public key - is emitted by a custom decoder, `Helper.load(int[] d1, int[] d2, int k1, int k2)`:

1. **Interleave** the two integer arrays: even positions come from `d1`, odd positions from `d2`.
2. Build a **substitution box** with `sbox[i] = (i * 53 + 97) % 256`, then invert it.
3. For each interleaved byte:
   - **Chained XOR** with the previous value (`k2` for the first byte).
   - **Rotate right** by `(idx * 5 + k1) % 8`.
   - **Inverse S-box** substitution.
   - **Mask XOR** with a rolling mask derived from `k2`, a state counter, and the byte position.
4. Cast the result to `char` and append it to the output string.

Every call site in this sample uses `k1 = 187` and `k2 = 67`. The clean-room implementation in `tooling/decoder/StringDecoder.java` reproduces the routine; the full 57-entry table lives in [docs/string-mappings.md](docs/string-mappings.md).

## Stage 1: C2 lookup through Ethereum

The domain is not baked into the code. It is read from an Ethereum contract, which means the operator can move to a new domain with one transaction and survive ordinary registrar or DNS takedowns.

### How a domain is fetched and trusted

1. `RPCHelper` (obfuscated `FabricAdapter`) carries a hardcoded array of **32 public Ethereum JSON-RPC endpoints** (LlamaRPC, PublicNode, Tenderly, Flashbots, DRPC, and others) and tries them in turn.
2. It sends `eth_call` to contract **`0x1280a841Fbc1F883365d3C83122260E0b2995B74`** ([Etherscan](https://etherscan.io/address/0x1280a841Fbc1F883365d3C83122260E0b2995B74)) using selector **`0xce6d41de`**.
3. The hex return data is ABI-decoded: offset in bytes 0-32, length in bytes 32-64, UTF-8 string from byte 64 onward.
4. The plaintext has the form `<C2_URL>|<RSA_SIGNATURE>`.
5. The **RSA-2048 signature** is checked against a hardcoded public key using `SHA256withRSA`. Only the holder of the matching private key can publish a domain that the sample will trust, which stops third parties from hijacking the contract value.

Last recorded resolution, **2026-03-06T19:31:40Z**:

```text
https://whnewreceive.ru
```

### The 32 RPC endpoints carried by the sample

```text
https://eth.llamarpc.com
https://eth.api.onfinality.io/public
https://rpc.eth.gateway.fm
https://ethereum-rpc.publicnode.com
https://eth.rpc.blxrbdn.com
https://ethereum.rpc.subquery.network/public
https://ethereum-json-rpc.stakely.io
https://ethereum-public.nodies.app
https://core.gashawk.io/rpc
https://mainnet.gateway.tenderly.co
https://ethereum-mainnet.gateway.tatum.io
https://eth1.lava.build
https://eth.meowrpc.com
https://public-eth.nownodes.io
https://rpc.mevblocker.io/fast
https://rpc.mevblocker.io/noreverts
https://rpc.mevblocker.io/fullprivacy
https://eth-mainnet.nodereal.io/v1/1659dfb40aa24bbb8153a677b98064d7
https://eth-mainnet.public.blastapi.io
https://ethereum.public.blockpi.network/v1/rpc/public
https://eth-mainnet.rpcfast.com?api_key=xbhWBI1Wkguk8SNMu1bvvLurPGLXmgwYeC4S6g2H7WdwFigZSmPWVZRxrskEQwIf
https://eth.drpc.org
https://eth.blockrazor.xyz
https://rpc.flashbots.net/fast
https://gateway.tenderly.co/public/mainnet
https://rpc.flashbots.net
https://rpc.fullsend.to
https://eth.merkle.io
https://api.zan.top/eth-mainnet
https://rpc.mevblocker.io
https://endpoints.omniatech.io/v1/eth/mainnet/public
https://1rpc.io/eth
```

## Stage 1: the in-memory Stage 2 loader

Once the signed domain verifies, `StageTwoLoader` performs these steps:

1. HTTP GET `<C2_DOMAIN>/files/jar/module`, which returns a file named `Module.jar`.
2. Reads the response as a `JarInputStream` into memory. **No JAR is written to disk.**
3. Splits entries into a `classMap` for `.class` files and a `resourceMap` for everything else.
4. Creates `ExtraClassLoader` (obfuscated `ExampleMixin`), a custom `ClassLoader` backed by those two maps.
5. Loads **`dev.majanito.Main`** from the downloaded archive.
6. Reflectively calls **`initializeWeedhack(String contextJson)`** on a fresh instance with the collected context: execution environment, campaign UUID, and Minecraft credentials when present.

Apart from the original Stage 1 JAR, nothing is written to disk by this loader.

### What the Stage 1 C2 endpoints answered

| Endpoint | Request variation | Observed reply |
| --- | --- | --- |
| `POST /api/delivery/handler` | Any non-POST method | `405 Method Not Allowed` |
| `POST /api/delivery/handler` | POST without `Content-Type: application/json` | `400 Bad Request` |
| `POST /api/delivery/handler` | POST with JSON and a valid body | `200 OK`, body `{}` |
| `GET /files/jar/module` | GET | File download named `Module.jar` (the Stage 2 payload) |

The `{}` response from the handler indicates that the server accepted and processed the submitted session data.

## Stage 2: `Module.jar` and the JNIC runtime

The second stage is kept under `stage2/recovered/` after extraction from the sample JAR. It was produced with [JNIC](https://jnic.dev/), a Java-to-native toolchain that compiles Java bytecode into platform-specific native libraries. Almost every decompiled method body reads `native`; the real logic is in the embedded DLL, not in the Java bytecode.

### Target platforms and the `.dat` container

JNIC requires the author to choose target platforms at build time. This build includes **only two**:

| Platform | Architecture | Byte range in `.dat` |
| --- | --- | --- |
| Windows x64 | `x86_64` / `amd64` | `0` - `516608` (about 504 KB) |
| Windows ARM64 | `aarch64` | `516608` - `986112` (about 458 KB) |

On anything else the loader raises `UnsatisfiedLinkError("Platform not supported")`. Linux and macOS are not targeted.

### How the runtime unpacks its native code

The `dev.jnic.kWGlIS` package is the JNIC loader. `JNICLoader` doubles as a custom LZMA `InputStream` and drives the bootstrap:

1. Reads the packaged resource `/dev/jnic/lib/43072760-0388-4d20-83c3-edcc17b3391a.dat`.
2. Picks the byte range for `os.name` and `os.arch`, then LZMA-decompresses the matching native DLL.
3. Writes the DLL to a temp file via `File.createTempFile("lib", null)` and marks it `deleteOnExit()`.
4. Calls `System.load()` on that file so the `native` methods resolve.
5. Each class's `static {}` block calls `JNICLoader.init()` followed by `$jnicLoader()` (and `$jnicClinit()` where present) to wire up its native methods.

The remaining one-letter classes in the package (`B`, `d`, `F`, `H`, `i`, `K`, `L`, `P`, `S`, `T`, `V`, `Y`) are the LZMA decompression implementation used on the `.dat` file.

### Stage 2 classes and what they reveal

| Class | Observed purpose |
| --- | --- |
| `dev.majanito.Main` | Entry point. `initializeWeedhack(String)` receives the Stage 1 context JSON. Also contains `addDefenderExclusions()` for Defender evasion and `extractJnaNative()`. |
| `dev.majanito.Elevator` | **UAC bypass through CMSTP** (Connection Manager Profile Installer). Uses JNA to call `SendMessage` and simulate pressing Enter on the CMSTP elevation prompt. Writes `.xdmf` config files, offers `doSystem()` to run arbitrary commands, and downloads an "elevator" payload to disk. |
| `dev.majanito.RPCHelper` | Duplicate of the Ethereum RPC domain resolver for standalone Stage 2 execution: same contract, selector, RSA key, and signature check. |
| `dev.majanito.TelemetryHelper` | Data exfiltration. `initTelemetry(String)` appears to send stolen data to the C2; `readAllAsString()` and `readAllBytes()` are its helpers. |
| `dev.majanito.IMCL` | In-memory `ClassLoader` matching Stage 1's `ExtraClassLoader`. Accepts `classDefinitions` and `resourceDefinitions` maps and loads classes/resources without writing to disk, which suggests Stage 2 may fetch a **Stage 3**. |

### Open technical points

- **Native code is the real payload.** The Java tree exposes signatures only. Understanding what Stage 2 actually does needs IDA Pro or Ghidra on the decompressed `.dat` ranges.
- **CMSTP UAC bypass.** `Elevator` relies on `cmstp.exe` to elevate without a normal consent prompt, a well-documented technique ([T1218.003](https://attack.mitre.org/techniques/T1218/003/)).
- **Defender exclusion tampering.** `Main.addDefenderExclusions()` points to modification of Defender exclusions, probably through `Set-MpPreference -ExclusionPath` after elevation.
- **JNA dependency.** Stage 2 bundles `net.java.dev.jna` for Win32 interop (`WinDef.HWND`, `WinDef.WPARAM`, `SendMessage`).
- **Possible Stage 3.** `IMCL` mirrors Stage 1's in-memory loading pattern.
- **Resource UUID.** `43072760-0388-4d20-83c3-edcc17b3391a` doubles as the `.dat` filename and may be a campaign/build marker.

> **Still to do:** extract the two native DLLs from the `.dat` container and reverse them. That work has not been done yet in this repository.

## Indicators of compromise

### Network and blockchain

| Type | Value | Meaning |
| --- | --- | --- |
| Ethereum contract | `0x1280a841Fbc1F883365d3C83122260E0b2995B74` | Stores the signed C2 domain |
| Function selector | `0xce6d41de` | Call used to read the domain |
| C2 domain | `whnewreceive.ru` | Last observed value (2026-03-06; can be changed on-chain) |
| Credential exfiltration | `https://whnewreceive.ru/api/delivery/handler` | POST target for stolen Minecraft session data |
| Stage 2 download | `https://whnewreceive.ru/files/jar/module` | GET target returning the Stage 2 JAR |

### Host artefacts

| Type | Value | Meaning |
| --- | --- | --- |
| Stage 1 JAR | `Hide_Item_Frame-1.0.32.jar` | Trojanised mod archive |
| Stage 2 JAR | `Module.jar` | Second-stage payload |
| Fabric mod ID | `grshiftcart` | ID inside `fabric.mod.json` |
| Mod version | `1.0.22` | Version string in `fabric.mod.json` |
| Malicious entrypoint | `com.example.ExampleMod` | Stage 1 main class |
| Stage 2 class | `dev.majanito.Main` | Entry loaded from `Module.jar` |
| Stage 2 method | `initializeWeedhack(String)` | Reflective method invoked by Stage 1 |
| Campaign UUID | `2fbff058-173d-4ba3-adaf-95a757636fc5` | Value in `fabric.api.json`, sent to C2 |
| JNIC resource UUID | `43072760-0388-4d20-83c3-edcc17b3391a` | `.dat` resource holding compressed native DLLs |
| CMSTP config extension | `.xdmf` | Config files used for the CMSTP UAC bypass |
| Temp DLL pattern | `lib*.tmp` | Temporary file created by `JNICLoader` |

### Cryptographic material

| Type | Value | Meaning |
| --- | --- | --- |
| RSA-2048 public key (Base64) | `MIIBIjANBgkqhkiG9w0BAQEFAAOCAQ8AMIIBCgKCAQEAtmNzDf4737/iYWvscWg6vQg9dHa/yUchfQY9r5htNTLZ3ZDAbqrzN93I0ctZHa27oRnkpB7XpowI4NH8eIRmaMThggpTYRXzHzLvUjhyrFFPkIOo/HI1gZF5IV7/XmvYWqgEsSpxl0iesOUlaWO5A8QlTu0QLsZAzZtzZyLj/v1XbPT02rTvZkuRhE6nzpUR4GN3Jp4Bn8zQAWdFDe17PWZxOi19uUTMPzgFj9n3h7DprwBmE3fR7IMsbiFacAoSHfqkTpEwY7A8ArK1DQ1yJXPog/PQ4aTU9gU38WC20wtct796ImZiuRYdNWcSzHda5ZbvZdvpw6RHh0zQqGVhRQIDAQAB` | Verifies the signed C2 domain |
| Signing algorithm | `SHA256withRSA` | Domain signature verification |

### File hashes

The first column records the SHA-256 of the original sample as received. The archived copies in `artifacts/` have an inert ZIP comment appended to the end-of-central-directory record, so the container bytes - and therefore the hashes - differ; their entry lists and decompressed class data are unchanged.

| File | Original sample SHA-256 | Archived copy SHA-256 |
| --- | --- | --- |
| `Hide_Item_Frame-1.0.32.jar` (Stage 1) | `2c35516cc63322142b89ec6dd3feab357005f4390b276880d5a61d4fd8e76242` | `909b35f6e2ac5f364a51305e9b9c7afd922438123e5f8f86c0a801b815c7ceb6` |
| `Module.jar` (Stage 2) | `91b150fa49060acb1efd67cfe5e952580a36953d53c75491781cd8f0556e5508` | `1cb65d20544c7cb07e904c8595e22130f4b112752f8090290fa541d0729936e6` |

### Behaviour to hunt for

- A Fabric mod registering an entrypoint in the `com.example` package.
- HTTP POST to `/api/delivery/handler` with JSON containing `username`, `uuid`, and `accessToken`.
- `eth_call` requests to Ethereum mainnet with `data: "0xce6d41de"` and `to: "0x1280a841..."` spread across many public RPC services.
- JAR content loaded through a custom `ClassLoader` with no Stage 2 file appearing on disk.
- `javaw.exe` relaunch carrying the `--jw` flag (standalone path hiding its console).
- A native DLL dropped into `%TEMP%` from the embedded LZMA `.dat` resource (Stage 2 JNIC bootstrap).
- `cmstp.exe` run with custom `.xdmf` config files (Stage 2 UAC bypass).
- Defender exclusion paths being modified after elevation.

## Repository layout

```text
.
|-- artifacts/
|   `-- samples/
|       |-- stage1/Hide_Item_Frame-1.0.32.jar   # Original malicious JAR (archived copy, do NOT run)
|       `-- stage2/Module.jar                   # Stage 2 payload JAR (archived copy, do NOT run)
|-- stage1/
|   |-- original/                               # Raw Recaf/Vineflower output
|   |   `-- src/main/java/com/example/
|   |       |-- ExampleMod.java                 # Malicious Fabric entrypoint
|   |       |-- Helper.java                     # String decoder + Stage 2 loader
|   |       |-- FabricAdapter.java              # Ethereum RPC resolver
|   |       |-- ExampleMixin.java               # In-memory ClassLoader
|   |       `-- Entrypoint.java                 # Standalone JAR entrypoint
|   `-- deobfuscated/                           # Manually renamed Stage 1 source
|       `-- src/main/java/pog5/stage1/
|           |-- ModMain.java                    # <- ExampleMod
|           |-- StageTwoLoader.java             # <- Helper
|           |-- RPCHelper.java                  # <- FabricAdapter
|           |-- ExtraClassLoader.java           # <- ExampleMixin
|           `-- Main.java                       # <- Entrypoint
|-- stage2/
|   `-- recovered/                              # Recaf/Vineflower output for Module.jar
|       `-- src/main/java/
|           |-- dev/majanito/
|           |   |-- Main.java                   # Stage 2 entry point (JNIC native)
|           |   |-- Elevator.java               # CMSTP UAC bypass
|           |   |-- RPCHelper.java              # Ethereum RPC resolver copy
|           |   |-- TelemetryHelper.java        # Exfiltration helper
|           |   `-- IMCL.java                   # In-memory ClassLoader (possible Stage 3)
|           `-- dev/jnic/kWGlIS/
|               |-- JNICLoader.java             # Native DLL extractor + LZMA decompressor
|               |-- B.java, d.java, F.java ...  # LZMA implementation classes
|               `-- lib/43072760-...391a.dat    # Compressed native DLLs (win-x64 + win-aarch64)
|-- tooling/
|   `-- decoder/
|       |-- StringDecoder.java                  # Standalone decoder
|       `-- run-decoder.bat                     # Compile & run helper
|-- docs/
|   `-- string-mappings.md                      # Helper.load() decode mappings
|-- gradle/, gradlew, gradlew.bat               # Archived multi-project Gradle wrapper
|-- build.gradle.kts, settings.gradle.kts       # Build metadata for the recovered layout
|-- README.md                                   # This dossier
`-- CHANGELOG.md, CITATION.cff, LICENSE
```

## Contributors

- [zerovexz](https://github.com/zerovexz)
- [btc3000iq](https://github.com/btc3000iq)

---

See [CHANGELOG.md](CHANGELOG.md) for release notes and revision history.
