(function () {
  'use strict';

  const STORAGE_KEY = 'effect_autosave_v1';
  const API_URL = '/api/autosave';
  const MAX_HISTORY = 10;
  const SESSION_GAP_MS = 10 * 60 * 1000;
  const SESSION_ID = Date.now().toString(36) + '-' + Math.random().toString(36).slice(2, 7);

  let isRestoring = false;
  let debounceTimer = null;
  let lastSavedFingerprint = null;
  let storeCache = { current: null, history: [] };
  let recentBtn = null;
  let popoverEl = null;

  function parseGraph(snapshot) {
    try {
      const obj = typeof snapshot === 'string' ? JSON.parse(snapshot) : snapshot;
      if (Array.isArray(obj)) return obj;
      if (obj && Array.isArray(obj.graph)) return obj.graph;
    } catch {}
    return [];
  }

  function fingerprint(snapshot) {
    try {
      return typeof snapshot === 'string' ? snapshot : JSON.stringify(snapshot);
    } catch {
      return '';
    }
  }

  function makeLabel(graph) {
    const active = graph.filter(n => n && n.isOn !== false).map(n => n.id);
    const list = active.length ? active : graph.map(n => n && n.id).filter(Boolean);
    if (!list.length) return 'Empty stack';
    const head = list.slice(0, 3).join(' + ');
    return list.length > 3 ? head + ' +' + (list.length - 3) : head;
  }

  function readLocalStore() {
    try {
      const raw = localStorage.getItem(STORAGE_KEY);
      if (raw) {
        const parsed = JSON.parse(raw);
        if (parsed && typeof parsed === 'object') {
          return {
            current: parsed.current || null,
            history: Array.isArray(parsed.history) ? parsed.history : [],
          };
        }
      }
    } catch {}
    return { current: null, history: [] };
  }

  async function loadStore() {
    const local = readLocalStore();
    try {
      const res = await fetch(API_URL, { cache: 'no-store' });
      if (res.ok) {
        const remote = await res.json();
        if (remote && typeof remote === 'object' && ('current' in remote || 'history' in remote)) {
          const rTs = remote.current?.updatedAt || remote.history?.[0]?.updatedAt || 0;
          const lTs = local.current?.updatedAt || local.history?.[0]?.updatedAt || 0;
          const chosen = rTs >= lTs ? remote : local;
          storeCache = {
            current: chosen.current || null,
            history: Array.isArray(chosen.history) ? chosen.history.slice(0, MAX_HISTORY) : [],
          };
          return storeCache;
        }
      }
    } catch {}
    storeCache = local;
    return storeCache;
  }

  function persistStore(store, useBeacon) {
    storeCache = store;
    const payload = JSON.stringify(store);
    try {
      localStorage.setItem(STORAGE_KEY, payload);
    } catch {}
    try {
      if (useBeacon && navigator.sendBeacon) {
        navigator.sendBeacon(API_URL, new Blob([payload], { type: 'application/json' }));
      } else {
        fetch(API_URL, {
          method: 'POST',
          headers: { 'Content-Type': 'application/json' },
          body: payload,
          keepalive: true,
        }).catch(() => {});
      }
    } catch {}
  }

  function saveSnapshot(snapshot, useBeacon) {
    if (isRestoring || snapshot == null) return;
    const fp = fingerprint(snapshot);
    if (!fp || fp === lastSavedFingerprint) return;
    lastSavedFingerprint = fp;

    const graph = parseGraph(snapshot);
    const now = Date.now();
    const store = {
      current: graph.length > 0 ? { updatedAt: now, snapshot } : null,
      history: Array.isArray(storeCache.history) ? [...storeCache.history] : [],
    };

    if (graph.length > 0) {
      const top = store.history[0];
      const entry = {
        id: SESSION_ID,
        updatedAt: now,
        label: makeLabel(graph),
        effectCount: graph.length,
        snapshot,
      };
      if (top && top.id === SESSION_ID && (now - top.updatedAt) < SESSION_GAP_MS) {
        store.history[0] = entry;
      } else if (!top || fingerprint(top.snapshot) !== fp) {
        store.history.unshift(entry);
        if (store.history.length > MAX_HISTORY) {
          store.history = store.history.slice(0, MAX_HISTORY);
        }
      }
    }

    persistStore(store, !!useBeacon);
    renderPopoverIfOpen();
  }

  function scheduleSave(snapshot) {
    if (isRestoring) return;
    clearTimeout(debounceTimer);
    debounceTimer = setTimeout(() => saveSnapshot(snapshot, false), 500);
  }

  function restoreSnapshot(bridge, snapshot) {
    isRestoring = true;
    try {
      bridge.restore(snapshot);
      lastSavedFingerprint = fingerprint(snapshot);
    } finally {
      setTimeout(() => { isRestoring = false; }, 350);
    }
  }

  function showToast(bridge) {
    const existing = document.getElementById('autosave-restore-toast');
    if (existing) existing.remove();

    const toast = document.createElement('div');
    toast.id = 'autosave-restore-toast';
    toast.style.cssText = [
      'position:fixed',
      'left:16px',
      'bottom:16px',
      'z-index:9999',
      'display:flex',
      'align-items:center',
      'gap:10px',
      'padding:8px 12px',
      'border-radius:8px',
      'background:rgba(24,24,27,0.92)',
      'border:1px solid rgba(255,255,255,0.12)',
      'color:#f4f4f5',
      'font-size:12px',
      'font-family:inherit',
      'box-shadow:0 8px 24px rgba(0,0,0,0.45)',
      'backdrop-filter:blur(8px)',
    ].join(';');

    const msg = document.createElement('span');
    msg.textContent = 'Restored last session';

    const clearBtn = document.createElement('button');
    clearBtn.type = 'button';
    clearBtn.textContent = 'Clear';
    clearBtn.style.cssText = [
      'background:rgba(255,255,255,0.1)',
      'color:#fff',
      'border:none',
      'border-radius:5px',
      'padding:3px 8px',
      'font-size:11px',
      'cursor:pointer',
    ].join(';');
    clearBtn.addEventListener('click', () => {
      restoreSnapshot(bridge, JSON.stringify({ graph: [], ui: [] }));
      const next = { current: null, history: storeCache.history || [] };
      persistStore(next, false);
      toast.remove();
    });

    toast.appendChild(msg);
    toast.appendChild(clearBtn);
    document.body.appendChild(toast);

    setTimeout(() => {
      if (toast.isConnected) toast.remove();
    }, 4500);
  }

  function formatTime(ts) {
    try {
      const d = new Date(ts);
      return d.toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' }) +
        ' · ' + d.toLocaleDateString([], { month: 'short', day: 'numeric' });
    } catch {
      return '';
    }
  }

  function renderPopoverContent(bridge) {
    if (!popoverEl) return;
    popoverEl.innerHTML = '';

    const hdr = document.createElement('div');
    hdr.style.cssText = 'display:flex;justify-content:space-between;align-items:center;padding:8px 10px;border-bottom:1px solid rgba(255,255,255,0.08);font-size:11px;font-weight:600;letter-spacing:0.04em;color:#a1a1aa;text-transform:uppercase;';
    const title = document.createElement('span');
    title.textContent = 'Recent Unsaved Edits';
    hdr.appendChild(title);

    const list = storeCache.history || [];
    if (list.length > 0) {
      const clr = document.createElement('button');
      clr.type = 'button';
      clr.textContent = 'Clear all';
      clr.style.cssText = 'background:none;border:none;color:#a1a1aa;font-size:11px;cursor:pointer;padding:2px 4px;';
      clr.addEventListener('click', (e) => {
        e.stopPropagation();
        persistStore({ current: null, history: [] }, false);
        renderPopoverContent(bridge);
      });
      hdr.appendChild(clr);
    }
    popoverEl.appendChild(hdr);

    if (!list.length) {
      const empty = document.createElement('div');
      empty.textContent = 'No cached edits yet';
      empty.style.cssText = 'padding:14px 12px;font-size:12px;color:#71717a;text-align:center;';
      popoverEl.appendChild(empty);
      return;
    }

    list.forEach((entry) => {
      const row = document.createElement('button');
      row.type = 'button';
      row.style.cssText = 'width:100%;text-align:left;background:transparent;border:none;border-bottom:1px solid rgba(255,255,255,0.05);padding:8px 10px;cursor:pointer;display:flex;flex-direction:column;gap:2px;color:#f4f4f5;';
      row.addEventListener('mouseenter', () => { row.style.background = 'rgba(255,255,255,0.07)'; });
      row.addEventListener('mouseleave', () => { row.style.background = 'transparent'; });

      const topLine = document.createElement('div');
      topLine.style.cssText = 'font-size:12px;font-weight:500;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;';
      topLine.textContent = entry.label || 'Effect stack';

      const subLine = document.createElement('div');
      subLine.style.cssText = 'font-size:11px;color:#a1a1aa;';
      subLine.textContent = `${entry.effectCount} layer${entry.effectCount === 1 ? '' : 's'} · ${formatTime(entry.updatedAt)}`;

      row.appendChild(topLine);
      row.appendChild(subLine);
      row.addEventListener('click', () => {
        restoreSnapshot(bridge, entry.snapshot);
        saveSnapshot(entry.snapshot, false);
        popoverEl.style.display = 'none';
      });
      popoverEl.appendChild(row);
    });
  }

  function renderPopoverIfOpen() {
    if (popoverEl && popoverEl.style.display === 'block' && window.__effectAutosaveBridge) {
      renderPopoverContent(window.__effectAutosaveBridge);
    }
  }

  function mountRecentUI(bridge) {
    const headerRight = document.querySelector('.app-header__right');
    if (!headerRight || document.getElementById('autosave-recent-btn')) return;

    recentBtn = document.createElement('button');
    recentBtn.id = 'autosave-recent-btn';
    recentBtn.type = 'button';
    recentBtn.className = 'button button_size_small button_variant_neutral';
    recentBtn.textContent = 'RECENT';
    recentBtn.title = 'Restore recent unsaved edits';

    popoverEl = document.createElement('div');
    popoverEl.id = 'autosave-recent-popover';
    popoverEl.style.cssText = [
      'display:none',
      'position:fixed',
      'top:52px',
      'right:16px',
      'width:280px',
      'max-height:360px',
      'overflow-y:auto',
      'z-index:10000',
      'background:#18181b',
      'border:1px solid rgba(255,255,255,0.12)',
      'border-radius:10px',
      'box-shadow:0 14px 36px rgba(0,0,0,0.55)',
    ].join(';');

    recentBtn.addEventListener('click', (e) => {
      e.stopPropagation();
      const open = popoverEl.style.display === 'block';
      if (open) {
        popoverEl.style.display = 'none';
      } else {
        renderPopoverContent(bridge);
        const rect = recentBtn.getBoundingClientRect();
        popoverEl.style.top = (rect.bottom + 8) + 'px';
        popoverEl.style.right = Math.max(12, window.innerWidth - rect.right) + 'px';
        popoverEl.style.display = 'block';
      }
    });

    document.addEventListener('click', (e) => {
      if (popoverEl && popoverEl.style.display === 'block' && !popoverEl.contains(e.target) && e.target !== recentBtn) {
        popoverEl.style.display = 'none';
      }
    });

    const loadMediaBtn = headerRight.querySelector('[data-action="load-media"]');
    if (loadMediaBtn) {
      headerRight.insertBefore(recentBtn, loadMediaBtn);
    } else {
      headerRight.prepend(recentBtn);
    }
    document.body.appendChild(popoverEl);
  }

  async function init() {
    let bridge = window.__effectAutosaveBridge;
    for (let i = 0; i < 60 && !bridge; i++) {
      await new Promise(r => setTimeout(r, 100));
      bridge = window.__effectAutosaveBridge;
    }
    if (!bridge) return;

    try {
      if (bridge.ready && typeof bridge.ready.then === 'function') {
        await bridge.ready;
      }
    } catch {}

    mountRecentUI(bridge);
    const store = await loadStore();

    const params = new URLSearchParams(window.location.search);
    if (!params.has('preset') && store.current && store.current.snapshot) {
      const g = parseGraph(store.current.snapshot);
      if (g.length > 0) {
        restoreSnapshot(bridge, store.current.snapshot);
        showToast(bridge);
      }
    }

    bridge.onChange((snapshot) => {
      scheduleSave(snapshot);
    });

    const flush = () => {
      try {
        clearTimeout(debounceTimer);
        const snap = bridge.serialize();
        if (snap != null) saveSnapshot(snap, true);
      } catch {}
    };
    window.addEventListener('pagehide', flush);
    window.addEventListener('beforeunload', flush);
  }

  if (document.readyState === 'loading') {
    document.addEventListener('DOMContentLoaded', init);
  } else {
    init();
  }
})();
