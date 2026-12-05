const fs = require('fs');
const path = require('path');
const https = require('https');

const BASE_URL = 'https://www.tooooools.app';
const PUBLIC_DIR = path.join(__dirname, 'public');

// Helper to make directories recursively
function ensureDirectoryExistence(filePath) {
  const dirname = path.dirname(filePath);
  if (fs.existsSync(dirname)) return;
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
        downloadFile(response.headers.location, destPath).then(resolve).catch(reject);
        return;
      }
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

// Recursively find all files in a directory
function getAllFiles(dirPath, arrayOfFiles) {
  const files = fs.readdirSync(dirPath);
  arrayOfFiles = arrayOfFiles || [];

  files.forEach((file) => {
    const filePath = path.join(dirPath, file);
    if (fs.statSync(filePath).isDirectory()) {
      arrayOfFiles = getAllFiles(filePath, arrayOfFiles);
    } else {
      arrayOfFiles.push(filePath);
    }
  });

  return arrayOfFiles;
}

async function run() {
  console.log('Starting BFS Asset Scraper...');
  
  // Track files we have scanned to avoid infinite loops
  const scannedFiles = new Set();
  
  // Start queue with all files currently in the public directory
  let queue = getAllFiles(PUBLIC_DIR).filter(f => f.endsWith('.js') || f.endsWith('.html') || f.endsWith('.css'));
  
  // Explicitly add webpack file because it contains chunk mappings
  const webpackFile = path.join(PUBLIC_DIR, '_next', 'static', 'chunks', 'webpack-621c0b67ad278831.js');
  if (fs.existsSync(webpackFile) && !queue.includes(webpackFile)) {
    queue.push(webpackFile);
  }

  // Hardcode known dynamic mapping from webpack file to be absolutely sure
  const knownDynamicChunks = [
    '/_next/static/chunks/3470.9a374c976a9f06c3.js',
    '/_next/static/chunks/4799.0a82c4cf72adcb07.js',
    '/_next/static/chunks/8242.078e651bc3608b62.js',
    '/_next/static/chunks/3466252e.cccd80bfa338e111.js'
  ];

  for (const chunk of knownDynamicChunks) {
    const dest = path.join(PUBLIC_DIR, chunk);
    if (!fs.existsSync(dest)) {
      console.log(`Downloading known dynamic chunk: ${chunk}`);
      try {
        await downloadFile(`${BASE_URL}${chunk}`, dest);
        queue.push(dest);
      } catch (err) {
        console.error(`Failed to download known chunk ${chunk}:`, err.message);
      }
    }
  }

  const assetRegexes = [
    /static\/chunks\/[a-zA-Z0-9_\/\.-]+\.js/g,
    /static\/css\/[a-zA-Z0-9_\/\.-]+\.css/g,
    /static\/media\/[a-zA-Z0-9_\/\.-]+\.(woff2|woff|ttf|eot|png|jpg|jpeg|svg|gif)/g
  ];

  let downloadedCount = 0;

  while (queue.length > 0) {
    const currentFile = queue.shift();
    if (scannedFiles.has(currentFile)) continue;
    scannedFiles.add(currentFile);

    console.log(`Scanning: ${path.relative(PUBLIC_DIR, currentFile)}`);
    let content;
    try {
      content = fs.readFileSync(currentFile, 'utf8');
    } catch (err) {
      console.error(`Failed to read file ${currentFile}:`, err.message);
      continue;
    }

    const discoveredPaths = [];
    for (const regex of assetRegexes) {
      let match;
      while ((match = regex.exec(content)) !== null) {
        discoveredPaths.push(match[0]);
      }
    }

    for (const rawPath of discoveredPaths) {
      // Normalize to leading slash and prefix with /_next/
      // e.g. "static/chunks/xxx.js" -> "/_next/static/chunks/xxx.js"
      const normalizedPath = rawPath.startsWith('/') 
        ? `/_next${rawPath}` 
        : `/_next/${rawPath}`;

      const localPath = path.join(PUBLIC_DIR, normalizedPath.replace(/^\/_next\//, ''));
      
      if (!fs.existsSync(localPath)) {
        const url = `${BASE_URL}${normalizedPath}`;
        console.log(`Discovered new asset! Downloading: ${normalizedPath}`);
        try {
          await downloadFile(url, localPath);
          downloadedCount++;
          // If it's a code file, add it to the queue so we scan it for references too!
          if (localPath.endsWith('.js') || localPath.endsWith('.css') || localPath.endsWith('.html')) {
            queue.push(localPath);
          }
        } catch (err) {
          console.error(`Failed to download discovered asset ${normalizedPath}:`, err.message);
        }
      }
    }
  }

  console.log(`BFS Asset Scraper finished. Downloaded ${downloadedCount} new assets.`);
}

run().catch(console.error);
