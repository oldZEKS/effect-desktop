# De-brand pass — state of the local mirror

`tooooools-desktop/public` is the offline mirror of effect.app. This file lists
every place the build signalled the product, and whether it is still there.
Paths are relative to the project root. Minified bundles are one or two lines,
so `char` offsets are given instead of line numbers.

Reproduce the whole state after a crawl:

```powershell
node mirror/update-live.js      # crawl live into public/
node mirror/presets.js          # 134 community presets + covers + tags
node mirror/patch-desktop.js    # seams + de-brand + watermark blank
```

`patch-desktop.js` is idempotent and pulls in `debrand.js` (index.html copy and
markup), `blank-watermark.js` (watermark bitmap), the analytics/webVitals stubs,
and the three JS seams (plan, auth, export gate).

---

## Removed

| What | Was | Now |
|---|---|---|
| Sign-in entry copy | `Welcome to Effect.app`, `Log in or create an account.` | `Sign in`, `Local session.` |
| Terms/Privacy consent line | `By continuing you agree to our Terms & Privacy Policy` | gone |
| Upgrade modal body | plan switcher + Pro/Animate/Studio cards, $10/$18/$25, `data-action="checkout"` CTAs, plan footnotes | emptied; container kept (boot asserts the modal id) |
| Promo banners | `<template data-banner-storage>` with 8 variants, watermark copy, checkout CTAs, Jan/CN/IN offers | gone; banner host renders nothing |
| Sale banner | `<aside class="promo-banner">` + countdown script | gone |
| User menu marketing | Chrome Web Store, Features, Blog, Desktop app, Pricing, Log out, Privacy/Terms/Instagram footer | gone |
| SEO / structured data | `og:*`, `twitter:*`, `rel=canonical`, JSON-LD `WebApplication`, changelog JSON | gone |
| Title | `Online Image & Video Effect Generator – Free \| Effect.app` | `Image & Video Effect Editor` |
| Boot splash label | `Loading Effect.app` | `Loading editor` |
| WebGL fallback copy | `EFFECT.APP needs WebGL 2.` | `This editor needs WebGL 2.` |
| Contact address | `support@effect.app` | `support@localhost` |
| CDN images | `cdn.effect.app/features|changelog|banners/*` | local `/features`, `/changelog`, `/img` |
| GTM bootstrap | inline `dataLayer.push({app_surface})` | gone |
| GTM event module | `analytics-C9Bxfzxm.js` pushing every `data-analytics` click | 31-byte no-op, same export |
| Web-vitals collector | `webVitals-BxUx99Bv.js` | 43-byte no-op, same export |
| Sentry | DSN `...@o4510166499852288.ingest.de.sentry.io/4510166543695952` | DSN `''`, SDK stays inert |
| Watermark bitmap | `wm-bytes-Bkhn8YwV.js`, base64 PNG of the logo (923×60) | transparent PNG of the same size, same `Uint8Array` export |
| Export filename | `...-effectapp.png`, `effectapp.mp4`, `effectapp.jpg` | `...-export.png`, `export.mp4`, `export.jpg` |
| Auth mock user | `admin@effect.app` | `local@localhost` (plan `ultra`) |
| Presets feed brand | `"username": "EFFECT.APP"` ×35 in `api-presets-public.json` | `"username": "Local"` |

## Moved out of the served tree

16 unreferenced chunks from the previous build (`index-D5UXCI-M.js`,
`Auth-DhsZGKGK.js`, `planLimits-BwA1s54Q.js`, `core-CHfEPDlZ.js`,
`sentry-BObTnwgY.js`, `Dock-sg3FlssI.js`, `SurveyPanel-Cu0PvGF7.js`, old
`wm-bytes-Bduyo8zJ.js`, old `worker`, `ffmpeg-wasm`, `McpJobRunner`,
`BatchExporter`, `tooltip`, `prices`, `export-gated-D7H3qJwO.js`,
`index-M82kL-yb.css`, `web-vitals.attribution`) → `attic-assets/`.
`mirror/orphans.js` recomputes the set from `index.html` if a crawl brings new
ones in. These held the original free-tier logic and a second copy of the
watermark; they are not imported by the live graph.

## Presets

Community presets are part of the build now. `mirror/presets.js` mirrors
`/api/presets/public` (134 entries: name, snapshot graph, tags, cover) and
`/api/presets/tags` (Print & Paper 15, Drawing & Painting 11, Y2K 11, Film & Tv
6). Every cover is local:

- 133 `<share_id>.jpg|mp4` covers → `public/shared/`
- 102 `<share_id>-orig.<ext>` originals (image covers with `has_cover_orig`)
- 28 `<share_id>-poster.jpg` stills (video covers)

`cover_url` and `shared_cover_url` are rewritten to `/shared/...`; usernames
`EFFECT.APP` → `Local`. `public/api-presets-public.json` is 387 KB, served by the
dev server and by `src-tauri/src/lib.rs` (`/api/presets/public`,
`/api/presets/tags`, `/api/presets/shared/<id>`).

The effect catalog was already complete (`effects.json` is byte-identical to
live, 24,227 bytes; 92 cards, 77 active across Adjust/Color/Film/Retro/Glitch/
Print/Blur/Distort/Overlay). The missing cards on screen were presets: the local
feed held 41 of 134, so everything after `Static grain` in the live order
(`Thin paper print`, `Receipt`, `Torn photo`, `Spray paint`, `Paste`, `Scribble`,
`Y2K Ghost Glow`, `Teleshopping`, `Acid gradient`) never appeared.

## Kept on purpose

- **Auth/profile modal shells** (`#sign-in-modal`, `#code-modal`,
  `#reset-password-modal`, `#profile-modal`) — the desktop boot path builds the
  auth controller from `sign-in-form`, `code-popup`, `code-form`,
  `conformation-email` through a helper that throws on a missing node
  (`nullCheck-*.js`). Removing them kills the app at startup. Copy is
  neutralised; no entry point is left that opens them.
- **`runtime-Dasiih70.js`** desktop pro gate — hidden because `data-plan="ultra"`;
  the strings (`desktop-pro-gate__card`, `Upgrade to Pro`, `showGateModal`)
  stay in the chunk.
- **`Auth-CiA_Fds0.js`** — still carries export-gate copy and
  `sendExportGateEvent` / `plan_unverified` strings; the logic that calls them
  only runs when the plan check fails, which it cannot now.
- **Logo files** — `img/effect-app-logo.svg`, `effect-app-logo-s.svg`,
  `effectapp-default.jpg`, `pro-offer-red.jpg`, `effect-og.jpg`, favicons and
  the PWA icons. The mark itself is still the Effect glyph.
- **`manifest.json`** — `"name": "Effect.app Offline"`, `"short_name": "Effect"`.
- **PWA/theme keys** — `localStorage["effect_theme"]`, `EffectTheme/` UA token.

## Still to change

1. **Logo + icons** — replace the Effect glyph set (`public/img/`, `favicon*`,
   `icon-*.png`, `apple-touch-icon.png`) and the two `-s.svg` used inside the
   auth modal and the rail.
2. **`manifest.json`** name/short_name, plus `about`/`title` in the shells.
3. **Desktop shells** — `src-tauri/tauri.conf.json` (`productName`
   `effect-desktop`, `identifier` `com.effect.desktop`, window title `Effect`),
   `src-tauri/src/lib.rs` (appdata dir `com.effect.desktop`, mock
   `/api/users/me` → `plan:'ultra'`), `src-cpp/main.cpp` (window title
   `Tooooools`, virtual host `www.tooooools.app`, navigation target).
4. **Profile modal copy** — `Subscription` tab, `Payment method & invoices`,
   `Delete account`, `Danger zone`. Kept as nodes; text still live.
5. **JS string tables** in `index-BYavwHzb.js`, `Auth-CiA_Fds0.js`,
   `runtime-Dasiih70.js` still contain the gate/watermark sentences
   (`plan_unverified`, `Your session has expired...`, `watermarkNode`). Dead
   paths, but a grep will find them.

## Verify

```powershell
Select-String -Path public\index.html -Pattern 'sign-in|upgrade|pricing|promo|watermark|effect\.app|checkout|subscription|sentry|dataLayer'
```

Expected after the pass: only `#sign-in-modal` (one id), `#upgrade-modal`
(container), `#profile-modal` class names, `#promo-modal` (empty host), and the
`Subscription` label inside the profile modal. No `effect.app`, no
`cdn.effect.app`, no `watermark`, no telemetry tags.

Runtime check at `http://127.0.0.1:8123/`: 83 effect cards, canvas up, body
`data-auth="user" data-plan="ultra"`, no modal on export, exported file named
`*-export.png`, zero JS errors (only `/api/*` 404s, which the Tauri shell mocks).
