"""Package approved male art with preserved pixels/order and configured playback rates."""
from pathlib import Path
from statistics import median
import hashlib
import json
import math
import re
from PIL import Image, ImageChops, ImageSequence
from build_female_player_atlases import sha, visible_box

ROOT = Path(__file__).resolve().parents[1]
OUTPUT = ROOT / 'output/animations/male-map-adoption-20261130'
PROFILES = {
    'idle': ('standing-ribbon-v02-compatible-source', 151, 25.0, 282),
    'walk': ('doubao-male-walk-20261130-v02', 38, 45.0, 385),
    'run': ('doubao-protagonist-run-20261130-v01', 22, 35.0, 376),
}


def compact_config(value, depth=0):
    if not isinstance(value, dict) or 'texture' in value:
        return json.dumps(value, ensure_ascii=False)
    pad = '  ' * (depth+1)
    return '{\n' + ',\n'.join(pad+json.dumps(k)+': '+compact_config(v,depth+1)
                            for k,v in value.items()) + '\n' + '  '*depth + '}'


def build_legacy_archive():
    OUTPUT.mkdir(parents=True, exist_ok=True)
    (OUTPUT / '.gdignore').touch()
    config_path = ROOT / 'data/maps/player.json'
    config = json.loads(config_path.read_text(encoding='utf-8'))
    backup = OUTPUT / 'player-before.json'
    if not backup.exists():
        backup.write_bytes(config_path.read_bytes())
    previous = json.loads(backup.read_text(encoding='utf-8'))
    baseline = previous['animations']['idle']
    assert baseline['texture'] == 'res://assets/stand16-spritesheet-4x4.webp'
    reference = ROOT / baseline['texture'].removeprefix('res://')
    ref_image = Image.open(reference).convert('RGBA')
    ref_boxes = [visible_box(ref_image.crop((x, y, x+w, y+h))) for x,y,w,h in baseline['frame_regions']]
    target = median(b[3]-b[1] for b in ref_boxes)*baseline['display_frame_height']/baseline['frame_size'][1]

    # Original idle PNG work directory is empty: decode the approved full-frame
    # GIF without claiming to restore alpha or colors lost before GIF encoding.
    gif_path = ROOT / 'output/animations/standing-ribbon-v02-compatible.gif'
    idle_source = ROOT / 'output/animations/standing-ribbon-v02-compatible-source'
    idle_frames = idle_source / 'transparent_frames'
    idle_frames.mkdir(exist_ok=True)
    (idle_frames / '.gdignore').touch()
    meta = json.loads((idle_source / 'processing.json').read_text(encoding='utf-8'))
    assert sha(gif_path) == meta['output_sha256']
    durations_ms = []
    with Image.open(gif_path) as gif:
        for i, frame in enumerate(ImageSequence.Iterator(gif)):
            png = idle_frames / f'frame-{i+1:04d}.png'
            rgba = frame.convert('RGBA')
            if not png.exists(): rgba.save(png)
            assert ImageChops.difference(Image.open(png).convert('RGBA'), rgba).getbbox(alpha_only=False) is None
            durations_ms.append(frame.info['duration'])
    assert durations_ms == meta['durations_ms']

    records = {}
    for action, (folder, count, fps, foot_x) in PROFILES.items():
        source = ROOT / 'output/animations' / folder
        files = sorted((source / 'transparent_frames').glob('*.png'))
        assert len(files) == count
        hashes = [sha(f) for f in files]
        if action != 'idle':
            meta = json.loads((source / 'processing.json').read_text(encoding='utf-8'))
            expected = {f['file']:f['sha256'] for f in meta['transparent_frames']}
            assert all(sha(f) == expected[f.name] for f in files)
        images = [Image.open(f).convert('RGBA') for f in files]
        boxes = [visible_box(im) for im in images]
        bounds = [visible_box(im, 1) for im in images]
        xmin, ymin = min(b[0] for b in bounds), min(b[1] for b in bounds)
        xmax, ymax = max(b[2] for b in bounds), max(b[3] for b in bounds)
        half_width = math.ceil((max(foot_x-xmin, xmax-foot_x)+8)/2)*2
        w, top = half_width*2, ymin-8
        h = math.ceil((ymax-ymin+16)/4)*4
        crop = [foot_x-half_width, top, foot_x+half_width, top+h]
        ground = max(b[3] for b in boxes)
        visible_height = median(b[3]-b[1] for b in boxes)
        unique, order, lookup = [], [], {}
        for im in images:
            key = hashlib.sha256(im.tobytes()).hexdigest()
            if key not in lookup:
                lookup[key] = len(unique)+1
                unique.append(im)
            order.append(lookup[key])
        columns = min(range(1,len(unique)+1),key=lambda c:(max(c*w,math.ceil(len(unique)/c)*h),c*math.ceil(len(unique)/c)))
        rows = math.ceil(len(unique)/columns)
        atlas = Image.new('RGBA',(columns*w,rows*h))
        regions = []
        for i,im in enumerate(unique):
            x,y = i%columns*w,i//columns*h
            atlas.paste(im.crop(crop),(x,y))
            regions.append([x,y,w,h])
        name = f'player-male-{action}-{count}'
        png = OUTPUT / (name+'.png')
        webp = ROOT / 'assets' / (name+'.webp')
        atlas.save(png)
        atlas.save(webp,lossless=True,exact=True,method=6)
        decoded = Image.open(webp).convert('RGBA')
        assert ImageChops.difference(atlas,decoded).getbbox(alpha_only=False) is None
        for im,index in zip(images,order):
            x,y,cw,ch = regions[index-1]
            assert ImageChops.difference(im.crop(crop),decoded.crop((x,y,x+cw,y+ch))).getbbox(alpha_only=False) is None
        entry = dict(texture='res://assets/'+webp.name,frames=count,sheet_frames=len(unique),fps=fps,
                     frame_size=[w,h],frame_regions=regions,frame_order=order,
                     feet_offset=[0,h/2-(ground-top)],display_frame_height=h*target/visible_height)
        if action == 'idle': entry['frame_durations'] = [ms*fps/1000 for ms in durations_ms]
        sidecar = webp.with_suffix('.webp.import')
        if not sidecar.exists():
            template = reference.with_suffix('.webp.import').read_text(encoding='utf-8')
            template = re.sub(r'^uid=.*\n','',template,flags=re.MULTILINE)
            template = template.replace(reference.name,webp.name)
            template = re.sub(r'(?<=\.webp-)[a-f0-9]{32}',hashlib.md5(entry['texture'].encode()).hexdigest(),template)
            sidecar.write_text(template,encoding='utf-8')
        config['animations'][action] = entry
        records[action] = dict(source_directory=str(source.relative_to(ROOT)).replace('\\','/'),
            source_frame_sha256=hashes,frame_count=count,unique_frames=len(unique),fps=fps,
            cycle_seconds=sum(durations_ms)/1000 if action=='idle' else count/fps,
            source_provenance='Approved GIF decoded to PNG; binary alpha retained' if action=='idle' else 'Original approved soft-alpha PNG frames',
            crop_rect_xyxy=crop,source_foot_anchor=[foot_x,ground],frame_size=[w,h],atlas_size=list(atlas.size),columns=columns,
            source_median_visible_height=visible_height,target_visible_height_map_pixels=target,action_scale=target/visible_height,
            reference_texture=baseline['texture'],reference_sha256=sha(reference),reference_configuration=baseline,
            png_sha256=sha(png),webp_sha256=sha(webp),configuration=entry,
            verification='All source SHA and every packed RGBA pixel verified; constant crop, all nonzero alpha retained; no per-frame normalization.')
        assert hashes == [sha(f) for f in files]
        print(json.dumps(dict(action=action,frames=count,unique=len(unique),atlas=atlas.size,height=target,seconds=records[action]['cycle_seconds'])),flush=True)

    # Preserve the earlier gender-size requirement against the common idle
    # reference. Female textures and source pixels require no changes.
    female_meta = json.loads((ROOT/'output/animations/female-map-adoption-20261130/adoption.json').read_text(encoding='utf-8'))
    for action,entry in config['animations_by_gender']['female'].items():
        entry['display_frame_height'] = entry['frame_size'][1]*target/female_meta[action]['source_median_visible_height']
    config['animations_by_gender']['female']['idle']['fps'] = 30.0
    config_path.write_text(compact_config(config)+'\n',encoding='utf-8')
    (OUTPUT/'adoption.json').write_text(json.dumps(records,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')


def build():
    from build_player_level_atlases import build as build_current
    build_current()


if __name__ == '__main__':
    build()
