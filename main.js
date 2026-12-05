const { app, BrowserWindow, Menu } = require('electron');
const http = require('http');
const fs = require('fs');
const path = require('path');

let mainWindow;
let localPort;
let httpServer;

const mimeTypes = {
  '.html': 'text/html',
  '.css': 'text/css',
  '.js': 'text/javascript',
  '.json': 'application/json',
  '.png': 'image/png',
  '.jpg': 'image/jpeg',
  '.jpeg': 'image/jpeg',
  '.gif': 'image/gif',
  '.svg': 'image/svg+xml',
  '.ico': 'image/x-icon',
  '.woff2': 'font/woff2',
  '.woff': 'font/woff',
  '.ttf': 'font/ttf',
  '.eot': 'application/vnd.ms-fontobject',
  '.webp': 'image/webp',
  '.avif': 'image/avif',
  '.wasm': 'application/wasm',
  '.bin': 'application/octet-stream',
  '.lutg': 'application/octet-stream',
  '.mp4': 'video/mp4',
  '.webm': 'video/webm',
  '.heic': 'image/heic',
  '.heif': 'image/heif'
};

function startServer(publicDir) {
  return new Promise((resolve, reject) => {
    const server = http.createServer((req, res) => {
      const parsedUrl = new URL(req.url, `http://${req.headers.host}`);
      if (parsedUrl.searchParams.has('_rsc')) {
        res.statusCode = 404;
        res.setHeader('Content-Type', 'text/plain');
        res.end('RSC payload not available locally, falling back to full page load');
        return;
      }
      let pathname = parsedUrl.pathname;

      try {
        pathname = decodeURIComponent(pathname);
      } catch (e) {
        res.statusCode = 400;
        res.end('Bad Request');
        return;
      }

      let filePath = path.join(publicDir, pathname);

      fs.stat(filePath, (err, stats) => {
        if (err) {
          // File not found, check if it's a clean URL without extension
          if (path.extname(pathname) === '') {
            // Check if directory index.html exists
            const indexPath = path.join(filePath, 'index.html');
            fs.stat(indexPath, (indexErr, indexStats) => {
              if (!indexErr && indexStats.isFile()) {
                serveFile(indexPath, res);
              } else {
                res.statusCode = 404;
                res.setHeader('Content-Type', 'text/plain');
                res.end('404 Not Found');
              }
            });
          } else {
            res.statusCode = 404;
            res.setHeader('Content-Type', 'text/plain');
            res.end('404 Not Found');
          }
          return;
        }

        if (stats.isDirectory()) {
          const indexPath = path.join(filePath, 'index.html');
          fs.stat(indexPath, (indexErr, indexStats) => {
            if (!indexErr && indexStats.isFile()) {
              serveFile(indexPath, res);
            } else {
              res.statusCode = 403;
              res.end('Directory listing forbidden');
            }
          });
        } else if (stats.isFile()) {
          serveFile(filePath, res);
        } else {
          res.statusCode = 500;
          res.end('Internal Server Error');
        }
      });
    });

    server.listen(0, '127.0.0.1', () => {
      const port = server.address().port;
      resolve({ server, port });
    });

    server.on('error', reject);
  });
}

function serveFile(filePath, res) {
  const ext = path.extname(filePath).toLowerCase();
  const contentType = mimeTypes[ext] || 'application/octet-stream';
  
  res.writeHead(200, { 'Content-Type': contentType });
  const stream = fs.createReadStream(filePath);
  stream.on('error', () => {
    res.end();
  });
  stream.pipe(res);
}

async function createWindow() {
  try {
    const { port, server } = await startServer(path.join(__dirname, 'public'));
    localPort = port;
    httpServer = server;
    console.log(`Local server started at http://127.0.0.1:${localPort}`);
  } catch (err) {
    console.error('Failed to start server:', err);
    app.quit();
    return;
  }

  // Create browser window
  mainWindow = new BrowserWindow({
    width: 1300,
    height: 900,
    icon: fs.existsSync(path.join(__dirname, 'public', 'favicon.ico')) 
      ? path.join(__dirname, 'public', 'favicon.ico') 
      : undefined,
    webPreferences: {
      nodeIntegration: false,
      contextIsolation: true
    }
  });

  mainWindow.loadURL(`http://127.0.0.1:${localPort}/`);

  // Build custom menu
  const template = [
    {
      label: 'File',
      submenu: [
        {
          label: 'Back to Home',
          accelerator: 'CmdOrCtrl+H',
          click: () => {
            mainWindow.loadURL(`http://127.0.0.1:${localPort}/`);
          }
        },
        { type: 'separator' },
        { role: 'quit' }
      ]
    },
    {
      label: 'Edit',
      submenu: [
        { role: 'undo' },
        { role: 'redo' },
        { type: 'separator' },
        { role: 'cut' },
        { role: 'copy' },
        { role: 'paste' },
        { role: 'selectAll' }
      ]
    },
    {
      label: 'View',
      submenu: [
        { role: 'reload' },
        { role: 'forceReload' },
        { role: 'toggleDevTools' },
        { type: 'separator' },
        { role: 'resetZoom' },
        { role: 'zoomIn' },
        { role: 'zoomOut' },
        { type: 'separator' },
        { role: 'togglefullscreen' }
      ]
    }
  ];

  const menu = Menu.buildFromTemplate(template);
  Menu.setApplicationMenu(menu);

  mainWindow.on('closed', function () {
    mainWindow = null;
  });
}

app.on('ready', createWindow);

app.on('window-all-closed', function () {
  if (process.platform !== 'darwin') {
    app.quit();
  }
});

app.on('will-quit', () => {
  if (httpServer) {
    httpServer.close();
  }
});

app.on('activate', function () {
  if (mainWindow === null) {
    createWindow();
  }
});
