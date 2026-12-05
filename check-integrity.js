const fs = require('fs');
const path = require('path');

const PUBLIC_DIR = path.join(__dirname, 'public');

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

function check() {
  console.log('Checking asset integrity...');
  const files = getAllFiles(PUBLIC_DIR);
  let issues = 0;

  for (const file of files) {
    const relativePath = path.relative(PUBLIC_DIR, file);
    const stats = fs.statSync(file);

    if (stats.size === 0) {
      console.error(`ERROR: File is empty (0 bytes): ${relativePath}`);
      issues++;
      continue;
    }

    if (file.endsWith('.js') || file.endsWith('.css') || file.endsWith('.json')) {
      const content = fs.readFileSync(file, 'utf8').trim();
      if (content.startsWith('<!DOCTYPE html') || content.startsWith('<html') || content.startsWith('<head')) {
        console.error(`ERROR: File contains HTML instead of code: ${relativePath}`);
        issues++;
      }
    }
  }

  if (issues === 0) {
    console.log('All assets passed integrity check!');
  } else {
    console.log(`Found ${issues} integrity issues.`);
  }
}

check();
