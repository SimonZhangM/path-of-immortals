const {contextBridge,ipcRenderer,webUtils} = require('electron')
contextBridge.exposeInMainWorld('reader',{
  initial:()=>ipcRenderer.invoke('initial'),
  choose:()=>ipcRenderer.invoke('choose'),
  resolve:(file,base)=>ipcRenderer.invoke('resolve',file,base),
  read:file=>ipcRenderer.invoke('read',file),
  watch:(file,digest)=>ipcRenderer.invoke('watch',file,digest),
  unwatch:file=>ipcRenderer.invoke('unwatch',file),
  rename:(file,stem)=>ipcRenderer.invoke('rename',file,stem),
  copyPath:file=>ipcRenderer.invoke('copy-path',file),
  onChange:fn=>ipcRenderer.on('doc-change',(_e,...args)=>fn(...args)),
  reveal:file=>ipcRenderer.invoke('reveal',file),
  browse:url=>ipcRenderer.invoke('browse',url),
  pathOf:file=>webUtils.getPathForFile(file),
  onOpen:fn=>ipcRenderer.on('open-file',(_e,file)=>fn(file))
})
