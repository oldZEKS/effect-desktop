const fs = require('fs');
const path = require('path');
const https = require('https');

const TARGET_HOST = 'effect.app';
const BASE_URL = `https://${TARGET_HOST}`;
const PUBLIC_DIR = 'C:\\Users\\ZEKSTK\\.gemini\\antigravity\\scratch\\tooooools-desktop\\public';

const CORE_ASSETS = [
  '/',
  '/effects.json',
  '/all-shaders.json',
  '/fonts/Baikal.woff2',
  '/fonts/CommitMono.woff2',
  '/assets/index-M82kL-yb.css',
  '/assets/modulepreload-polyfill-B5Qt9EMX.js',
  '/assets/nullCheck-DkLdxic9.js',
  '/assets/planLimits-BwA1s54Q.js',
  '/assets/Auth-DhsZGKGK.js',
  '/assets/sentry-BObTnwgY.js',
  '/assets/core-CHfEPDlZ.js',
  '/assets/SurveyPanel-Cu0PvGF7.js',
  '/assets/tooltip-Dv73JX0P.js',
  '/assets/preload-helper-ckwbz45p.js',
  '/assets/prices-C0owz4-f.js',
  '/assets/import-retry-Dj7Z7X7I.js',
  '/assets/wm-bytes-Bduyo8zJ.js',
  '/assets/Dock-sg3FlssI.js',
  '/assets/index-D5UXCI-M.js',
  '/assets/mediabunny-BOhmV4zl.js',
  '/assets/ffmpeg-wasm-B1ncfXmI.js',
  '/assets/images/pro-offer-red.jpg',
  '/assets/images/effect-app-logo.svg',
  '/effects/placeholder.png',
  '/favicon.ico',
  '/icon.svg',
  '/apple-touch-icon.png'
];

function ensureDirectoryExistence(filePath) {
  const dirname = path.dirname(filePath);
  if (fs.existsSync(dirname)) {
    return true;
  }
  ensureDirectoryExistence(dirname);
  fs.mkdirSync(dirname);
}

function downloadFile(url, destPath) {
  return new Promise((resolve, reject) => {
    ensureDirectoryExistence(destPath);
    const file = fs.createWriteStream(destPath);
    https.get(url, (response) => {
      if (response.statusCode === 301 || response.statusCode === 302) {
        downloadFile(response.headers.location, destPath).then(resolve).catch(reject);
        return;
      }
      if (response.statusCode !== 200) {
        reject(new Error(`Failed to download ${url}: status code ${response.statusCode}`));
        return;
      }
      response.pipe(file);
      file.on('finish', () => {
        file.close(() => resolve(destPath));
      });
    }).on('error', (err) => {
      fs.unlink(destPath, () => {});
      reject(err);
    });
  });
}

function fetchText(url) {
  return new Promise((resolve, reject) => {
    https.get(url, (res) => {
      let data = '';
      if (res.statusCode !== 200) {
        reject(new Error(`Failed to fetch ${url}: status code ${res.statusCode}`));
        return;
      }
      res.on('data', (chunk) => { data += chunk; });
      res.on('end', () => resolve(data));
    }).on('error', reject);
  });
}

async function main() {
  console.log('Starting effect.app Crawler...');

  if (!fs.existsSync(PUBLIC_DIR)) {
    fs.mkdirSync(PUBLIC_DIR);
  }

  // 1. Download core assets
  console.log('Downloading core assets...');
  for (const asset of CORE_ASSETS) {
    const url = asset === '/' ? BASE_URL : `${BASE_URL}${asset}`;
    const dest = path.join(PUBLIC_DIR, asset === '/' ? 'index.html' : asset);
    console.log(`Downloading ${url} -> ${dest}`);
    try {
      await downloadFile(url, dest);
    } catch (err) {
      console.error(`Failed to download ${asset}:`, err.message);
    }
  }

  // 2. Parse effects.json to discover dynamic textures and previews
  console.log('Parsing effects.json for texture and preview assets...');
  const effectsJsonPath = path.join(PUBLIC_DIR, 'effects.json');
  if (fs.existsSync(effectsJsonPath)) {
    try {
      const effectsData = JSON.parse(fs.readFileSync(effectsJsonPath, 'utf8'));
      const additionalAssets = new Set();

      if (effectsData.categories && Array.isArray(effectsData.categories)) {
        for (const cat of effectsData.categories) {
          const categoryName = cat.name; // e.g. Blur, Color
          if (cat.effects && Array.isArray(cat.effects)) {
            for (const effect of cat.effects) {
              // Previews
              if (effect.preview) {
                additionalAssets.add(`/effects/${categoryName}/${effect.preview}`);
                // Also get -orig.jpg comparison
                const ext = path.extname(effect.preview);
                const base = path.basename(effect.preview, ext);
                additionalAssets.add(`/effects/${categoryName}/${base}-orig${ext}`);
              }
              // Textures
              for (const key of ['iChannel0', 'iChannel1', 'iChannel2', 'iChannel3', 'iChannel4', 'iChannel5', 'iChannel6', 'iChannel7']) {
                if (effect[key]) {
                  additionalAssets.add(`/effects/${categoryName}/${effect[key]}`);
                }
              }
            }
          }
        }
      }

      console.log(`Discovered ${additionalAssets.size} additional assets in effects.json. Downloading...`);
      for (const asset of additionalAssets) {
        const url = `${BASE_URL}${asset}`;
        const dest = path.join(PUBLIC_DIR, asset);
        console.log(`Downloading ${url} -> ${dest}`);
        try {
          await downloadFile(url, dest);
        } catch (err) {
          if (!asset.includes('-orig')) {
            console.error(`Failed to download texture/preview ${asset}:`, err.message);
          }
        }
      }
    } catch (err) {
      console.error('Error parsing effects.json:', err.message);
    }
  }

  console.log('Crawl finished successfully!');
}

main().catch(console.error);
