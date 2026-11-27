# Pre-UI Backend Readiness Gate

Verify ALL before lifting the UI design/implementation gate:
- [ ] Core data schema accounts for all planned v1 entities (zero known imminent migrations).
- [ ] Deterministic search/indexing benchmarked for latency, RAM, and disk footprint (external-content FTS / non-fragmented shards verified).
- [ ] Third-party ingested text spot-checked for spacing, encoding, and delimiter fidelity.
- [ ] Provenance, citation links, and license/attribution metadata exposed cleanly in API responses.
- [ ] Server-side routing (SPA fallback, metadata/OG headers, health/version endpoints) verified via curl/integration oracles.
- [ ] One frozen design stylesheet/rules doc ratified before writing UI components.
