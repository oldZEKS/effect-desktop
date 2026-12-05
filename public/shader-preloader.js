/**
 * Shader Preloader - Decrypts all shaders at startup for instant effect switching
 * Intercepts fetch() to serve pre-decrypted shaders from cache
 */
(function() {
  'use strict';

  const CACHE_KEY = 'shader_cache_v2';
  const DECRYPT_TIMEOUT = 5000; // 5s timeout for decryption

  // Global shader cache: Map<category/filename, decryptedSource>
  window.__shaderCache = new Map();
  window.__shaderCacheReady = false;
  window.__shaderCachePromise = null;

  // Original fetch reference
  const originalFetch = window.fetch;

  // AES-GCM decryption functions (extracted from the app's bundled code)
  let cryptoKey = null;

  async function deriveKey(effectsJsonText) {
    if (cryptoKey) return cryptoKey;
    const bytes = new TextEncoder().encode(effectsJsonText);
    const hash = await crypto.subtle.digest('SHA-256', bytes);
    cryptoKey = await crypto.subtle.importKey(
      'raw', hash, { name: 'AES-GCM' }, false, ['decrypt']
    );
    return cryptoKey;
  }

  async function decryptShader(base64String) {
    let encrypted;
    try {
      encrypted = Uint8Array.from(atob(base64String), c => c.charCodeAt(0));
    } catch {
      return base64String; // Not base64 -> return as-is
    }

    // Minimum size check: IV(12) + Salt(16) + tag(16) + at least 1 byte = 45 bytes
    if (encrypted.length < 45) return base64String;
    if (!cryptoKey) throw new Error('[shader-preloader] Key not initialized');

    try {
      const iv = encrypted.slice(0, 12);
      const salt = encrypted.slice(12, 28);
      const ciphertext = encrypted.slice(28);

      const data = new Uint8Array(ciphertext.length + salt.length);
      data.set(ciphertext);
      data.set(salt, ciphertext.length);

      const decrypted = await crypto.subtle.decrypt(
        { name: 'AES-GCM', iv: iv, tagLength: 128 },
        cryptoKey,
        data
      );
      return new TextDecoder().decode(decrypted);
    } catch {
      throw new Error('[shader-preloader] Failed to decrypt shader');
    }
  }

  // Batch decrypt with concurrency control
  async function batchDecrypt(encryptedMap, maxConcurrent = 8) {
    const entries = Object.entries(encryptedMap);
    const results = new Map();
    let index = 0;

    async function worker() {
      while (index < entries.length) {
        const i = index++;
        const [key, encrypted] = entries[i];
        try {
          const decrypted = await decryptShader(encrypted);
          results.set(key, decrypted);
        } catch (e) {
          console.warn(`[shader-preloader] Failed to decrypt ${key}:`, e.message);
        }
      }
    }

    const workers = Array.from({ length: Math.min(maxConcurrent, entries.length) }, () => worker());
    await Promise.all(workers);
    return results;
  }

  // Main preloader
  async function preloadShaders() {
    try {
      // Step 1: Fetch effects.json to derive the AES key
      const effectsResp = await originalFetch('/effects.json');
      const effectsText = await effectsResp.text();
      await deriveKey(effectsText);

      // Step 2: Fetch the monolithic shader blob
      const allShadersResp = await originalFetch('/all-shaders.json');
      const allShaders = await allShadersResp.json();

      console.log(`[shader-preloader] Decrypting ${Object.keys(allShaders).length} shaders...`);
      const startTime = performance.now();

      // Step 3: Decrypt all shaders in parallel
      const decrypted = await batchDecrypt(allShaders, 12);

      // Step 4: Store in global cache
      decrypted.forEach((source, key) => {
        window.__shaderCache.set(key, source);
      });

      const elapsed = (performance.now() - startTime).toFixed(0);
      console.log(`[shader-preloader] Decrypted ${decrypted.size} shaders in ${elapsed}ms`);
      window.__shaderCacheReady = true;
      window.dispatchEvent(new CustomEvent('shader-cache-ready', { detail: { count: decrypted.size } }));

      return decrypted;
    } catch (err) {
      console.error('[shader-preloader] Failed:', err);
      // Don't block the app - it will fall back to on-demand loading
      window.__shaderCacheReady = true;
    }
  }

  // Intercept fetch to serve pre-decrypted shaders
  window.fetch = function(input, init) {
    const url = typeof input === 'string' ? input : input.url;

    // Match: /effects/{category}/{filename}.glsl
    const match = url.match(/\/effects\/([^/]+)\/([^/]+)\.glsl/);
    if (match && window.__shaderCacheReady) {
      const cacheKey = `${match[1]}/${match[2]}`;
      const cached = window.__shaderCache.get(cacheKey);
      if (cached !== undefined) {
        // Return a synthetic Response with the pre-decrypted shader
        return Promise.resolve(new Response(cached, {
          status: 200,
          headers: { 'Content-Type': 'text/plain' }
        }));
      }
    }

    return originalFetch.apply(this, arguments);
  };

  // Start preloading immediately
  window.__shaderCachePromise = preloadShaders();
})();
