# WeedHack — Starter Notes

> IOCs from public reporting. Add real sample hashes from your own collection rather
> than inventing values.

## Behavioral / structural indicators

| Type | Value | Notes |
|---|---|---|
| C2 domain | `weedhack.cy` | Reported primary C2 |
| C2 fallback | Blockchain-based (v2) | Blocklist alone insufficient |
| Obfuscation | JNIC native (v2) | Native code loaded into JVM mod |
| Loader name | "Hide Item Frame" | Fake Fabric mod disguise |
| Architecture | Stage 1 stealer/downloader → stage 2 runtime fetch | Mutable remote payload |
| Targets | Browser data, Discord tokens, crypto wallets | Collection set |
| RAT features | Remote desktop, webcam, keylog, reverse shell, file mgmt, screen share | Premium tier |
| Scale | 3,820+ malicious JARs, 240+ URLs, 116,000+ hosts | Reported campaign size |
| Delivery | SEO poisoning + fake clients/mods | Primary distribution |

## Sample indicators (fill from your collection)

| Type | Value | Source |
|---|---|---|
| SHA256 | _<add from local sample>_ | local |
| JAR name | _<observed mod name>_ | local |
| Stage 2 URL | _<observed fetch URL>_ | local |

## Detection ideas

- **Host:** Fabric mod that fetches a remote payload at runtime (child process + network).
- **Host:** JVM process loading JNIC/native components unexpectedly.
- **Network:** blockchain C2 fallback lookups from mod processes.
- **Network:** monitor `weedhack.cy` and similar operator domains.
- **Supply chain:** watch for newly registered Minecraft mod/client domains ranking via SEO.
- **YARA:** see `rules/weedhack_starter.yar`.

> Archived starter notes from the initial commit; later commits replace this file with the full write-up.
