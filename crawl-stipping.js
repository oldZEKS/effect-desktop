const fs = require('fs');
const path = require('path');
const https = require('https');

const BASE_URL = 'https://www.tooooools.app';
const PUBLIC_DIR = path.join(__dirname, 'public');

function ensureDirectoryExistence(filePath) {
  const dirname = path.dirname(filePath);
  if (fs.existsSync(dirname)) return;
  ensureDirectoryExistence(dirname);
  fs.mkdirSync(dirname);
}

function fetchText(url) {
  return new Promise((resolve, reject) => {
    https.get(url, (res) => {
      let data = '';
      res.on('data', (chunk) => { data += chunk; });
      res.on('end', () => resolve(data));
    }).on('error', reject);
  });
}

function downloadFile(url, destPath) {
  return new Promise((resolve, reject) => {
    ensureDirectoryExistence(destPath);
    const file = fs.createWriteStream(destPath);
    https.get(url, (response) => {
      response.pipe(file);
      file.on('finish', () => file.close(() => resolve(destPath)));
    }).on('error', (err) => {
      fs.unlink(destPath, () => {});
      reject(err);
    });
  });
}

const EXTERNAL_ASSETS = [
  { url: 'https://cdnjs.cloudflare.com/ajax/libs/p5.js/1.5.0/p5.min.js', localPath: '/assets/p5.min.js' },
  { url: 'https://unpkg.com/p5.js-svg@1.5.1', localPath: '/assets/p5.js-svg.js' }
];

function rewriteHTML(html) {
  let cleaned = html;
  for (const asset of EXTERNAL_ASSETS) {
    cleaned = cleaned.replaceAll(asset.url, asset.localPath);
  }
  cleaned = cleaned.replace(/<link[^>]*google-analytics[^>]*>/gi, '');
  cleaned = cleaned.replace(/<link[^>]*googletagmanager[^>]*>/gi, '');
  cleaned = cleaned.replace(/<script[^>]*googletagmanager[^>]*>[^<]*<\/script>/gi, '');
  cleaned = cleaned.replace(/<script[^>]*gtag\/js[^>]*>[^<]*<\/script>/gi, '');
  cleaned = cleaned.replace(/<script>[^<]*gtag\([^<]*<\/script>/gi, '');
  return cleaned;
}

async function run() {
  console.log('Crawling stipping...');
  let content = await fetchText(`${BASE_URL}/effects/stipping`);
  const destPath = path.join(PUBLIC_DIR, 'effects', 'stipping', 'index.html');
  ensureDirectoryExistence(destPath);
  
  // Find chunks
  const assetRegex = /"\/\_next\/[^"]+"/g;
  let match;
  const chunks = [];
  while ((match = assetRegex.exec(content)) !== null) {
    const assetPath = match[0].slice(1, -1).split('?')[0];
    chunks.push(assetPath);
  }
  
  content = rewriteHTML(content);
  fs.writeFileSync(destPath, content, 'utf8');
  console.log('Saved stipping HTML');
  
  for (const chunk of chunks) {
    const url = `${BASE_URL}${chunk}`;
    const dest = path.join(PUBLIC_DIR, chunk);
    if (!fs.existsSync(dest)) {
      console.log(`Downloading new chunk: ${chunk}`);
      await downloadFile(url, dest);
    }
  }
  console.log('Finished crawling stipping!');
}

run().catch(console.error);
