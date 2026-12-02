"""Pack approved PNG animation frames losslessly; size them against male map art."""
from pathlib import Path
import hashlib
import json
import math
import re
from statistics import median
from PIL import Image, ImageChops

ROOT = Path(__file__).resolve().parents[1]
OUTPUT = ROOT / 'output/animations/female-map-adoption-20261130'
PROFILES = {
    'idle': ('female-standing-v01-source', 150, 30.0, 278),
    'walk': ('doubao-female-walk-20261130-v01', 46, 35.0, 385),
    'run': ('doubao-female-run-20261130-v01', 20, 35.0, 355),
}


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def visible_box(frame, threshold=128):
    return frame.getchannel('A').point(lambda a: 255 if a >= threshold else 0).getbbox()


def build_legacy_archive():
    OUTPUT.mkdir(parents=True, exist_ok=True)
    config_path = ROOT / 'data/maps/player.json'
    text = config_path.read_text(encoding='utf-8')
    config = json.loads(text)
    entries, records = {}, {}
    for action, (folder, count, fps, foot_x) in PROFILES.items():
        source = ROOT / 'output/animations' / folder
        source_meta = json.loads((source / 'processing.json').read_text(encoding='utf-8'))
        expected = {f['file']: f['sha256'] for f in source_meta['transparent_frames']}
        files = sorted((source / 'transparent_frames').glob('*.png'))
        assert len(files) == count
        images, original_hashes, opaque_boxes, alpha_boxes = [], [], [], []
        unique, order, lookup = [], [], {}
        for file in files:
            assert sha(file) == expected[file.name]
            im = Image.open(file).convert('RGBA')
            images.append(im)
            original_hashes.append(sha(file))
            opaque_boxes.append(visible_box(im))
            alpha_boxes.append(visible_box(im, 1))
            pixel_hash = hashlib.sha256(im.tobytes()).hexdigest()
            if pixel_hash not in lookup:
                lookup[pixel_hash] = len(unique) + 1
                unique.append(im)
            order.append(lookup[pixel_hash])
        xmin = min(b[0] for b in alpha_boxes)
        ymin = min(b[1] for b in alpha_boxes)
        xmax = max(b[2] for b in alpha_boxes)
        ymax = max(b[3] for b in alpha_boxes)
        # One fixed crop per action; symmetric transparent padding places the
        # authored foot pivot on the cell centre for both facing directions.
        half_width = math.ceil((max(foot_x - xmin, xmax - foot_x) + 8) / 2) * 2
        w = half_width * 2
        top = ymin - 8
        h = math.ceil((ymax - ymin + 16) / 4) * 4
        crop = [foot_x - half_width, top, foot_x + half_width, top + h]
        ground = max(b[3] for b in opaque_boxes)
        visible_height = float(median([b[3] - b[1] for b in opaque_boxes]))
        male = config['animations'][action]
        male_path = ROOT / male['texture'].removeprefix('res://')
        male_sheet = Image.open(male_path).convert('RGBA')
        male_heights = []
        for index in male.get('frame_order', range(1, male['frames'] + 1)):
            x, y, mw, mh = male['frame_regions'][index - 1]
            box = visible_box(male_sheet.crop((x, y, x + mw, y + mh)))
            male_heights.append(box[3] - box[1])
        male_scale = male['display_frame_height'] / male['frame_size'][1]
        target_visible_height = float(median(male_heights)) * male_scale
        scale = target_visible_height / visible_height
        columns = min(range(1, len(unique) + 1), key=lambda c: (
            max(c*w, math.ceil(len(unique)/c)*h), c*math.ceil(len(unique)/c)))
        rows = math.ceil(len(unique) / columns)
        atlas = Image.new('RGBA', (columns*w, rows*h))
        regions = []
        for i, im in enumerate(unique):
            x, y = i % columns * w, i // columns * h
            atlas.paste(im.crop(crop), (x, y))
            regions.append([x, y, w, h])
        name = f'player-female-{action}-{count}'
        png_path = OUTPUT / f'{name}.png'
        texture_path = ROOT / 'assets' / f'{name}.webp'
        atlas.save(png_path)
        atlas.save(texture_path, lossless=True, exact=True, method=6)
        decoded = Image.open(texture_path).convert('RGBA')
        assert ImageChops.difference(atlas, decoded).getbbox(alpha_only=False) is None
        for im, frame_index in zip(images, order):
            x, y, cw, ch = regions[frame_index - 1]
            assert ImageChops.difference(im.crop(crop), decoded.crop((x, y, x+cw, y+ch))).getbbox(alpha_only=False) is None
        entries[action] = {
            'texture': 'res://assets/' + texture_path.name, 'frames': count,
            'sheet_frames': len(unique), 'fps': fps, 'frame_size': [w, h],
            'frame_regions': regions, 'frame_order': order,
            'feet_offset': [0, h/2 - (ground-top)],
            'display_frame_height': scale*h,
        }
        sidecar = texture_path.with_suffix('.webp.import')
        if not sidecar.exists():
            template = (ROOT / 'assets/stand16-spritesheet-4x4.webp.import').read_text(encoding='utf-8')
            template = re.sub(r'^uid=.*\n', '', template, flags=re.MULTILINE)
            template = template.replace('stand16-spritesheet-4x4.webp', texture_path.name)
            template = template.replace('98fc695d0326e18c4a2bb9eeb75c8e6c', hashlib.md5(entries[action]['texture'].encode()).hexdigest())
            sidecar.write_text(template, encoding='utf-8')
        records[action] = {
            'source_directory': str(source.relative_to(ROOT)),
            'source_frame_sha256': original_hashes,
            'frame_count': count, 'unique_frames': len(unique), 'fps': fps,
            'crop_rect_xyxy': crop, 'source_foot_anchor': [foot_x, ground],
            'frame_size': [w, h], 'atlas_size': list(atlas.size), 'columns': columns, 'rows': rows,
            'source_median_visible_height': visible_height,
            'male_reference_texture': male['texture'], 'male_reference_sha256': sha(male_path),
            'male_median_visible_height': float(median(male_heights)),
            'target_visible_height_map_pixels': target_visible_height,
            'action_scale': scale, 'png_sha256': sha(png_path), 'webp_sha256': sha(texture_path),
            'texture': entries[action]['texture'], 'configuration': entries[action],
            'verification': 'Every packed RGBA pixel equals the fixed source PNG crop; all nonzero alpha retained; original frame order and timing retained, identical frames reused.',
        }
        print(json.dumps({'action': action, 'frames': count, 'unique': len(unique), 'atlas': list(atlas.size), 'visible_height': target_visible_height, 'webp_bytes': texture_path.stat().st_size}), flush=True)
    # Preserve the existing male configuration verbatim when first adding the
    # female variant. On rebuild, replace only the existing variant section.
    marker = ',\n  "animations_by_gender": '
    base = text.split(marker)[0] if marker in text else text.rstrip()[:-1].rstrip()
    female_text = '{\n    "female": {\n' + ',\n'.join(
        '      ' + json.dumps(action) + ': ' + json.dumps(entry, ensure_ascii=False)
        for action, entry in entries.items()) + '\n    }\n  }'
    next_text = base + marker + female_text + '\n}\n'
    parsed = json.loads(next_text)
    assert parsed['animations'] == config['animations']
    config_path.write_text(next_text, encoding='utf-8')
    (OUTPUT / 'adoption.json').write_text(json.dumps(records, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')


def build():
    from build_player_level_atlases import build as build_current
    build_current()


if __name__ == '__main__':
    build()
