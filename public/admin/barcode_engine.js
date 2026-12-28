/**
 * Kiran's POS — Turbo Multi-Engine Barcode & Printed-Digits Scanner (v2).
 *
 * Waterfall for maximum speed & accuracy on mobile browsers (Android Chrome,
 * iOS Safari, Firefox):
 *   1. Native hardware-accelerated `BarcodeDetector` (0 ms startup, Chromium).
 *   2. `@undecaf/zbar-wasm` (gold-standard C POS engine compiled to WASM —
 *      reads curved, wrinkled, low-light, and angled EAN-13/UPC-A in ~10-25ms).
 *   3. Fixed `@zxing/library` fallback (`setHints` + `TRY_HARDER`).
 *   4. Automatic Printed-Digits OCR (`Tesseract.js v5`, digits-only whitelist
 *      `0123456789` + GS1 EAN-13/EAN-8/UPC-A check-digit validator) to capture
 *      the printed barcode number underneath the bars automatically!
 */
(function () {
  const NATIVE_FORMATS = [
    'ean_13',
    'ean_8',
    'upc_a',
    'upc_e',
    'code_128',
    'code_39',
    'itf',
    'qr_code',
  ];

  const ZBAR_URL =
    'https://cdn.jsdelivr.net/npm/@undecaf/zbar-wasm@0.11.0/dist/index.js';
  const ZXING_URL = 'https://unpkg.com/@zxing/library@0.21.3';
  const TESSERACT_URL =
    'https://cdn.jsdelivr.net/npm/tesseract.js@5/dist/tesseract.min.js';

  const sessions = new Map();
  let zbarModule = null;
  let zbarLoadPromise = null;
  let zxingLoadPromise = null;
  let tesseractLoadPromise = null;
  let ocrWorker = null;
  let ocrWorkerPromise = null;
  let audioCtx = null;

  // --- Audio feedback ---
  function playBeep() {
    try {
      const Ctx = window.AudioContext || window.webkitAudioContext;
      if (!Ctx) return;
      if (!audioCtx) audioCtx = new Ctx();
      if (audioCtx.state === 'suspended') audioCtx.resume();
      const osc = audioCtx.createOscillator();
      const gain = audioCtx.createGain();
      osc.type = 'sine';
      osc.frequency.setValueAtTime(1880, audioCtx.currentTime);
      gain.gain.setValueAtTime(0.15, audioCtx.currentTime);
      gain.gain.exponentialRampToValueAtTime(0.001, audioCtx.currentTime + 0.085);
      osc.connect(gain);
      gain.connect(audioCtx.destination);
      osc.start();
      osc.stop(audioCtx.currentTime + 0.09);
    } catch (_) {}
  }

  // --- GS1 / Retail Check-Digit Validators (eliminates false OCR reads) ---
  function isValidEan13(code) {
    if (!/^\d{13}$/.test(code)) return false;
    let sum = 0;
    for (let i = 0; i < 12; i++) {
      sum += Number(code[i]) * (i % 2 === 0 ? 1 : 3);
    }
    const check = (10 - (sum % 10)) % 10;
    return check === Number(code[12]);
  }

  function isValidUpcA(code) {
    if (!/^\d{12}$/.test(code)) return false;
    let sum = 0;
    for (let i = 0; i < 11; i++) {
      sum += Number(code[i]) * (i % 2 === 0 ? 3 : 1);
    }
    const check = (10 - (sum % 10)) % 10;
    return check === Number(code[11]);
  }

  function isValidEan8(code) {
    if (!/^\d{8}$/.test(code)) return false;
    let sum = 0;
    for (let i = 0; i < 7; i++) {
      sum += Number(code[i]) * (i % 2 === 0 ? 3 : 1);
    }
    const check = (10 - (sum % 10)) % 10;
    return check === Number(code[7]);
  }

  function isValidRetailCode(code) {
    if (code.length === 13) return isValidEan13(code);
    if (code.length === 12) return isValidUpcA(code);
    if (code.length === 8) return isValidEan8(code);
    return false;
  }

  function extractBarcodeDigitsFromText(rawText) {
    if (!rawText) return null;
    // First remove spaces between digit groups (e.g. "8 901058 852295")
    const lines = rawText.split(/\r?\n/);
    const candidates = [];

    for (const line of lines) {
      const compact = line.replace(/[^0-9]/g, '');
      if (compact.length >= 8 && compact.length <= 16) {
        // Slide window to find any valid EAN-13, UPC-A, or EAN-8 checksum
        for (const len of [13, 12, 8]) {
          for (let i = 0; i <= compact.length - len; i++) {
            const slice = compact.slice(i, i + len);
            if (isValidRetailCode(slice)) {
              // Strongly prefer GS1 India (890...) or valid 13-digit codes
              candidates.push({
                code: slice,
                score: (len === 13 ? 10 : len === 12 ? 7 : 5) +
                  (slice.startsWith('890') ? 5 : 0),
              });
            }
          }
        }
      }
    }

    if (candidates.length === 0) return null;
    candidates.sort((a, b) => b.score - a.score);
    return candidates[0].code;
  }

  // --- Lazy / Prewarmed Engine Loaders ---
  function loadZBar() {
    if (zbarModule) return Promise.resolve(zbarModule);
    if (zbarLoadPromise) return zbarLoadPromise;
    zbarLoadPromise = import(ZBAR_URL)
      .then((mod) => {
        zbarModule = mod;
        return mod;
      })
      .catch(() => {
        zbarLoadPromise = null;
        return null;
      });
    return zbarLoadPromise;
  }

  function loadZXing() {
    if (window.ZXing) return Promise.resolve(window.ZXing);
    if (zxingLoadPromise) return zxingLoadPromise;
    zxingLoadPromise = new Promise((resolve) => {
      const script = document.createElement('script');
      script.src = ZXING_URL;
      script.async = true;
      script.onload = () => resolve(window.ZXing || null);
      script.onerror = () => {
        zxingLoadPromise = null;
        resolve(null);
      };
      document.head.appendChild(script);
    });
    return zxingLoadPromise;
  }

  function loadTesseract() {
    if (window.Tesseract) return Promise.resolve(window.Tesseract);
    if (tesseractLoadPromise) return tesseractLoadPromise;
    tesseractLoadPromise = new Promise((resolve) => {
      const script = document.createElement('script');
      script.src = TESSERACT_URL;
      script.async = true;
      script.onload = () => resolve(window.Tesseract || null);
      script.onerror = () => {
        tesseractLoadPromise = null;
        resolve(null);
      };
      document.head.appendChild(script);
    });
    return tesseractLoadPromise;
  }

  async function getOcrWorker() {
    if (ocrWorker) return ocrWorker;
    if (ocrWorkerPromise) return ocrWorkerPromise;
    ocrWorkerPromise = (async () => {
      const Tesseract = await loadTesseract();
      if (!Tesseract) {
        ocrWorkerPromise = null;
        return null;
      }
      const worker = await Tesseract.createWorker('eng');
      await worker.setParameters({
        tessedit_char_whitelist: '0123456789 ',
        tessedit_pageseg_mode: '6',
      });
      ocrWorker = worker;
      return worker;
    })().catch(() => {
      ocrWorkerPromise = null;
      return null;
    });
    return ocrWorkerPromise;
  }

  async function createNativeDetector() {
    if (!('BarcodeDetector' in window)) return null;
    try {
      const supported =
        typeof window.BarcodeDetector.getSupportedFormats === 'function'
          ? await window.BarcodeDetector.getSupportedFormats()
          : NATIVE_FORMATS;
      const wanted = NATIVE_FORMATS.filter((f) => supported.includes(f));
      if (wanted.length === 0) return null;
      return new window.BarcodeDetector({ formats: wanted });
    } catch (_) {
      return null;
    }
  }

  function buildZXingReader(ZXing) {
    const hints = new Map();
    const fmt = ZXing.BarcodeFormat;
    hints.set(ZXing.DecodeHintType.POSSIBLE_FORMATS, [
      fmt.EAN_13,
      fmt.EAN_8,
      fmt.UPC_A,
      fmt.UPC_E,
      fmt.CODE_128,
      fmt.CODE_39,
      fmt.ITF,
    ]);
    hints.set(ZXing.DecodeHintType.TRY_HARDER, true);
    const reader = new ZXing.MultiFormatReader();
    // Fix: MultiFormatReader ignores constructor args — must call setHints()!
    reader.setHints(hints);
    return reader;
  }

  // --- Image Preprocessing Helpers ---
  function enhanceContrast(imageData) {
    const data = imageData.data;
    let min = 255;
    let max = 0;
    // Sample every 16th pixel for fast luminance bounds
    for (let i = 0; i < data.length; i += 64) {
      const lum = (data[i] * 77 + data[i + 1] * 150 + data[i + 2] * 29) >> 8;
      if (lum < min) min = lum;
      if (lum > max) max = lum;
    }
    const range = Math.max(24, max - min);
    for (let i = 0; i < data.length; i += 4) {
      const lum = (data[i] * 77 + data[i + 1] * 150 + data[i + 2] * 29) >> 8;
      const stretched = Math.max(0, Math.min(255, ((lum - min) * 255) / range));
      data[i] = stretched;
      data[i + 1] = stretched;
      data[i + 2] = stretched;
    }
    return imageData;
  }

  function binarizeForOcr(imageData) {
    const data = imageData.data;
    let sum = 0;
    let count = 0;
    for (let i = 0; i < data.length; i += 16) {
      sum += (data[i] * 77 + data[i + 1] * 150 + data[i + 2] * 29) >> 8;
      count++;
    }
    const avg = count > 0 ? sum / count : 128;
    const threshold = avg * 0.86;
    for (let i = 0; i < data.length; i += 4) {
      const lum = (data[i] * 77 + data[i + 1] * 150 + data[i + 2] * 29) >> 8;
      const val = lum < threshold ? 0 : 255;
      data[i] = val;
      data[i + 1] = val;
      data[i + 2] = val;
    }
    return imageData;
  }

  function drawCrop(videoEl, canvas, ctx, sxRatio, syRatio, swRatio, shRatio, maxW, rotateDeg) {
    const vw = videoEl.videoWidth;
    const vh = videoEl.videoHeight;
    if (!vw || !vh) return null;

    const sx = Math.floor(vw * sxRatio);
    const sy = Math.floor(vh * syRatio);
    const sw = Math.max(64, Math.floor(vw * swRatio));
    const sh = Math.max(64, Math.floor(vh * shRatio));

    const scale = Math.min(1, maxW / Math.max(sw, sh));
    const dw = Math.max(64, Math.floor(sw * scale));
    const dh = Math.max(64, Math.floor(sh * scale));

    if (rotateDeg === 90 || rotateDeg === 270) {
      canvas.width = dh;
      canvas.height = dw;
      ctx.save();
      ctx.translate(canvas.width / 2, canvas.height / 2);
      ctx.rotate((rotateDeg * Math.PI) / 180);
      ctx.drawImage(videoEl, sx, sy, sw, sh, -dw / 2, -dh / 2, dw, dh);
      ctx.restore();
    } else {
      canvas.width = dw;
      canvas.height = dh;
      ctx.drawImage(videoEl, sx, sy, sw, sh, 0, 0, dw, dh);
    }
    return ctx.getImageData(0, 0, canvas.width, canvas.height);
  }

  // --- Camera Controls ---
  async function applyCameraConstraints(track, zoomLevel) {
    try {
      const caps = track.getCapabilities ? track.getCapabilities() : {};
      const advanced = [];
      if (caps.focusMode && caps.focusMode.includes('continuous')) {
        advanced.push({ focusMode: 'continuous' });
      }
      if (caps.zoom && typeof zoomLevel === 'number') {
        const clamped = Math.max(caps.zoom.min, Math.min(caps.zoom.max, zoomLevel));
        advanced.push({ zoom: clamped });
      }
      if (advanced.length > 0 && track.applyConstraints) {
        await track.applyConstraints({ advanced });
        return true;
      }
    } catch (_) {}
    return false;
  }

  function reportStatus(state, message) {
    if (state.stopped || !state.onStatus || state.lastStatus === message) return;
    state.lastStatus = message;
    try {
      state.onStatus(message);
    } catch (_) {}
  }

  function emitDetection(state, rawValue, sourceLabel) {
    const code = (rawValue || '').trim();
    if (!code || state.stopped || state.paused) return false;
    const now = performance.now();
    if (state.lastCode === code && now - state.lastEmitAt < 1200) return false;
    state.lastCode = code;
    state.lastEmitAt = now;
    state.startedAt = now;
    playBeep();
    reportStatus(state, sourceLabel ? `${sourceLabel}: ${code}` : `Found: ${code}`);
    try {
      state.onDetect(code);
    } catch (_) {}
    return true;
  }

  // --- Scan Helpers ---
  async function tryDecodeWithZBar(canvas, ctx, videoEl, pass) {
    const mod = zbarModule;
    if (!mod || !mod.scanImageData) return null;

    let imgData;
    if (pass === 0) {
      // Full central frame — fast & catches most codes
      imgData = drawCrop(videoEl, canvas, ctx, 0.05, 0.12, 0.9, 0.76, 860, 0);
    } else if (pass === 1) {
      // Tight contrast-boosted horizontal strip for glossy/dim EAN-13
      imgData = drawCrop(videoEl, canvas, ctx, 0.04, 0.25, 0.92, 0.5, 960, 0);
      if (imgData) enhanceContrast(imgData);
    } else {
      // Rotated pass for vertical / sideways product bottles
      imgData = drawCrop(videoEl, canvas, ctx, 0.18, 0.05, 0.64, 0.9, 820, 90);
      if (imgData) enhanceContrast(imgData);
    }

    if (!imgData) return null;
    const symbols = await mod.scanImageData(imgData);
    if (symbols && symbols.length > 0) {
      for (const s of symbols) {
        const val = s.decode ? s.decode() : '';
        if (val && val.trim().length >= 4) return val.trim();
      }
    }
    return null;
  }

  function tryDecodeWithZXing(state) {
    if (!state.zxingReader || !state.zxingLib) return null;
    const ZXing = state.zxingLib;
    const imgData = drawCrop(
      state.videoEl,
      state.canvas,
      state.ctx,
      0.06,
      0.24,
      0.88,
      0.52,
      760,
      0
    );
    if (!imgData) return null;
    enhanceContrast(imgData);
    state.ctx.putImageData(imgData, 0, 0);
    try {
      const lum = new ZXing.HTMLCanvasElementLuminanceSource(state.canvas);
      const bin = new ZXing.BinaryBitmap(new ZXing.HybridBinarizer(lum));
      const res = state.zxingReader.decode(bin);
      if (res && res.getText) return res.getText().trim();
    } catch (_) {
    } finally {
      try {
        state.zxingReader.reset();
      } catch (_) {}
    }
    return null;
  }

  async function runDigitsOcr(state, force) {
    if (state.ocrBusy || state.stopped || state.paused) return null;
    if (!state.videoEl || state.videoEl.videoWidth === 0) return null;
    state.ocrBusy = true;
    try {
      if (force) reportStatus(state, 'Reading printed code digits...');
      const worker = await getOcrWorker();
      if (!worker || state.stopped) return null;

      // Focus on the center-lower band where digits sit underneath barcode bars
      const imgData = drawCrop(
        state.videoEl,
        state.ocrCanvas,
        state.ocrCtx,
        0.08,
        0.28,
        0.84,
        0.52,
        760,
        0
      );
      if (!imgData) return null;
      binarizeForOcr(imgData);
      state.ocrCtx.putImageData(imgData, 0, 0);

      const ret = await worker.recognize(state.ocrCanvas);
      const text = ret && ret.data ? ret.data.text : '';
      const validCode = extractBarcodeDigitsFromText(text);
      if (validCode) {
        emitDetection(state, validCode, 'Code OCR');
        return validCode;
      }
      return null;
    } catch (_) {
      return null;
    } finally {
      state.ocrBusy = false;
    }
  }

  function startDetectionLoop(state) {
    state.canvas = document.createElement('canvas');
    state.ctx = state.canvas.getContext('2d', { willReadFrequently: true });
    state.ocrCanvas = document.createElement('canvas');
    state.ocrCtx = state.ocrCanvas.getContext('2d', { willReadFrequently: true });

    let lastTick = 0;
    let frameCount = 0;
    let lastOcrAt = 0;

    async function tick(now) {
      if (state.stopped) return;
      state.rafId = requestAnimationFrame(tick);

      if (
        state.paused ||
        state.detecting ||
        !state.videoEl ||
        state.videoEl.readyState < 2 ||
        state.videoEl.videoWidth === 0
      ) {
        return;
      }

      // Ultra-tight 45ms loop when running native/ZBar WASM (~22 checks/sec)
      const interval = state.nativeDetector || zbarModule ? 45 : 100;
      if (now - lastTick < interval) return;
      lastTick = now;
      frameCount++;

      state.detecting = true;
      try {
        // 1. Native hardware-accelerated BarcodeDetector (fastest)
        if (state.nativeDetector) {
          const results = await state.nativeDetector.detect(state.videoEl);
          if (results && results.length > 0 && results[0].rawValue) {
            emitDetection(state, results[0].rawValue, 'Scanned');
            return;
          }
        }

        // 2. ZBar WASM (runs every tick if no native detector, or alternating passes with it)
        if (zbarModule && (!state.nativeDetector || frameCount % 2 === 0)) {
          const pass = frameCount % 3;
          const zCode = await tryDecodeWithZBar(
            state.canvas,
            state.ctx,
            state.videoEl,
            pass
          );
          if (zCode) {
            emitDetection(state, zCode, 'ZBar');
            return;
          }
        } else if (!state.nativeDetector && state.zxingReader) {
          // 3. Fixed ZXing fallback
          const xCode = tryDecodeWithZXing(state);
          if (xCode) {
            emitDetection(state, xCode, 'Scanned');
            return;
          }
        }

        // 4. Automatic Printed-Digits OCR fallback if bars haven't locked after 2.4s
        const elapsedSinceLock = now - state.startedAt;
        if (
          elapsedSinceLock > 2400 &&
          !state.ocrBusy &&
          now - lastOcrAt > 2800
        ) {
          lastOcrAt = now;
          reportStatus(state, 'Scanning bars + reading code digits...');
          runDigitsOcr(state, false);
        }
      } catch (_) {
        // Expected when frame has no decodable barcode
      } finally {
        state.detecting = false;
      }
    }

    state.rafId = requestAnimationFrame(tick);
  }

  function createSession(id, videoEl, facingMode, onDetect, onError, onStatus) {
    const state = {
      id,
      videoEl,
      onDetect,
      onError,
      onStatus,
      facingMode: facingMode || 'environment',
      stream: null,
      track: null,
      stopped: false,
      paused: false,
      torch: false,
      zoom: 1.0,
      rafId: null,
      detecting: false,
      ocrBusy: false,
      nativeDetector: null,
      zxingReader: null,
      zxingLib: null,
      canvas: null,
      ctx: null,
      ocrCanvas: null,
      ocrCtx: null,
      lastCode: null,
      lastEmitAt: 0,
      lastStatus: '',
      startedAt: performance.now(),
    };
    sessions.set(id, state);
    return state;
  }

  async function startSession(
    id,
    videoEl,
    facingMode,
    onDetect,
    onError,
    onStatus
  ) {
    stopSession(id);
    const state = createSession(
      id,
      videoEl,
      facingMode,
      onDetect,
      onError,
      onStatus
    );

    if (!navigator.mediaDevices || !navigator.mediaDevices.getUserMedia) {
      onError('Camera API unavailable. Please open the HTTPS mobile link.');
      return;
    }

    // Start warming up ZBar WASM immediately in parallel with camera open!
    const zbarPromise = loadZBar();

    try {
      reportStatus(state, 'Starting camera...');
      const stream = await navigator.mediaDevices.getUserMedia({
        audio: false,
        video: {
          facingMode: { ideal: state.facingMode },
          width: { ideal: 1280, min: 640 },
          height: { ideal: 720, min: 480 },
        },
      });

      if (state.stopped) {
        stream.getTracks().forEach((t) => t.stop());
        return;
      }

      state.stream = stream;
      state.track = stream.getVideoTracks()[0] || null;
      videoEl.srcObject = stream;
      videoEl.setAttribute('playsinline', 'true');
      videoEl.muted = true;
      await videoEl.play();

      if (state.track) {
        applyCameraConstraints(state.track, state.zoom);
      }

      state.nativeDetector = await createNativeDetector();
      state.startedAt = performance.now();
      reportStatus(
        state,
        state.nativeDetector ? 'Turbo Scan Ready' : 'Loading fast scanner...'
      );

      // Start scanning IMMEDIATELY using native detector without waiting for CDN
      startDetectionLoop(state);

      // Attach ZBar WASM as soon as it resolves (and fallback to ZXing if ZBar fails)
      zbarPromise.then(async (mod) => {
        if (state.stopped) return;
        if (mod) {
          reportStatus(state, 'Turbo ZBar + Auto-Digits Ready');
        } else if (!state.nativeDetector) {
          const ZXing = await loadZXing();
          if (!state.stopped && ZXing) {
            state.zxingLib = ZXing;
            state.zxingReader = buildZXingReader(ZXing);
            reportStatus(state, 'Fast Scan Ready');
          }
        }
      });
    } catch (err) {
      if (!state.stopped) {
        const msg =
          err && err.name === 'NotAllowedError'
            ? 'Camera permission denied. Allow camera access in browser settings.'
            : 'Camera unavailable on this device.';
        onError(msg);
      }
    }
  }

  function stopSession(id) {
    const state = sessions.get(id);
    if (!state) return;
    state.stopped = true;
    if (state.rafId !== null) {
      cancelAnimationFrame(state.rafId);
      state.rafId = null;
    }
    if (state.stream) {
      state.stream.getTracks().forEach((t) => t.stop());
      state.stream = null;
    }
    if (state.videoEl) {
      state.videoEl.srcObject = null;
    }
    sessions.delete(id);
  }

  function setPaused(id, paused) {
    const state = sessions.get(id);
    if (!state) return;
    state.paused = !!paused;
    if (!state.paused) {
      state.startedAt = performance.now();
      state.lastCode = null;
    }
  }

  async function toggleTorch(id) {
    const state = sessions.get(id);
    if (!state || !state.track || !state.track.applyConstraints) return false;
    try {
      const caps = state.track.getCapabilities ? state.track.getCapabilities() : {};
      if (!caps.torch) return false;
      state.torch = !state.torch;
      await state.track.applyConstraints({ advanced: [{ torch: state.torch }] });
      return state.torch;
    } catch (_) {
      return false;
    }
  }

  async function setZoom(id, zoomLevel) {
    const state = sessions.get(id);
    if (!state) return;
    const nextZoom = Number(zoomLevel) || 1.0;
    state.zoom = nextZoom;
    let appliedNative = false;
    if (state.track) {
      appliedNative = await applyCameraConstraints(state.track, nextZoom);
    }
    // CSS fallback zoom if hardware zoom isn't exposed on this browser/phone
    if (!appliedNative && state.videoEl) {
      state.videoEl.style.transform = `scale(${nextZoom})`;
      state.videoEl.style.transformOrigin = 'center center';
    }
  }

  async function snapAndRead(id) {
    const state = sessions.get(id);
    if (!state || state.stopped || !state.videoEl) return null;
    reportStatus(state, 'Analyzing bars & printed digits...');

    // 1. Try native detector first
    if (state.nativeDetector) {
      try {
        const res = await state.nativeDetector.detect(state.videoEl);
        if (res && res.length > 0 && res[0].rawValue) {
          emitDetection(state, res[0].rawValue, 'Scanned');
          return res[0].rawValue;
        }
      } catch (_) {}
    }

    // 2. Try ZBar across normal, contrast-boosted, and rotated passes
    if (!zbarModule) await loadZBar();
    if (zbarModule && state.canvas && state.ctx) {
      for (const pass of [0, 1, 2]) {
        try {
          const zCode = await tryDecodeWithZBar(
            state.canvas,
            state.ctx,
            state.videoEl,
            pass
          );
          if (zCode) {
            emitDetection(state, zCode, 'ZBar');
            return zCode;
          }
        } catch (_) {}
      }
    }

    // 3. Fall back to printed-digits OCR directly beneath the bars!
    const ocrCode = await runDigitsOcr(state, true);
    if (ocrCode) return ocrCode;

    reportStatus(state, 'Move closer & tap Read Code');
    return null;
  }

  async function switchCamera(id) {
    const state = sessions.get(id);
    if (!state) return;
    const nextFacing =
      state.facingMode === 'environment' ? 'user' : 'environment';
    await startSession(
      id,
      state.videoEl,
      nextFacing,
      state.onDetect,
      state.onError,
      state.onStatus
    );
  }

  async function triggerRefocus(id) {
    const state = sessions.get(id);
    if (!state || !state.track) return;
    await applyCameraConstraints(state.track, state.zoom);
  }

  // ZBar WASM is loaded lazily on scanner open (startSession) so initial app load stays fast.

  window.KiranBarcodeScanner = {
    start: startSession,
    stop: stopSession,
    setPaused,
    toggleTorch,
    setZoom,
    snapAndRead,
    switchCamera,
    refocus: triggerRefocus,
    isNativeSupported: () => 'BarcodeDetector' in window,
  };
})();
