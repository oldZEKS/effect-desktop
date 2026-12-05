const fs = require('fs');
const path = require('path');
const https = require('https');

const TARGET_HOST = 'www.tooooools.app';
const BASE_URL = `https://${TARGET_HOST}`;
const PUBLIC_DIR = path.join(__dirname, 'public');

const ROUTES = [
  '/',
  '/effects/stippling',
  '/effects/dots',
  '/effects/patterns',
  '/effects/edge',
  '/effects/distort',
  '/effects/displace',
  '/effects/dithering',
  '/effects/bevel',
  '/effects/recolor',
  '/effects/scatter',
  '/effects/cellular-automata',
  '/effects/gradients',
  '/effects/crt',
  '/effects/ascii',
  '/animate/slide',
  '/animate/stack',
  '/about',
  '/changelog',
  '/support',
  '/manifest.json'
];

const EXTERNAL_ASSETS = [
  {
    url: 'https://cdnjs.cloudflare.com/ajax/libs/p5.js/1.5.0/p5.min.js',
    localPath: '/assets/p5.min.js'
  },
  {
    url: 'https://unpkg.com/p5.js-svg@1.5.1',
    localPath: '/assets/p5.js-svg.js'
  }
];

// Helper to make directories recursively
function ensureDirectoryExistence(filePath) {
  const dirname = path.dirname(filePath);
  if (fs.existsSync(dirname)) {
    return true;
  }
  ensureDirectoryExistence(dirname);
  fs.mkdirSync(dirname);
}

// Download function helper
function downloadFile(url, destPath) {
  return new Promise((resolve, reject) => {
    ensureDirectoryExistence(destPath);
    const file = fs.createWriteStream(destPath);
    https.get(url, (response) => {
      if (response.statusCode === 301 || response.statusCode === 302) {
        // Handle redirect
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
      fs.unlink(destPath, () => {}); // Delete the file on error
      reject(err);
    });
  });
}

// Fetch content as string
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

// Crawl a specific route
async function crawlRoute(route) {
  console.log(`Crawling route: ${route}`);
  const isJson = route.endsWith('.json');
  const url = `${BASE_URL}${route}`;
  
  let content;
  try {
    content = await fetchText(url);
  } catch (err) {
    console.error(`Error fetching route ${route}:`, err.message);
    return [];
  }

  // Determine local destination path
  let destPath;
  if (isJson) {
    destPath = path.join(PUBLIC_DIR, route);
  } else {
    // If it's a directory route like /effects/distort, save as /effects/distort/index.html
    const normalizedRoute = route === '/' ? '/index.html' : `${route}/index.html`;
    destPath = path.join(PUBLIC_DIR, normalizedRoute);
  }

  ensureDirectoryExistence(destPath);

  // Parse assets referenced in HTML
  const foundAssets = [];
  if (!isJson) {
    // Look for local assets: /_next/...
    // Matches e.g. "/_next/static/css/..." or "/_next/static/chunks/..."
    const assetRegex = /"\/\_next\/[^"]+"/g;
    let match;
    while ((match = assetRegex.exec(content)) !== null) {
      const assetPath = match[0].slice(1, -1); // strip quotes
      const cleanPath = assetPath.split('?')[0]; // strip query params
      foundAssets.push(cleanPath);
    }

    // Look for images or other local assets: /favicon.ico, /open-graph.jpg, etc.
    const relativeAssetRegex = /"\/[a-zA-Z0-9_-]+\.(png|jpg|jpeg|ico|svg)"/g;
    while ((match = relativeAssetRegex.exec(content)) !== null) {
      const assetPath = match[0].slice(1, -1);
      foundAssets.push(assetPath);
    }

    // Rewrite CDN and tracking script paths in HTML
    content = rewriteHTML(content);
  }

  fs.writeFileSync(destPath, content, 'utf8');
  console.log(`Saved route to ${destPath}`);
  return foundAssets;
}

function rewriteHTML(html) {
  let cleaned = html;

  // Replace external CDNs with local files
  for (const asset of EXTERNAL_ASSETS) {
    cleaned = cleaned.replaceAll(asset.url, asset.localPath);
  }

  // Remove Google Analytics and GTM preload tags
  cleaned = cleaned.replace(/<link[^>]*google-analytics[^>]*>/gi, '');
  cleaned = cleaned.replace(/<link[^>]*googletagmanager[^>]*>/gi, '');

  // Remove Google Analytics / GTM scripts
  cleaned = cleaned.replace(/<script[^>]*googletagmanager[^>]*>[^<]*<\/script>/gi, '');
  cleaned = cleaned.replace(/<script[^>]*gtag\/js[^>]*>[^<]*<\/script>/gi, '');
  cleaned = cleaned.replace(/<script>[^<]*gtag\([^<]*<\/script>/gi, '');

  return cleaned;
}

async function main() {
  console.log('Starting Tooooools.app Crawler...');
  
  if (!fs.existsSync(PUBLIC_DIR)) {
    fs.mkdirSync(PUBLIC_DIR);
  }

  // 1. Download external static CDN assets
  console.log('Downloading external assets...');
  for (const asset of EXTERNAL_ASSETS) {
    const dest = path.join(PUBLIC_DIR, asset.localPath);
    console.log(`Downloading ${asset.url} -> ${dest}`);
    try {
      await downloadFile(asset.url, dest);
    } catch (err) {
      console.error(`Failed to download ${asset.url}:`, err.message);
    }
  }

  // 2. Crawl all HTML routes and discover internal assets
  const allDiscoveredAssets = new Set();
  for (const route of ROUTES) {
    const assets = await crawlRoute(route);
    assets.forEach(a => allDiscoveredAssets.add(a));
  }

  // 3. Download all discovered assets (JS, CSS, images, etc.)
  console.log(`Downloading ${allDiscoveredAssets.size} discovered assets...`);
  const assetList = Array.from(allDiscoveredAssets);
  let successCount = 0;
  for (const asset of assetList) {
    const url = `${BASE_URL}${asset}`;
    const dest = path.join(PUBLIC_DIR, asset);
    try {
      await downloadFile(url, dest);
      successCount++;
    } catch (err) {
      console.error(`Failed to download asset ${asset}:`, err.message);
    }
  }
  console.log(`Successfully downloaded ${successCount}/${assetList.length} assets.`);

  // 4. Check if there are font or other files in CSS
  console.log('Scanning CSS files for additional font assets...');
  const cssDir = path.join(PUBLIC_DIR, '_next', 'static', 'css');
  if (fs.existsSync(cssDir)) {
    const cssFiles = fs.readdirSync(cssDir);
    for (const cssFile of cssFiles) {
      if (cssFile.endsWith('.css')) {
        const cssPath = path.join(cssDir, cssFile);
        let cssContent = fs.readFileSync(cssPath, 'utf8');
        
        // Scan for url("/_next/static/media/...")
        const mediaRegex = /url\((["']?)(\/\_next\/static\/media\/[^"')]+)\1\)/g;
        let match;
        const fontAssets = [];
        while ((match = mediaRegex.exec(cssContent)) !== null) {
          fontAssets.push(match[2]);
        }

        for (const fontAsset of fontAssets) {
          const cleanFontPath = fontAsset.split('?')[0];
          const url = `${BASE_URL}${cleanFontPath}`;
          const dest = path.join(PUBLIC_DIR, cleanFontPath);
          if (!fs.existsSync(dest)) {
            console.log(`Downloading font asset: ${cleanFontPath}`);
            try {
              await downloadFile(url, dest);
            } catch (err) {
              console.error(`Failed to download font ${cleanFontPath}:`, err.message);
            }
          }
        }
      }
    }
  }

  console.log('Crawl finished successfully!');
}

main().catch(console.error);
