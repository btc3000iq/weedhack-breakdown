# WeedHack — Starter Notes

Original analysis notes on **WeedHack**, a Minecraft-focused malware-as-a-service (MaaS)
infostealer / RAT operation active since at least January 2026.

Written from public reporting and sample-level reasoning; original summary, not a copy
of any existing write-up. Sources credited at the bottom.

## Family snapshot

| Field | Value |
|---|---|
| Type | Infostealer / RAT (MaaS) |
| Target | Minecraft users |
| Delivery | SEO poisoning + fake Fabric mods / clients |
| Architecture | Two-stage: stage 1 stealer/downloader, stage 2 fetched at runtime |
| Obfuscation (v2) | JNIC native obfuscation + blockchain C2 fallback |
| Scale reported | 3,820+ unique malicious JARs, 240+ distribution URLs |
| Operator tooling | Buyer dashboard for stolen credentials |

## Execution chain (summary)

1. **Distribution:** WeedHack is pushed through SEO poisoning and fake Minecraft
   clients/mods (e.g. a loader disguised as "Hide Item Frame").
2. **Stage 1:** a credential stealer and downloader runs inside the mod.
3. **Stage 2:** the second-stage payload is fetched at runtime from operator
   infrastructure, keeping the initial JAR small and mutable.
4. **C2:** primary C2 plus a blockchain-based fallback (v2), so blocking the domain
   alone is not sufficient.
5. **Exfil:** browser data, Discord tokens, and crypto wallet material are reported as
   collection targets.
6. **RAT features:** remote desktop, webcam activation, keylogging, reverse shell, file
   management, and screen sharing are reported in the premium tier.

## Repo map

- `notes/known-facts.md` — detailed behavior, stages, obfuscation, exfil, dashboard
- `notes/indicators.md` — indicators and detection surface
- `rules/weedhack_starter.yar` — starter YARA rule

## Sources

- https://mcafee.com/blogs/other-blogs/mcafee-labs/weedhack-minecraft-malware-as-a-service-campaign-research
- https://blog.polyswarm.io/from-minecraft-mods-to-malware-as-a-service-inside-the-weedhack-ecosystem
- https://www.broadcom.com/support/security-center/protection-bulletin/weedhack-malware-via-seo-poisoning
- https://bleepingcomputer.com/news/security/over-116-000-minecraft-systems-infected-in-weedhack-malware-campaign
- https://thehackernews.com/2026/06/weedhack-attacks-minecraft-users.html
- https://github.com/pog5/weedhack-analysis (referenced, not copied)
- https://0xresetti.github.io/weedhack.html
- https://donutscan.org/malware/weedhack

> Archived starter notes from the initial commit; later commits replace this file with the full write-up.
