import fs from 'node:fs/promises';
import path from 'node:path';

// Read the game's declarative tables as data. The installed bundle is never executed.
export async function scanPocket(library) {
  const files = new Set((await fs.readdir(library.root, { withFileTypes: true }))
    .filter(entry => entry.isFile()).map(entry => entry.name));
  const bundles = [...files].filter(name => /^journeyPracticeSiteAuraProgress-[\w-]+\.js$/.test(name));
  if (bundles.length !== 1) throw new Error('无法确定当前版本的法术播放表');
  const source = await fs.readFile(path.join(library.root, bundles[0]), 'utf8');
  const tableStart = /JSON\.parse\('(?=\{"[^"]+":\{"id":"[^"]+","label":)/.exec(source);
  if (!tableStart) throw new Error('未找到法术播放表');
  const start = tableStart.index + tableStart[0].length;
  const definitions = JSON.parse(source.slice(start, source.indexOf("')", start)));
  const before = source.slice(0, tableStart.index);
  const offsetStart = before.lastIndexOf('{schemaVersion:1,');
  const offsetEnd = before.lastIndexOf('},');
  const offsets = JSON.parse(before.slice(offsetStart, offsetEnd + 1).replace(/([,{])([\w$]+):/g, '$1"$2":'));

  const mappingStart = source.indexOf('"../assets/ui/battle-vfx/');
  if (mappingStart < 0) throw new Error('未找到特效贴图路径表');
  const aliases = new Map();
  for (const [, variable, file] of source.slice(0, mappingStart).matchAll(/([\w$]+)="\/assets\/([^"/\\]+\.(?:webp|png))"/g)) aliases.set(variable, file);
  const mapping = new Map();
  for (const [, name, variable] of source.matchAll(/"\.\.\/assets\/ui\/battle-vfx\/([^"]+)":([\w$]+)/g)) mapping.set(name, aliases.get(variable));

  return Object.values(definitions).map(def => {
    const pages = new Set();
    const missing = new Set();
    function resolveImage(url) {
      const name = path.posix.basename(url);
      const file = mapping.get(name) || name;
      if (!files.has(file)) { missing.add(file); return null; }
      const page = library.id + '/' + file;
      pages.add(page);
      return page;
    }
    const sequences = {};
    for (const [phase, seq] of Object.entries(def.sequences)) {
      const { spriteUrl, frameUrls = [], ...timing } = seq;
      sequences[phase] = { ...timing, sheet: resolveImage(spriteUrl),
        frames: frameUrls.map(url => url ? resolveImage(url) : null),
        offsets: offsets[def.id]?.[phase]?.frameOffsets || [] };
    }
    const hasFlight = !!sequences.projectile;
    const primary = sequences.impact.sheet || [...pages][0];
    return {
      id: library.id + '/' + def.id, libraryId: library.id, libraryName: library.name,
      name: def.label, spells: def.spells, format: 'sequence', version: '序列帧',
      path: primary ? path.join(library.root, primary.slice(library.id.length + 1)) : '',
      folder: missing.size ? '缺少素材' : hasFlight ? '飞行与命中' : '原地施法',
      columns: def.columns, rows: def.rows, angle: def.projectileSourceAngleDeg,
      pages: [...pages], animations: missing.size ? [] : hasFlight ? ['完整演示', '飞行', '命中'] : ['原地施法'],
      sequences, ...(missing.size ? { error: '缺少贴图 ' + [...missing].join('、'), missing: [...missing] } : {})
    };
  });
}
