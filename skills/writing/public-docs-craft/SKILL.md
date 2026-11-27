---
name: public-docs-craft
description: Public documentation, README, and release-copy law (ALL projects) — audience-matched plain human prose, privacy firewall (redacting internal strategy/handles/paths), terminology-migration boundaries, bidirectional README-vs-HEAD accuracy audits, and non-ranking contributor credits. Complements ste-writing for public-facing content.
---

# PUBLIC DOCS & PRIVACY FIREWALL LAW (global)

Pair with `/ste-writing` for technical clarity. Use this skill whenever writing or auditing public READMEs, release notes, websites, funding copy, or external announcements.

**Assets in this skill:**
- `scripts/privacy-firewall.sh` — scans public-facing docs for internal paths, private IPs, local hostnames, internal financial/strategy markers, and unredacted personal tokens before publishing.

---

## 1. Audience-Matched Voice & Privacy Firewall
- Keep terse agent shorthand strictly inside internal meta-notes; write public copy in warm, clear, concrete human prose ordered from simplest user benefit to technical depth.
- **Privacy firewall:** Never publish internal business/funding targets, private machine paths (`~/...`, `/home/...`), private LAN IPs, or unauthorized third-party handles/org names. Run `scripts/privacy-firewall.sh <file-or-dir>` before publishing.

## 2. Bidirectional Accuracy Audit (README vs. HEAD)
Audit public docs against the real current `HEAD` in **BOTH** directions:
- **Overclaiming-by-omission:** Never hide known core limitations, experimental flags, or unsupported platforms.
- **Underclaiming:** Update docs when shipped capabilities outgrow old disclaimers.
- Verify every example command, flag, and link against the live repository.

## 3. Terminology-Migration & Credits Hygiene
- When renaming a core concept across docs, update prose and glossaries uniformly while **preserving** verbatim third-party quotes, external titles/URLs, and backward-compatible code identifiers.
- Credit contributors and maintainers warmly without competitive ranking framing.
