# Headless CDP Canvas & SSE Capture Checklist

1. **Avoid `--headless --screenshot` on streaming pages:** Launch Chromium with `--remote-debugging-port=0` and drive via CDP (`Page.navigate`, `Runtime.evaluate`).
2. **Synchronous single-frame assertion:**
   ```js
   // Inside one synchronous Runtime.evaluate:
   applyTestState();
   renderFrameNow();
   const ctx = canvas.getContext('2d');
   const data = ctx.getImageData(0, 0, canvas.width, canvas.height).data;
   let nonBlack = 0;
   for (let i = 0; i < data.length; i += 4) {
     if (data[i] + data[i+1] + data[i+2] > 0 && data[i+3] > 0) nonBlack++;
   }
   ({ nonBlack, png: canvas.toDataURL('image/png') });
   ```
3. **Assert armed controls:** Verify `nonBlack > 0` on rendered state AND `nonBlack === 0` (or distinct histogram) on cleared state.
