// De-brand pass for public/index.html — in-place, structure-preserving.
// The app's auth/profile controllers assert several nodes at boot
// (input-button-file, sign-in-form, code-popup, code-form, conformation-email
// are read through a null-throwing helper), so those stay. Everything else
// that markets, gates, or brands the product comes out. Idempotent.
const fs = require('fs');
const path = require('path');

const file = path.join(__dirname, '..', 'public', 'index.html');
let h = fs.readFileSync(file, 'utf8');
const before = h.length;

function removeBlock(startNeedle) {
  const i = h.indexOf(startNeedle);
  if (i < 0) return false;
  const m = /^<\s*([a-zA-Z0-9-]+)/.exec(h.slice(i));
  if (!m) return false;
  const tag = m[1].toLowerCase();
  let depth = 0;
  const re = new RegExp('<\\s*' + tag + '\\b|</\\s*' + tag + '\\s*>', 'gi');
  re.lastIndex = i;
  let mm;
  while ((mm = re.exec(h))) {
    if (mm[0].charAt(1) === '/') {
      depth--;
      if (depth === 0) {
        const end = h.indexOf('>', mm.index) + 1;
        h = h.slice(0, i) + h.slice(end);
        return true;
      }
    } else {
      const gt = h.indexOf('>', mm.index);
      if (gt < 0) return false;
      if (!/\/\s*>$/.test(h.slice(mm.index, gt + 1))) depth++;
    }
  }
  return false;
}

function removeScriptAround(needle) {
  const i = h.indexOf(needle);
  if (i < 0) return false;
  const s = h.lastIndexOf('<script', i);
  const e = h.indexOf('</script>', i);
  if (s < 0 || e < 0) return false;
  h = h.slice(0, s) + h.slice(e + 9);
  return true;
}

// 1. temporary export-listener diagnostic
removeScriptAround('window.__exportListeners');

// 2. GTM bootstrap script (dataLayer push)
removeScriptAround('window.dataLayer = window.dataLayer || [];');

// 2. sale banner + its countdown script
removeBlock('<aside class="promo-banner');
removeScriptAround('promoBanner:bf-2026');

// 3. promo banner template (8 checkout/watermark variants)
removeBlock('<template data-banner-storage>');

// 4. upgrade modal contents: plan switcher, three pricing cards, plan note
removeBlock('<header class="upgrade-modal__header">');
removeBlock('<div class="pricing-switcher');
removeBlock('<section class="pricing-cards"');
removeBlock('<span class="modal__note pro-only">');
h = h.replace(/<h2 class="upgrade-modal__title">[^<]*<\/h2>/g, '');

// 5. user-menu marketing / legal entries
removeBlock('<a href="https://www.figma.com/community/plugin/');
removeBlock('<button class="user-menu__item user-menu__item--no-icon" role="menuitem" data-action="upgrade">');
removeBlock('<a href="/blog"');
removeBlock('<a href="/desktop"');
removeBlock('<button class="user-menu__item user-menu__item--no-icon user-only" role="menuitem" data-action="log-out">');
removeBlock('<div class="user-menu__footer">');
// second pass: entries hidden in a previous run are removed outright
h = h.replace(/\s*<a data-removed="[^"]+"[\s\S]*?<\/a>/g, '');

// 6. SEO / structured data
h = h.split('\n').filter((l) =>
  !/property="og:/.test(l) &&
  !/name="twitter:/.test(l) &&
  !/rel="canonical"/.test(l)
).join('\n');
h = h.replace(/\s*<script type="application\/ld\+json">[\s\S]*?<\/script>/g, '');
h = h.replace(/\s*<script type="application\/json" data-changelog-updates>[\s\S]*?<\/script>/g, '');

// 7. title / labels / contact
h = h.replace(
  '<title>Online Image & Video Effect Generator – Free | Effect.app</title>',
  '<title>Image &amp; Video Effect Editor</title>'
);
h = h.replace('aria-label="Loading Effect.app"', 'aria-label="Loading editor"');
h = h.replace('EFFECT.APP needs WebGL 2.', 'This editor needs WebGL 2.');
h = h.replace(/alt="effect\.app"/gi, 'alt="Editor"');
h = h.replace(/support@effect\.app/g, 'support@localhost');

// 8. telemetry module tags
h = h.split('\n').filter((l) =>
  !/\/assets\/sentry-CHQsCzY0\.js/.test(l) &&
  !/\/assets\/analytics-C9Bxfzxm\.js/.test(l)
).join('\n');

// 9. copy neutralisation inside the kept containers
const swaps = [
  ['Welcome to Effect.app', 'Sign in'],
  ['Log in or create an account.', 'Local session.'],
  ['No Effect watermark on export', 'No overlay'],
  ['No Effect watermark', 'No overlay'],
  ['No watermarks', 'No overlay'],
  ['No watermark', 'No overlay'],
  ['Upgrade to Pro', 'Pro'],
  ['Upgrade to Animate', 'Animate'],
  ['Upgrade to Studio', 'Studio'],
  ['Pick a plan', 'Plans'],
  ['Commercial license', 'Personal use'],
  ['Manage my subscription', 'Billing'],
  ['Desktop MCP server', 'Local batch tools'],
  ['Desktop app', 'Offline app'],
];
for (const [a, b] of swaps) h = h.split(a).join(b);

// 10. Terms / Privacy consent line
h = h.replace(/<p class="auth-modal__legal">By continuing[\s\S]*?<\/p>\s*/g, '');

// 11. any remaining CDN graphics -> local
h = h.replace(/https:\/\/cdn\.effect\.app\/features\/media\/([^"]+)/g, '/features/media/$1');
h = h.replace(/https:\/\/cdn\.effect\.app\/changelog\/[^"]+/g, '/changelog/dither-v3.jpg');
h = h.replace(/https:\/\/cdn\.effect\.app\/banners\/[^"]+/g, '/img/effectapp-default.jpg');

h = h.replace(/\n{3,}/g, '\n\n');

fs.writeFileSync(file, h);
console.log('index.html:', before, '->', h.length, 'bytes');
for (const s of ['sign-in-modal', 'upgrade-modal', 'profile-modal', 'promo-modal', 'data-banner-storage', 'effect.app', 'cdn.effect.app', 'watermark', 'Commercial license', 'sentry-', 'analytics-']) {
  const n = (h.match(new RegExp(s.replace(/[.*+?^${}()|[\]\\]/g, '\\$&'), 'gi')) || []).length;
  console.log('  remaining', s + ':', n);
}
