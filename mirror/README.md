# mirror tooling

Keeps `public/` in step with the live effect.app build.

- `node mirror/update-live.js` — fetch the current site, crawl its asset graph
  (js/css/lutg/wasm/images), mirror `effects.json`, `effects/all-shaders.bin`,
  every effect preview + `-orig` comparison + channel texture, and rewrite
  remote asset hosts to local paths. Writes a patched `index.html` (no
  visitor redirect, no analytics loader, service-worker cleanup inline).
- `node mirror/mirror-cdn-assets.js` — pull start-screen, changelog and `img/`
  files that only live on `cdn.effect.app`, into `/start`, `/changelog`, `/img`.
- `node mirror/check.js` — list index refs missing from `public/`.
- `node mirror/presets.js` — mirror `/api/presets/public` (134 entries) and
  `/api/presets/tags`, download every cover, `-orig` and `-poster` variant into
  `public/shared/`, rewrite both cover URLs to local paths, write
  `public/api-presets-public.json` and `public/api-presets-tags.json`.
- `node mirror/serve.js` — static server on 127.0.0.1:8123 for eyeballing the
  bundle without starting Electron. Answers `/api/presets/public`,
  `/api/presets/tags`, `/api/presets/shared/<id>`, `/api/presets`,
  `/api/favorites`, `/api/users/me` from the local files.

After an update: `update-live.js`, `mirror-cdn-assets.js`, `presets.js`,
`patch-desktop.js`, `check.js`, then load `http://127.0.0.1:8123/` and apply a
preset and an effect.
