const fs = require('fs');
const path = require('path');
const https = require('https');

const BASE_URL = 'https://www.tooooools.app';
const PUBLIC_DIR = path.join(__dirname, 'public');

const MISSING_JS_CHUNKS = [
  '/_next/static/chunks/9060-8a76c3dbf7100a85.js',
  '/_next/static/chunks/3694-1e15be2f1f0b85f0.js',
  '/_next/static/chunks/3470.9a374c976a9f06c3.js',
  '/_next/static/chunks/4799.0a82c4cf72adcb07.js',
  '/_next/static/chunks/8242.078e651bc3608b62.js',
  '/_next/static/chunks/3466252e.cccd80bfa338e111.js'
];

const MISSING_CSS_CHUNKS = [
  '/_next/static/css/f1120058925d9f55.css'
];

const EXTERNAL_FONT_URL = 'https://ik.imagekit.io/pivosoki/fonts/TINY5x3GX.woff2';
const LOCAL_FONT_PATH = '/assets/TINY5x3GX.woff2';

function ensureDirectoryExistence(filePath) {
  const dirname = path.dirname(filePath);
  if (fs.existsSync(dirname)) return;
  ensureDirectoryExistence(dirname);
  fs.mkdirSync(dirname);
}

function downloadFile(url, destPath) {
  return new Promise((resolve, reject) => {
    ensureDirectoryExistence(destPath);
    const file = fs.createWriteStream(destPath);
    https.get(url, (response) => {
      if (response.statusCode !== 200) {
        reject(new Error(`Status ${response.statusCode} for ${url}`));
        return;
      }
      response.pipe(file);
      file.on('finish', () => file.close(() => resolve(destPath)));
    }).on('error', (err) => {
      fs.unlink(destPath, () => {});
      reject(err);
    });
  });
}

async function run() {
  console.log('Downloading missing JS chunks...');
  for (const chunk of MISSING_JS_CHUNKS) {
    const url = `${BASE_URL}${chunk}`;
    const dest = path.join(PUBLIC_DIR, chunk);
    console.log(`Fetching: ${chunk}`);
    try {
      await downloadFile(url, dest);
    } catch (e) {
      console.error(`Failed to download ${chunk}:`, e.message);
    }
  }

  console.log('Downloading missing CSS chunks...');
  for (const chunk of MISSING_CSS_CHUNKS) {
    const url = `${BASE_URL}${chunk}`;
    const dest = path.join(PUBLIC_DIR, chunk);
    console.log(`Fetching: ${chunk}`);
    try {
      await downloadFile(url, dest);
    } catch (e) {
      console.error(`Failed to download ${chunk}:`, e.message);
    }
  }

  console.log('Downloading custom pixel font...');
  const fontDest = path.join(PUBLIC_DIR, LOCAL_FONT_PATH);
  try {
    await downloadFile(EXTERNAL_FONT_URL, fontDest);
    console.log('Saved custom pixel font locally!');
  } catch (e) {
    console.error('Failed to download font:', e.message);
  }

  console.log('Rewriting font URLs in CSS files...');
  const cssDir = path.join(PUBLIC_DIR, '_next', 'static', 'css');
  if (fs.existsSync(cssDir)) {
    const files = fs.readdirSync(cssDir);
    for (const file of files) {
      if (file.endsWith('.css')) {
        const filePath = path.join(cssDir, file);
        let content = fs.readFileSync(filePath, 'utf8');
        if (content.includes(EXTERNAL_FONT_URL)) {
          console.log(`Updating font source in ${file}`);
          content = content.replaceAll(EXTERNAL_FONT_URL, LOCAL_FONT_PATH);
          fs.writeFileSync(filePath, content, 'utf8');
        }
      }
    }
  }

  console.log('Update complete!');
}

run().catch(console.error);
