const { app, BrowserWindow, Menu, net, protocol, session, shell } = require('electron');
const path = require('node:path');
const { pathToFileURL } = require('node:url');

const RACINE = path.join(__dirname, '..', 'dist');
protocol.registerSchemesAsPrivileged([{ scheme: 'jeu', privileges: { standard: true, secure: true, supportFetchAPI: true } }]);
if (!app.requestSingleInstanceLock()) app.quit();

let fenetre = null;
app.on('second-instance', () => { if (fenetre) { if (fenetre.isMinimized()) fenetre.restore(); fenetre.focus(); } });
app.whenReady().then(() => {
  // Le jeu est servi depuis l'application : aucun accès au réseau n'est nécessaire.
  protocol.handle('jeu', (req) => {
    const f = path.normalize(path.join(RACINE, decodeURIComponent(new URL(req.url).pathname)));
    if (!f.startsWith(RACINE + path.sep)) return new Response('Interdit', { status: 403 });
    return net.fetch(pathToFileURL(f).toString());
  });
  const permis = new Set(['pointerLock', 'fullscreen', 'keyboardLock']);
  session.defaultSession.setPermissionRequestHandler((_w, p, cb) => cb(permis.has(p)));
  Menu.setApplicationMenu(Menu.buildFromTemplate([
    { label: 'Voilebrume', submenu: [{ role: 'about', label: 'À propos de Voilebrume' }, { type: 'separator' }, { role: 'hide', label: 'Masquer' }, { role: 'quit', label: 'Quitter' }] },
    { label: 'Présentation', submenu: [{ role: 'togglefullscreen', label: 'Plein écran' }, { role: 'toggleDevTools', label: 'Outils de développement' }] },
  ]));
  fenetre = new BrowserWindow({
    width: 1360, height: 850, minWidth: 900, minHeight: 600, title: 'Voilebrume', backgroundColor: '#14273a',
    webPreferences: { preload: path.join(__dirname, 'preload.cjs'), contextIsolation: true, sandbox: true, nodeIntegration: false },
  });
  fenetre.webContents.setWindowOpenHandler(({ url }) => { if (url.startsWith('https://')) shell.openExternal(url); return { action: 'deny' }; });
  fenetre.webContents.on('will-navigate', (e, url) => { if (!url.startsWith('jeu://')) e.preventDefault(); });
  fenetre.loadURL('jeu://voilebrume/index.html' + (process.env.VOILEBRUME_ESSAI ? '?essai' : ''));
});
app.on('window-all-closed', () => app.quit());
