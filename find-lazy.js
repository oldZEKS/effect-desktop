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
      if (filePath.endsWith('.js')) {
        arrayOfFiles.push(filePath);
      }
    }
  });

  return arrayOfFiles;
}

function find() {
  console.log('Searching for lazy() components...');
  const files = getAllFiles(PUBLIC_DIR);
  let count = 0;

  for (const file of files) {
    const content = fs.readFileSync(file, 'utf8');
    if (content.includes('.lazy') || content.includes('lazy(')) {
      console.log(`\nFound in: ${path.relative(PUBLIC_DIR, file)}`);
      
      // Print surrounding context
      const index = content.indexOf('lazy');
      const start = Math.max(0, index - 100);
      const end = Math.min(content.length, index + 200);
      console.log(content.slice(start, end));
      count++;
    }
  }
  console.log(`\nTotal files with lazy: ${count}`);
}

find();
