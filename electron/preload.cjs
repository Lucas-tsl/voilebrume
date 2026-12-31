const { contextBridge } = require('electron');
contextBridge.exposeInMainWorld('bureau', true);
