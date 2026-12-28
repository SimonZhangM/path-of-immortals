import http from 'node:http';
import fs from 'node:fs/promises';
import { createReadStream } from 'node:fs';
import { spawn } from 'node:child_process';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { scanPocket } from './pocket-vfx.mjs';
import { binaryVersion, parseSkeleton } from './public/runtime.js';

const here = path.dirname(fileURLToPath(import.meta.url));
const config = JSON.parse(await fs.readFile(path.join(here, 'config.json'), 'utf8'));
const configured = process.env.SPINE_ROOT ? [{ id: 'custom', name: '自定义素材库', root: process.env.SPINE_ROOT }] : config.libraries || [{ id: 'classic', name: 'Spine 特效', root: config.root }];
export const libraries = configured.map(library => ({ ...library, root: path.resolve(library.type === 'project-vfx' ? here : process.cwd(), library.root) }));
if (new Set(libraries.map(library => library.id)).size !== libraries.length || libraries.some(library => !/^[a-z0-9_-]+$/i.test(library.id))) throw new Error('素材库ID必须唯一，仅含英文字母、数字、短横线或下划线');
export const root = libraries[0].root;
const publicRoot = path.join(here, 'public');
const port = Number(process.env.PORT || config.port);
const collator = new Intl.Collator('zh-CN', { numeric: true });
const bookLevelNames = ['零', '一', '二', '三', '四', '五', '六', '七', '八', '九', '十'];
const slash = p => p.split(path.sep).join('/');
export function atlasPages(text) {
  return text.trim().split(/\r?\n\s*\r?\n/).map(block => block.trim().split(/\r?\n/)[0].trim());
}
export async function scan() {
  const items = [];
  const scannedLibraries = [];
  async function walk(dir, library) {
    for (const entry of await fs.readdir(dir, { withFileTypes: true })) {
      const file = path.join(dir, entry.name);
      if (entry.isDirectory()) await walk(file, library);
      else if (entry.isFile() && /\.(json|skel)$/i.test(entry.name)) {
        const relative = slash(path.relative(library.root, file));
        const format = path.extname(file).slice(1).toLowerCase();
        const prefix = library.id + '/';
        const item = { id: prefix + relative, relative, libraryId: library.id, libraryName: library.name, format, name: path.basename(file, path.extname(file)), folder: slash(path.relative(library.root, dir)), path: file, version: '未知', animations: [], skins: [] };
        try {
          const source = format === 'skel' ? new Uint8Array(await fs.readFile(file)) : JSON.parse((await fs.readFile(file, 'utf8')).replace(/^\uFEFF/, ''));
          if (format === 'json' && (!source.skeleton || !source.bones)) continue;
          item.version = format === 'skel' ? binaryVersion(source) : source.skeleton.spine || '未知';
          if (!/^(2\.1\.|3\.6\.|3\.8\.)/.test(item.version)) throw new Error(`暂不支持 Spine ${item.version}`);
          const atlasRelative = relative.replace(/\.(json|skel)$/i, '.atlas');
          item.atlas = prefix + atlasRelative;
          const atlas = await fs.readFile(await safeFile(library.root, atlasRelative), 'utf8');
          item.pages = [];
          const images = new Map();
          for (const name of atlasPages(atlas)) {
            const pageRelative = slash(path.join(path.dirname(atlasRelative), name));
            const pageFile = await safeFile(library.root, pageRelative);
            item.pages.push(prefix + pageRelative);
            if (format === 'skel') {
              const handle = await fs.open(pageFile, 'r');
              try {
                const bytes = Buffer.alloc(24);
                await handle.read(bytes, 0, 24, 0);
                if (bytes.subarray(1, 4).toString() !== 'PNG') throw new Error(`图集不是PNG：${name}`);
                images.set(name, { width: bytes.readUInt32BE(16), height: bytes.readUInt32BE(20) });
              } finally { await handle.close(); }
            }
          }
          if (format === 'skel') {
            const { data } = parseSkeleton(source, atlas, images, item.version);
            item.animations = data.animations.map(animation => animation.name);
            item.skins = data.skins.map(skin => skin.name);
          } else {
            item.animations = Object.keys(source.animations || {});
            item.skins = Array.isArray(source.skins) ? source.skins.map(skin => skin.name) : Object.keys(source.skins || {});
          }
        } catch (error) { item.error = error.message; }
        items.push(item);
      }
    }
  }
  for (const library of libraries) {
    const before = items.length;
    const result = { ...library };
    try {
      if (library.type === 'pocket-vfx') items.push(...await scanPocket(library));
      else if (library.type === 'project-vfx') {
        const draftDir = 'output/vfx/canglan-spells';
        const [drafts, adopted, cultivation] = await Promise.all(
          [draftDir + '/catalog.json', 'data/spell_timelines.json', 'data/cultivation_library.json']
            .map(async file => JSON.parse(await fs.readFile(path.join(library.root, file), 'utf8')))
        );
        const books = new Map(cultivation.books.map(book => [book.id, book]));
        const spells = new Map(cultivation.spells.map(spell => [spell.id, spell]));
        const adoptedIds = new Set(adopted.map(row => row.id));
        const definitions = [...adopted, ...drafts.filter(row => !adoptedIds.has(row.id))];
        for (const definition of definitions) {
          const spell = spells.get(definition.id);
          const book = books.get(spell?.book_id);
          const level = spell?.learned_at_book_level;
          const displayName = book && Number.isInteger(level) && level > 0
            ? `${book.name}-第${bookLevelNames[level] ?? level}重-${spell.name}`
            : definition.name;
          const sequences = {}, pages = [];
          const live = adoptedIds.has(definition.id);
          const phases = { ...definition.sequences };
          if (live && phases.projectile?.overlay === 'thunder_ray') {
            // Godot captured the beam and both endpoints together. Keep the painted
            // tip for the isolated cel view, but never move the full recording twice.
            phases.stationary = phases.projectile;
            await safeFile(library.root, phases.impact.sheet);
            pages.push(library.id + '/' + phases.impact.sheet);
            for (const phase of ['projectile', 'impact']) {
              const { sheet, frameCount, fps } = phases[phase];
              const capture = phase === 'projectile' ? 'flight' : 'impact';
              const width = phase === 'projectile' ? 965 : 1175;
              phases[phase] = { sheet: draftDir + '/thunder_01-ray-v2/room-' + capture + '.png',
                columns: 3, rows: frameCount / 3, frameCount, fps, frameWidth: 1280, frameHeight: 528,
                anchor: [640, 264], sourceExtent: width, displayExtent: width, originals: [library.id + '/' + sheet] };
            }
          }
          if (live && phases.impact?.overlay === 'lotus_dew') {
            // The browser cannot run the Godot overlay. Use the transparent capture from the live sequence.
            const flower = phases.impact;
            await safeFile(library.root, flower.sheet);
            pages.push(library.id + '/' + flower.sheet);
            phases.impact = { ...flower, sheet: draftDir + '/wood_07-dew-v3/room.png',
              cellSize: 384, anchor: [192, 192], originals: [library.id + '/' + flower.sheet] };
          }
          if (live && definition.id === 'base.spell.metal_08' && definition.weaponSequence) {
            // The left panel samples an actual four-weapon formation. The right plays the live cels.
            const shared = adopted.find(row => row.id === definition.weaponSequence);
            phases.board = { sheet: draftDir + '/metal_08-v1/room-board.png', columns: 7, rows: 7,
              frameCount: 45, fps: 30, cellSize: 448, sourceExtent: 448, displayExtent: 760,
              previewOffset: [-732, 0], originals: Object.values(shared.sequences).map(s => library.id + '/' + s.sheet) };
          }
          if (live && phases.weaponBind) {
            phases.weaponBind = { ...phases.weaponBind, holdMs: spell.root * 1000 };
          }
          if (definition.boardFrost) {
            // Preview the unmasked frost artwork for a standard half-second freeze.
            phases.frost = { sheet: definition.boardFrost.sheet, columns: 2, rows: 2, frameCount: 4,
              fps: 30, cellSize: 512, sourceExtent: 512, displayExtent: 276, delayMs: definition.impactMs, holdMs: 500 };
          }
          for (const [phase, seq] of Object.entries(phases)) {
            const relative = live ? seq.sheet : draftDir + '/' + seq.sheet;
            await safeFile(library.root, relative);
            const sheet = library.id + '/' + relative;
            sequences[phase] = { ...seq, sheet, frames: [], offsets: [],
              delayMs: live && phase !== 'targetCue' ? (['projectile', 'release', 'stationary'].includes(phase) ? 0 : definition.impactMs) : seq.delayMs,
              durationMs: seq.holdMs ?? (live && phase === 'projectile' && !seq.fitToEndpoints ? definition.impactMs : 1000 * seq.frameCount / seq.fps),
              displayScale: seq.displayExtent / seq.sourceExtent,
              frameWidth: seq.frameWidth ?? seq.cellSize, frameHeight: seq.frameHeight ?? seq.cellSize };
            pages.push(sheet);
          }
          const animations = sequences.projectile ? ['完整演示', '飞行', '飞行原位', '命中'] : ['原地施法'];
          if (sequences.release) animations.splice(1, 2, spell?.opcode === 'armor_counter' ? '玄甲蓄力' : '起手碎盾', '飞行');
          if (sequences.frost) animations.push('阵盘冰纹');
          if (sequences.weaponBind) animations.push('武器藤扣');
          if (sequences.miss) animations.push('闪避演示');
          if (definition.subject === 'enemy' && sequences.projectile) {
            animations.splice(animations.indexOf('飞行'), 2, '起手');
          }
          if (sequences.board) {
            sequences.board.delayMs = 0;
            sequences.projectile.delayMs = definition.slotMs;
            sequences.projectile.durationMs = definition.impactMs - definition.slotMs;
            animations.splice(1, 2, '阵盘联动', '三锋合击');
          }
          items.push({ ...definition, displayName, bookId: book?.id, bookName: book?.name, learnedAtBookLevel: level,
            previewDisplacement: phases.stationary ? [0, 0] : definition.previewDisplacement,
            id: library.id + '/' + definition.id, libraryId: library.id, libraryName: library.name,
            format: 'sequence', version: '序列帧', angle: 0, sequences, pages, animations });
        }
      }
      else await walk(library.root, library);
    } catch (error) { result.error = error.message; }
    result.count = items.length - before;
    scannedLibraries.push(result);
  }
  const libraryOrder = new Map(libraries.map((library, index) => [library.id, index]));
  items.sort((a, b) => libraryOrder.get(a.libraryId) - libraryOrder.get(b.libraryId)
    || Number(!!a.missing) - Number(!!b.missing)
    || collator.compare(a.bookName ?? a.folder, b.bookName ?? b.folder)
    || collator.compare(a.bookId ?? '', b.bookId ?? '')
    || (a.learnedAtBookLevel ?? Number.MAX_SAFE_INTEGER) - (b.learnedAtBookLevel ?? Number.MAX_SAFE_INTEGER)
    || collator.compare(a.name, b.name));
  return { root, libraries: scannedLibraries, items, scannedAt: new Date().toISOString() };
}
export async function safeFile(base, relative) {
  base = await fs.realpath(base);
  const file = await fs.realpath(path.resolve(base, relative));
  const rel = path.relative(base, file);
  if (rel.startsWith('..') || path.isAbsolute(rel) || !(await fs.stat(file)).isFile()) {
    throw Object.assign(new Error('文件不在允许目录内'), { status: 403 });
  }
  return file;
}
let catalog;
let refreshing;
let imagePages = new Set();
function loadCatalog() {
  refreshing ||= scan().then(value => {
    imagePages = new Set(value.items.flatMap(item => item.pages || []).filter(page => /\.(png|webp)$/i.test(page)));
    return catalog = value;
  }).finally(() => refreshing = null);
  return refreshing;
}
const mime = { '.html': 'text/html; charset=utf-8', '.js': 'text/javascript; charset=utf-8', '.css': 'text/css; charset=utf-8', '.json': 'application/json; charset=utf-8', '.atlas': 'text/plain; charset=utf-8', '.png': 'image/png', '.webp': 'image/webp', '.svg': 'image/svg+xml' };
function sendJson(res, data, status = 200) { res.writeHead(status, { 'Content-Type': mime['.json'], 'Cache-Control': 'no-store' }); res.end(JSON.stringify(data)); }
async function openImage(file) {
  if (process.platform !== 'win32') throw new Error('系统看图功能需要 Windows');
  const shell = path.join(process.env.SystemRoot, 'System32', 'WindowsPowerShell', 'v1.0', 'powershell.exe');
  await new Promise((resolve, reject) => {
    const helper = spawn(shell, ['-NoProfile', '-NonInteractive', '-Command', 'Start-Process -FilePath $env:PREVIEW_IMAGE_PATH -ErrorAction Stop'],
      { windowsHide: true, stdio: 'ignore', env: { ...process.env, PREVIEW_IMAGE_PATH: file } });
    helper.once('error', reject);
    helper.once('exit', code => code === 0 ? resolve() : reject(new Error('Windows 打开图片失败')));
  });
}
export function createServer() {
  return http.createServer(async (req, res) => {
    try {
      if (!['127.0.0.1', 'localhost'].includes((req.headers.host || '').split(':')[0])) return sendJson(res, { error: '仅接受本机访问' }, 403);
      res.setHeader('X-Content-Type-Options', 'nosniff');
      res.setHeader('Cross-Origin-Resource-Policy', 'same-origin');
      res.setHeader('Content-Security-Policy', "default-src 'self'; img-src 'self' blob:; style-src 'self'; script-src 'self'; frame-ancestors 'none'; base-uri 'none'");
      const url = new URL(req.url, `http://127.0.0.1:${port}`);
      if (url.pathname === '/api/open-image') {
        if (req.method !== 'POST') return sendJson(res, { error: '请点击页面上的打开原图按钮' }, 405);
        if (req.headers.origin !== 'http://' + req.headers.host) return sendJson(res, { error: '仅允许本机预览页发起打开操作' }, 403);
        const page = url.searchParams.get('page');
        if (!catalog) await loadCatalog();
        if (!imagePages.has(page)) return sendJson(res, { error: '图片未列入素材目录' }, 404);
        const separator = page.indexOf('/');
        const library = libraries.find(lib => lib.id === page.slice(0, separator));
        const file = await safeFile(library.root, page.slice(separator + 1));
        if (!/\.(png|webp)$/i.test(file)) return sendJson(res, { error: '仅可打开 PNG 或 WebP' }, 403);
        try { await openImage(file); }
        catch { return sendJson(res, { error: '系统未能打开原图，请检查默认看图程序或使用复制路径。' }, 500); }
        return sendJson(res, { opened: true });
      }
      if (req.method !== 'GET' && req.method !== 'HEAD') return sendJson(res, { error: '只读服务' }, 405);
      if (url.pathname === '/api/health') return sendJson(res, { app: 'local-spine-preview', root, libraries, pid: process.pid });
      if (url.pathname === '/api/catalog') {
        if (!catalog || url.searchParams.has('refresh')) {
          await loadCatalog();
        }
        return sendJson(res, catalog);
      }
      let file;
      if (url.pathname.startsWith('/asset/')) {
        const rel = decodeURIComponent(url.pathname.slice(7));
        if (!/\.(json|skel|atlas|png|webp)$/i.test(rel)) return sendJson(res, { error: '不支持的素材格式' }, 403);
        const separator = rel.indexOf('/');
        const library = libraries.find(library => library.id === rel.slice(0, separator));
        if (!library || separator < 0) return sendJson(res, { error: '未知素材库' }, 404);
        if (library.type === 'pocket-vfx' || library.type === 'project-vfx') {
          if (!catalog) await loadCatalog();
          if (!imagePages.has(rel)) return sendJson(res, { error: '文件未列入法术特效目录' }, 403);
        }
        file = await safeFile(library.root, rel.slice(separator + 1));
      } else file = await safeFile(publicRoot, url.pathname === '/' ? 'index.html' : decodeURIComponent(url.pathname.slice(1)));
      const stat = await fs.stat(file);
      res.writeHead(200, { 'Content-Type': mime[path.extname(file)] || 'application/octet-stream', 'Content-Length': stat.size, 'Cache-Control': file.startsWith(publicRoot) ? 'no-cache' : 'private, max-age=300' });
      if (req.method === 'HEAD') return res.end();
      const stream = createReadStream(file);
      stream.on('error', () => res.destroy());
      res.on('close', () => stream.destroy());
      stream.pipe(res);
    } catch (error) { if (!res.headersSent) sendJson(res, { error: error.message }, error.status || (error.code === 'ENOENT' ? 404 : 500)); else res.destroy(); }
  });
}
if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  const server = createServer();
  server.on('error', error => { console.error(error.code === 'EADDRINUSE' ? `端口 ${port} 已占用，请修改 config.json 的 port。` : error); process.exitCode = 1; });
  server.listen(port, '127.0.0.1', () => console.log(`Spine 特效预览  http://127.0.0.1:${port}\n素材：${libraries.map(library => library.root).join(' / ')}\n按 Ctrl+C 停止服务。`));
}
