// Adopted spells can use a displacement measured in the game's design canvas (Y down).
const indices = [0, 1, 2, 0, 2, 3];
const color = [1, 1, 1, 1];

export function sequencePhases(name, sequences) {
  if (name === '飞行原位' && sequences?.stationary) return ['stationary'];
  if (sequences?.board) {
    if (name === '阵盘联动') return ['board'];
    if (name === '三锋合击') return ['projectile', 'impact'];
    return ['board', 'projectile', name === '闪避演示' ? 'miss' : 'impact'];
  }
  if (name === '闪避演示') return ['projectile', 'miss'];
  if (name === '起手碎盾' || name === '玄甲蓄力') return ['release'];
  if (name === '阵盘冰纹') return ['frost'];
  if (name === '武器藤扣') return ['weaponBind'];
  if (name === '护身灵盾') return ['casterShield'];
  if (name === '敌方阵盘' && sequences?.enemyImpact) return ['enemyImpact'];
  if (name === '起手') return ['projectile'];
  if (name === '完整演示') {
    const phases = ['projectile', 'impact'];
    if (sequences?.targetCue) phases.unshift('targetCue');
    if (sequences?.release) phases.unshift('release');
    if (sequences?.frost) phases.push('frost');
    if (sequences?.weaponBind) phases.push('weaponBind');
    if (sequences?.casterShield) phases.push('casterShield');
    return phases;
  }
  return [name === '飞行' || name === '飞行原位' ? 'projectile' : 'impact'];
}

export function createSequenceEffect(item, images) {
  const travel = item.previewDisplacement?.[0] ?? item.travel ?? 150;
  const rise = -(item.previewDisplacement?.[1] ?? 0);
  const arc = item.arcHeight || 0;
  const projectile = item.sequences.projectile;
  const blendMs = item.sequences.impact?.blendProjectileMs;
  const arrivalAngle = projectile?.followArc ? Math.atan2(rise - 4 * arc, travel)
    : item.previewDisplacement && projectile?.alignToPath !== false ? Math.atan2(rise, travel) : item.angle * Math.PI / 180;
  let tracks, elapsed, duration;
  function quad(track, frame, progress) {
    const { seq, moving, origin } = track;
    if (moving && seq.windupFrames > 0 && seq.windupFrames < seq.frameCount) {
      // Advance the painted cels throughout, but keep the cast at its source during wind-up.
      progress = Math.max(0, (progress * seq.frameCount - seq.windupFrames) / (seq.frameCount - seq.windupFrames));
    }
    const angle = moving && seq.followArc
      ? Math.atan2(rise + 4 * arc * (1 - 2 * progress), travel)
      : track.angle;
    const override = seq.frames[frame];
    const offset = seq.offsets[frame] || { x: 0, y: 0 };
    const scaleX = seq.fitToEndpoints ? Math.hypot(travel, rise) / (seq.anchor[0] - seq.launchAnchor[0]) : seq.displayScale;
    const w = seq.frameWidth * scaleX / 2;
    const h = seq.frameHeight * seq.displayScale / 2;
    const cx = origin + (moving ? progress * travel : 0);
    const cy = track.originY + (moving ? progress * rise + 4 * arc * progress * (1 - progress) : 0);
    let anchorX = seq.anchor ? w - seq.anchor[0] * scaleX : 0;
    let anchorY = seq.anchor ? seq.anchor[1] * seq.displayScale - h : 0;
    if (seq.launchAnchor) {
      // Start with the visible body centered over the casting cell; land its leading edge on target.
      const remaining = moving ? 1 - progress : 1;
      anchorX += (seq.anchor[0] - seq.launchAnchor[0]) * scaleX * remaining;
      anchorY -= (seq.anchor[1] - seq.launchAnchor[1]) * seq.displayScale * remaining;
    }
    const vertices = [];
    for (const [x, y] of [[-w, h], [w, h], [w, -h], [-w, -h]]) {
      const dx = x + offset.x + anchorX, dy = y - offset.y + anchorY;
      vertices.push(cx + dx * Math.cos(angle) - dy * Math.sin(angle), cy + dx * Math.sin(angle) + dy * Math.cos(angle));
    }
    const cols = override ? 1 : (seq.columns ?? item.columns), rows = override ? 1 : (seq.rows ?? item.rows);
    const index = override ? 0 : frame;
    const u = index % cols / cols, v = Math.floor(index / cols) / rows;
    return { vertices, indices, color, blend: 0, image: images.get(override || seq.sheet),
      uvs: [u, v, u + 1 / cols, v, u + 1 / cols, v + 1 / rows, u, v + 1 / rows] };
  }
  const effect = {
    reset(name = this.animation || item.animations[0]) {
      this.animation = name;
      const full = name === '完整演示' || name === '闪避演示';
      tracks = sequencePhases(name, item.sequences).map(phase => {
        const seq = item.sequences[phase], flight = phase === 'projectile';
        const moving = flight && !seq.fitToEndpoints && name !== '飞行原位' && item.subject !== 'enemy';
        const atSource = moving || seq.fitToEndpoints || (phase === 'release' && full);
        const adjacent = full && (phase === 'frost' || phase === 'weaponBind');
        // Secondary target measured from the weapon center, Y down in the recorded battle.
        const [offsetX, offsetY] = full && seq.previewOffset ? seq.previewOffset : [0, 0];
        const sideOffset = adjacent ? (projectile.frameWidth * projectile.displayScale + seq.displayExtent) / 2 + 18 : 0;
        const start = name === '三锋合击' ? seq.delayMs - projectile.delayMs
          : full || name === '原地施法' ? seq.delayMs : 0;
        return { seq, start, moving,
          origin: adjacent ? sideOffset : atSource ? -travel / 2 : full ? travel / 2 + offsetX : 0,
          originY: atSource ? -rise / 2 : full ? rise / 2 - offsetY : 0,
          angle: seq.inheritFlightAngle || seq.fitToEndpoints ? arrivalAngle : moving && item.previewDisplacement && seq.alignToPath !== false ? Math.atan2(rise, travel) : flight ? item.angle * Math.PI / 180 : -(seq.angleDegrees ?? 0) * Math.PI / 180 };
      });
      duration = Math.max(...tracks.map(track => track.start + track.seq.durationMs));
      elapsed = 0;
    },
    fit() {
      if (item.previewBounds) {
        this.bounds = item.previewBounds;
        return;
      }
      if (this.animation === '原地施法' && item.previewFrameExtent > 0) {
        this.bounds = { x: 0, y: 0, width: item.previewFrameExtent, height: item.previewFrameExtent };
        return;
      }
      let left = Infinity, right = -Infinity, bottom = Infinity, top = -Infinity;
      for (const track of tracks) {
        const count = track.seq.frameCount;
        for (let frame = 0; frame < count; frame++) {
          for (const progress of [frame / count, (frame + 1) / count]) {
            const { vertices } = quad(track, frame, progress);
            for (let i = 0; i < vertices.length; i += 2) {
              left = Math.min(left, vertices[i]); right = Math.max(right, vertices[i]);
              bottom = Math.min(bottom, vertices[i + 1]); top = Math.max(top, vertices[i + 1]);
            }
          }
        }
      }
      const entry = tracks.find(track => track.moving);
      const aboveTop = item.originAboveTop ?? item.previewOriginAboveTop;
      const sceneTop = entry && aboveTop > 0 ? entry.originY - aboveTop : null;
      if (sceneTop !== null) top = sceneTop;
      this.bounds = { x: (left + right) / 2, y: (bottom + top) / 2, width: right - left, height: top - bottom, sceneTop };
    },
    advance(seconds) { elapsed = (elapsed + seconds * 1000) % duration; },
    geometry(emit) {
      for (const track of tracks) {
        const progress = (elapsed - track.start) / track.seq.durationMs;
        if (blendMs && track.moving && this.animation === '完整演示' && progress >= 1) {
          const age = elapsed - item.sequences.impact.delayMs;
          if (age >= 0 && age < blendMs) {
            const landed = quad(track, track.seq.frameCount - 1, 1);
            landed.color = [1, 1, 1, 1 - age / blendMs];
            emit(landed);
          }
        }
        if (progress >= 0 && progress < 1) {
          const frame = track.seq.holdMs ? Math.min(track.seq.frameCount - 1, Math.floor((elapsed - track.start) * track.seq.fps / 1000))
            : Math.floor(progress * track.seq.frameCount);
          emit(quad(track, frame, progress));
        }
      }
    }
  };
  effect.reset(); effect.fit();
  return effect;
}
