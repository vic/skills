---
name: headless-visual-qa
description: Deterministic headless-browser visual & canvas QA law (ALL web projects) — canvas backing-store truth (toDataURL / getImageData instead of black compositor screenshots), CDP synchronous capture on SSE/live-stream pages, and non-flaky visual assertions. Use whenever testing or screenshotting web apps, WebGL/2D canvases, or streaming dashboards headlessly.
---

# HEADLESS VISUAL & CANVAS QA LAW (global)

**Assets in this skill:**
- `references/cdp-canvas-checklist.md` — exact Chrome DevTools Protocol (CDP) patterns for `<canvas>` pixel verification and SSE/live-stream deterministic capture.

---

## 1. Canvas Backing-Store Truth (Never Trust Black Headless Screenshots)
- Under headless Chromium (`--disable-gpu` / SwiftShader), `Page.captureScreenshot` frequently composites `<canvas>` elements as solid black even when drawn properly.
- **Oracle law:** Read the canvas backing store directly via `canvas.toDataURL()` and `ctx.getImageData(0, 0, w, h)` — assert non-black pixel counts and expected color-class histograms as ground truth.

## 2. Deterministic Capture on SSE / WebSocket / Live-Refresh Pages
- **Never use CLI `--headless --screenshot=URL`** on pages with open SSE (`EventSource`) or WebSocket streams — it hangs forever waiting for network-idle.
- Drive headless Chrome directly via CDP, and execute **UI state mutation + render flush + backing-store capture synchronously inside a single `Runtime.evaluate`** so background live-refresh timers cannot clobber the frame between action and capture.
