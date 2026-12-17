"""Build current level1 idle atlases and name all six current textures by level."""
from pathlib import Path
from statistics import median
import hashlib,json,math,re,shutil
from PIL import Image,ImageChops
from build_female_player_atlases import sha,visible_box
from build_male_player_atlases import compact_config

ROOT=Path(__file__).resolve().parents[1]
OUT=ROOT/'output/animations/player-level1-adoption-20261201'
TARGET=95.0

def import_sidecar(texture):
    sidecar=texture.with_suffix('.webp.import')
    if sidecar.exists():return
    # Reuse a current animation's settings; retired artwork is not a build input.
    config=json.loads((ROOT/'data/maps/player.json').read_text(encoding='utf-8'))
    templates=[config['animations']['walk']['texture'],config['animations_by_gender']['female']['walk']['texture']]
    source=next((ROOT/p.removeprefix('res://') for p in templates
        if (ROOT/p.removeprefix('res://')).with_suffix('.webp.import').is_file()),None)
    if source is None:raise FileNotFoundError('Missing current player texture import settings')
    text=source.with_suffix('.webp.import').read_text(encoding='utf-8')
    text=re.sub(r'^uid=.*\n','',text,flags=re.MULTILINE).replace(source.name,texture.name)
    resource='res://assets/'+texture.name
    text=re.sub(r'(?<=\.webp-)[a-f0-9]{32}',hashlib.md5(resource.encode()).hexdigest(),text)
    sidecar.write_text(text,encoding='utf-8')

def build_idle(gender,level=1,output=None,foot_x=None):
    output=OUT if output is None else output
    level_part='' if level==1 else f'level{level}-'
    source=ROOT/f'output/animations/doubao-{gender}-{level_part}idle-20261201-v01'
    return build_action_atlas(source,output,gender,level,'idle',30.0,foot_x)

def build_action_atlas(source,output,gender,level,action,fps,foot_x=None):
    meta=json.loads((source/'processing.json').read_text(encoding='utf-8'))
    all_files=[source/'transparent_frames'/item['file'] for item in meta['transparent_frames']]
    assert all(sha(p)==item['sha256'] for p,item in zip(all_files,meta['transparent_frames']))
    playback=meta.get('playback_source_indices',list(range(1,len(all_files)+1)))
    close_idle = (gender, level, action) == ('female', 1, 'idle')
    if close_idle:
        # Source frames 102 and 103 hold the same pose. Move that hold to
        # the seam so both closing poses (104, 105) still play at 30 fps.
        assert playback == list(range(1, 106))
        playback = playback[:102] + [104, 105, 1]
    files=[all_files[i-1] for i in playback]
    images=[Image.open(p).convert('RGBA') for p in files]
    bounds=[visible_box(im,1) for im in images]
    opaque=[visible_box(im) for im in images]
    xmin,ymin=min(b[0] for b in bounds),min(b[1] for b in bounds)
    xmax,ymax=max(b[2] for b in bounds),max(b[3] for b in bounds)
    if foot_x is None:
        if level==1:foot_x=397 if gender=='male' else 393
        else:
            feet=[]
            for im,box in zip(images,opaque):
                alpha=im.getchannel('A').point(lambda a:255 if a>=128 else 0)
                foot=alpha.crop((0,int(box[3]-(box[3]-box[1])*.08),im.width,box[3])).getbbox()
                feet.append((foot[0]+foot[2])/2)
            foot_x=round(median(feet))
    half=math.ceil((max(foot_x-xmin,xmax-foot_x)+8)/2)*2
    w,h=half*2,math.ceil((ymax-ymin+16)/4)*4
    top=ymin-8
    crop=[foot_x-half,top,foot_x+half,top+h]
    ground=max(b[3] for b in opaque)
    visible_height=median(b[3]-b[1] for b in opaque)
    unique,lookup,order=[],{},[]
    for im in images:
        key=hashlib.sha256(im.tobytes()).hexdigest()
        if key not in lookup:
            lookup[key]=len(unique)+1
            unique.append(im)
        order.append(lookup[key])
    # A 676 px stride shifts sampled feet between rows when Godot halves the
    # atlas for mipmaps. Pad between rows, keeping the original crop and pivot.
    row_stride = math.ceil(h / 32) * 32 if close_idle else h
    columns=min(range(1,len(unique)+1),key=lambda c:(max(c*w,math.ceil(len(unique)/c)*row_stride),c*math.ceil(len(unique)/c)))
    rows=math.ceil(len(unique)/columns)
    atlas=Image.new('RGBA',(columns*w,rows*row_stride));regions=[]
    assert max(atlas.size)<=8192
    for i,im in enumerate(unique):
        x,y=i%columns*w,i//columns*row_stride
        atlas.paste(im.crop(crop),(x,y));regions.append([x,y,w,h])
    count=len(files);name=f'UI-player-{gender}-level{level}-{action}-{count}'
    png=output/(name+'.png');texture=ROOT/'assets'/(name+'.webp')
    atlas.save(png);atlas.save(texture,lossless=True,exact=True,method=6)
    decoded=Image.open(texture).convert('RGBA')
    assert ImageChops.difference(atlas,decoded).getbbox(alpha_only=False) is None
    for im,index in zip(images,order):
        x,y,cw,ch=regions[index-1]
        assert ImageChops.difference(im.crop(crop),decoded.crop((x,y,x+cw,y+ch))).getbbox(alpha_only=False) is None
    entry=dict(texture='res://assets/'+texture.name,frames=count,sheet_frames=len(unique),fps=fps,
        frame_size=[w,h],frame_regions=regions,frame_order=order,feet_offset=[0,h/2-(ground-top)],
        display_frame_height=h*TARGET/visible_height)
    import_sidecar(texture)
    record=dict(source_directory=str(source.relative_to(ROOT)).replace('\\','/'),source_frame_sha256=[sha(p) for p in files],
        source_median_visible_height=visible_height,target_visible_height_map_pixels=TARGET,
        source_foot_anchor=[foot_x,ground],crop_rect_xyxy=crop,action_scale=TARGET/visible_height,
        frame_count=count,unique_frames=len(unique),fps=fps,cycle_seconds=count/fps,
        source_frame_count=len(all_files),playback_source_indices=playback,
        excluded_black_source_indices=meta.get('excluded_black_source_indices',[]),
        all_source_frame_sha256=[sha(p) for p in all_files],
        frame_size=[w,h],atlas_size=list(atlas.size),png_sha256=sha(png),webp_sha256=sha(texture),
        configuration=entry,verification='All RGBA pixels equal fixed source crops; complete alpha, source hashes and ordered frames verified.')
    print(gender,count,atlas.size,'height',visible_height,'bytes',texture.stat().st_size,flush=True)
    return entry,record

def build():
    OUT.mkdir(exist_ok=True);(OUT/'.gdignore').touch()
    path=ROOT/'data/maps/player.json'
    config=json.loads(path.read_text(encoding='utf-8'))
    before=OUT/'player-before.json'
    if not before.exists():before.write_bytes(path.read_bytes())
    original=json.loads(before.read_text(encoding='utf-8'))
    records={}
    for gender in ['male','female']:
        group=config['animations'] if gender=='male' else config['animations_by_gender']['female']
        previous=original['animations'] if gender=='male' else original['animations_by_gender']['female']
        records[gender]={}
        group['idle'],records[gender]['idle']=build_idle(gender)
        old_meta_path=ROOT/f'output/animations/{gender}-map-adoption-20261130/adoption.json'
        old_meta=json.loads(old_meta_path.read_text(encoding='utf-8'))
        for action in ['walk','run']:
            entry=group[action]
            entry['fps']=45.0 if action=='walk' and gender=='male' else 35.0
            source=ROOT/previous[action]['texture'].removeprefix('res://')
            if not source.is_file():source=ROOT/entry['texture'].removeprefix('res://')
            assert sha(source)==old_meta[action]['webp_sha256'],'Approved motion texture changed; update its source metadata before rebuilding'
            name=f'UI-player-{gender}-level1-{action}-{entry["frames"]}'
            target=ROOT/'assets'/(name+'.webp')
            if source.resolve()!=target.resolve():shutil.copyfile(source,target)
            assert sha(source)==sha(target)
            # PNG atlases already exist: retain their exact bytes under current names.
            old_png=old_meta_path.parent/(Path(previous[action]['texture']).stem+'.png')
            png=OUT/(name+'.png');shutil.copyfile(old_png,png)
            assert sha(png)==sha(old_png)
            entry['texture']='res://assets/'+target.name
            import_sidecar(target)
            record=old_meta[action].copy()
            entry['display_frame_height'] = entry['frame_size'][1] * TARGET / record['source_median_visible_height']
            record.update(configuration=entry,fps=entry['fps'],cycle_seconds=entry['frames']/entry['fps'],
                target_visible_height_map_pixels=TARGET,
                action_scale=entry['display_frame_height']/entry['frame_size'][1],
                png_sha256=sha(png),webp_sha256=sha(target),renamed_from=previous[action]['texture'])
            records[gender][action]=record
    # Base animations are level1 for old saves. Future overrides can supply a
    # complete male/female action set at level2..level6 without renaming level1.
    config.setdefault('animations_by_level',{})
    path.write_text(compact_config(config)+'\n',encoding='utf-8')
    (OUT/'adoption.json').write_text(json.dumps(records,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')

if __name__=='__main__':build()
