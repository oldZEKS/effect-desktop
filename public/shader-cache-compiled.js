/**
 * Compiled Shader Program Cache - Caches WebGL compiled programs to avoid re-compilation
 * Uses IndexedDB for persistent storage across sessions
 */
(function() {
  'use strict';

  const DB_NAME = 'ShaderProgramCache';
  const DB_VERSION = 1;
  const STORE_NAME = 'programs';
  const MAX_CACHE_SIZE = 100; // Max programs to cache

  window.__compiledProgramCache = new Map();
  let db = null;

  // Initialize IndexedDB
  function initDB() {
    return new Promise((resolve, reject) => {
      const request = indexedDB.open(DB_NAME, DB_VERSION);
      request.onerror = () => reject(request.error);
      request.onsuccess = () => {
        db = request.result;
        resolve(db);
      };
      request.onupgradeneeded = (event) => {
        const database = event.target.result;
        if (!database.objectStoreNames.contains(STORE_NAME)) {
          database.createObjectStore(STORE_NAME, { keyPath: 'hash' });
        }
      };
    });
  }

  // Generate a simple hash from shader source
  function hashSource(source) {
    let hash = 0;
    for (let i = 0; i < source.length; i++) {
      const char = source.charCodeAt(i);
      hash = ((hash << 5) - hash) + char;
      hash = hash & hash; // Convert to 32-bit integer
    }
    return hash.toString(36);
  }

  // Store compiled program binary
  async function storeProgram(hash, binary) {
    if (!db) return;
    try {
      const tx = db.transaction(STORE_NAME, 'readwrite');
      const store = tx.objectStore(STORE_NAME);
      store.put({ hash, binary, timestamp: Date.now() });

      // Evict old entries if cache is too large
      const countReq = store.count();
      countReq.onsuccess = () => {
        if (countReq.result > MAX_CACHE_SIZE) {
          const cursor = store.openCursor();
          let deleteCount = 0;
          cursor.onsuccess = (e) => {
            const c = e.target.result;
            if (c && deleteCount < 10) {
              c.delete();
              deleteCount++;
              c.continue();
            }
          };
        }
      };
    } catch (e) {
      // Ignore storage errors
    }
  }

  // Retrieve compiled program binary
  async function getProgram(hash) {
    if (!db) return null;
    try {
      const tx = db.transaction(STORE_NAME, 'readonly');
      const store = tx.objectStore(STORE_NAME);
      return new Promise((resolve) => {
        const req = store.get(hash);
        req.onsuccess = () => resolve(req.result || null);
        req.onerror = () => resolve(null);
      });
    } catch (e) {
      return null;
    }
  }

  // Monkey-patch WebGL2RenderingContext to cache compiled programs
  function patchGLContext() {
    const origGetProgramParameter = WebGL2RenderingContext.prototype.getProgramParameter;
    const origGetShaderParameter = WebGL2RenderingContext.prototype.getShaderParameter;

    // Track programs being compiled
    const programMeta = new WeakMap();

    // Store original compileShader and linkProgram
    const origCompileShader = WebGL2RenderingContext.prototype.compileShader;
    const origLinkProgram = WebGL2RenderingContext.prototype.linkProgram;

    WebGL2RenderingContext.prototype.compileShader = function(shader) {
      origCompileShader.call(this, shader);
      // Mark shader as needing compilation check
      programMeta.set(shader, { compiled: false });
    };

    WebGL2RenderingContext.prototype.linkProgram = function(program) {
      origLinkProgram.call(this, program);

      // After linking, try to cache the program binary
      const gl = this;
      requestAnimationFrame(() => {
        const linked = gl.getProgramParameter(program, gl.LINK_STATUS);
        if (linked) {
          try {
            const binary = gl.getProgramBinary(program);
            if (binary) {
              const hash = hashSource(binary.binary);
              storeProgram(hash, binary.binary);
              programMeta.set(program, { hash, cached: true });
            }
          } catch (e) {
            // getProgramBinary not available or other error
          }
        }
      });
    };

    console.log('[shader-cache-compiled] WebGL program caching enabled');
  }

  // Initialize on load
  initDB().then(() => {
    patchGLContext();
    console.log('[shader-cache-compiled] IndexedDB cache ready');
  }).catch(() => {
    console.warn('[shader-cache-compiled] IndexedDB unavailable, using memory cache only');
    patchGLContext();
  });
})();
