# WeedHack — Starter Notes

## 1. Operation model

WeedHack is sold as a **MaaS** product: operators buy access and receive a dashboard to
review stolen credentials. The operation targets the **Minecraft** community and has been
active since at least **January 2026**. The commercial framing explains several design
choices (small mutable stage 1, premium RAT feature tier, buyer-facing panel).

## 2. Delivery

- **SEO poisoning:** the campaign pushes WeedHack-laden mods/clients up search results so
  users download them believing they are legitimate.
- **Fake clients and mods:** reported loaders include a mod disguised as
  *"Hide Item Frame"*. The breadth of the campaign is large — reporting counts
  **3,820+ unique malicious JARs** across **240+ distribution URLs**, with
  **116,000+ infected systems** reported in one coverage.

## 3. Two-stage architecture

- **Stage 1 (stealer + downloader):** runs inside the mod, collects credentials and
  fetches the second stage at runtime. Keeping stage 2 remote means the distributed JAR
  stays small and the operator can swap payloads without re-distributing.
- **Stage 2 (runtime fetch):** the fetched payload carries the richer RAT/stealer
  functionality. This is the same "loader + remote payload" pattern seen in SilentNet and
  Jevil, and it defeats naive static analysis of the initial JAR.

## 4. Obfuscation and C2 resilience

- **v1:** pure Java, comparatively easy to analyze.
- **v2:** introduces **JNIC native obfuscation** and a **blockchain-based C2 fallback**.
  The blockchain fallback means DNS/blocklist defenses alone are insufficient — the
  operator can keep C2 alive even if the primary domain is taken down.

## 5. Collection and exfiltration targets

Reported collection targets:
- Browser data (saved passwords, cookies)
- **Discord** tokens
- **Crypto wallet** material

## 6. RAT feature tier

Premium offerings reported: remote desktop, webcam activation, keylogging, reverse shell,
file management, and screen sharing. This puts WeedHack firmly in the **RAT + stealer**
category rather than a pure infostealer.

## 7. Detection notes

See `rules/weedhack_starter.yar`. Strong signals:
- A Fabric mod that downloads a second payload at runtime (network + child process).
- JNIC/native-loaded components inside a JVM mod.
- Blockchain C2 fallback traffic (see SilentNet analysis for the `eth_call` pattern).
- SEO-poisoned distribution: monitor for freshly registered mod/client domains ranking
  for Minecraft terms.

## 8. Open questions

- Exact stage 2 fetch URL(s) and JNIC implementation details were not independently
  confirmed here; re-derive from fresh samples.
- Whether the buyer dashboard exposes wallet keys or only credential lists needs
  sample-level confirmation.

> Archived starter notes from the initial commit; later commits replace this file with the full write-up.
