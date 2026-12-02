"""Key the two archived idle videos; retain all PNG frames and export full-frame GIFs."""
from pathlib import Path
import argparse,hashlib,json,sys
import numpy as np
from PIL import Image,ImageSequence,GifImagePlugin,ImageDraw

ROOT=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT/'tmp/animation-deps'))
import cv2

def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()

def nearest(mask):
    _,labels=cv2.distanceTransformWithLabels((~mask).astype(np.uint8),cv2.DIST_L2,5,labelType=cv2.DIST_LABEL_PIXEL)
    indices=np.flatnonzero(mask)
    assert len(indices)
    return indices[labels-1]

def matte(rgb,gender,cutoff=None):
    h,w=rgb.shape[:2]
    if not rgb.any():
        return np.zeros((h,w,4),np.uint8),np.zeros((h,w),bool),0
    source=rgb.astype(np.float32)
    excess=source[:,:,1]-(source[:,:,0]+source[:,:,2])*.5
    ratio=excess/np.maximum(source.max(2),1)
    if cutoff is None:cutoff=.28 if gender=='male' else .20
    loose=(ratio<cutoff).astype(np.uint8)
    count,labels,stats,_=cv2.connectedComponentsWithStats(loose,8)
    assert count>1
    largest=1+np.argmax(stats[1:,cv2.CC_STAT_AREA])
    subject=labels==largest
    # Floating corner watermarks are disconnected from the character. Keep
    # only this subject support, including its hair and ribbon silhouette.
    foreground=(excess<=1)&subject
    background=(ratio>=cutoff)&(excess>10)
    near_f=nearest(foreground)
    near_b=nearest(background)
    flat_e=excess.ravel()
    alpha=np.clip((flat_e[near_b]-excess)/np.maximum(1,flat_e[near_b]-flat_e[near_f]),0,1)
    rolloff=np.clip((cutoff-ratio)/.07,0,1)
    alpha*=rolloff*rolloff*(3-2*rolloff)
    alpha[excess<=1]=1
    alpha[~subject]=0
    color=source.copy()
    contaminated=(excess>1)&subject
    unmixed=np.maximum(alpha,.12)
    bg=source.reshape(-1,3)[near_b]
    unmix=np.clip((source-(1-unmixed[:,:,None])*bg)/unmixed[:,:,None],0,255)
    unmix[:,:,1]=np.minimum(unmix[:,:,1],np.maximum(unmix[:,:,0],unmix[:,:,2])+1)
    color[contaminated]=unmix[contaminated]
    a=np.rint(alpha*255).astype(np.uint8)
    color=np.rint(color).astype(np.uint8)
    kernel=np.array([.135,.73,.135],np.float32)
    interior=cv2.erode((a==255).astype(np.uint8),np.ones((3,3),np.uint8)).astype(bool)
    soft_a=cv2.sepFilter2D(a.astype(np.float32),-1,kernel,kernel)
    premul=color.astype(np.float32)*(a[:,:,None]/255)
    soft_rgb=cv2.sepFilter2D(premul,-1,kernel,kernel)/np.maximum(soft_a[:,:,None]/255,1e-6)
    result=np.dstack((np.clip(np.rint(soft_rgb),0,255).astype(np.uint8),np.rint(soft_a).astype(np.uint8)))
    result[interior,:3]=color[interior]
    result[interior,3]=255
    result[result[:,:,3]<=5]=0
    guard=cv2.dilate((a>=128).astype(np.uint8),np.ones((3,3),np.uint8)).astype(bool)
    unchanged=interior&(excess<=1)
    assert np.array_equal(result[unchanged,:3],rgb[unchanged])
    # Both corner positions are used by the moving watermark in these videos.
    assert not result[:65,:120,3].any()
    assert not result[660:,585:,3].any()
    return result,guard,int(unchanged.sum())

def process(gender,level=1,out=None,action='idle',cutoff=None):
    level_part='' if level==1 else f'level{level}-'
    if out is None:
        out=ROOT/f'output/animations/doubao-{gender}-{level_part}idle-20261201-v01'
    meta=json.loads((out/'processing.json').read_text(encoding='utf-8'))
    arrays,visible,records=[],[],[]
    playback_indices=[]
    if cutoff is None:
        cutoff=.28 if level==2 or gender=='male' else .20
    h,w=meta['height'],meta['width']
    thresholds=np.tile(np.array([[.30,.566667],[.70,.433333]])*255,((h+1)//2,(w+1)//2))[:h,:w]
    for i,item in enumerate(meta['original_frames']):
        source=out/'original_frames'/item['file']
        assert sha(source)==item['sha256']
        rgb=np.asarray(Image.open(source))
        rgba,guard,unchanged=matte(rgb,gender,cutoff)
        target=out/'transparent_frames'/item['file']
        Image.fromarray(rgba).save(target)
        assert np.array_equal(np.asarray(Image.open(target)),rgba)
        alpha=rgba[:,:,3]
        box=Image.fromarray(alpha).point(lambda a:255 if a>=128 else 0).getbbox()
        black=not rgb.any()
        records.append(dict(file=target.name,sha256=sha(target),bbox_alpha_128=box,empty_source_black=black,
                            soft_edge_pixels=int(((alpha>0)&(alpha<255)).sum()),unchanged_interior_pixels=unchanged))
        if not black:
            assert box is not None
            playback_indices.append(i+1)
            arrays.append(rgba)
            visible.append((alpha>=thresholds)&guard)
    # Preserve all original/transparent PNGs, but do not play the source's
    # trailing all-black padding as disappearing characters in GIF/game.
    assert playback_indices==list(range(1,len(playback_indices)+1))
    sample=np.concatenate([a[v,:3][::6] for a,v in zip(arrays,visible)])
    quant=Image.fromarray(sample.reshape(-1,1,3)).quantize(colors=255,method=Image.Quantize.MEDIANCUT)
    colors=quant.getpalette()[:765];colors+=colors[-3:]
    palette=Image.new('P',(1,1));palette.putpalette(colors)
    frames=[]
    for a,v in zip(arrays,visible):
        idx=np.asarray(Image.fromarray(a[:,:,:3]).quantize(palette=palette,dither=Image.Dither.NONE)).copy()
        idx[idx==255]=254;idx[~v]=255
        frame=Image.fromarray(idx).convert('P');frame.putpalette(colors);frames.append(frame)
    count=len(frames)
    ticks=[round(i*100/meta['fps']) for i in range(count+1)]
    durations=[10*(b-a) for a,b in zip(ticks,ticks[1:])]
    target=out/f'{gender}-{level_part}{action}-transparent.gif'
    with target.open('wb') as stream:
        for block in GifImagePlugin._get_global_header(frames[0],{'loop':0,'transparency':255,'background':255}):stream.write(block)
        for frame,duration in zip(frames,durations):
            GifImagePlugin._write_frame_data(stream,frame,(0,0),{'duration':duration,'disposal':2,'transparency':255})
        stream.write(b';')
    selection=sorted(set(round(i*(count-1)/5) for i in range(6)))
    boards={name:Image.new('RGB',(1080,760),bg) for name,bg in [('light','#eee9df'),('dark','#252c35')]}
    with Image.open(target) as gif:
        assert gif.n_frames==count and gif.info['loop']==0
        for i,frame in enumerate(ImageSequence.Iterator(gif)):
            actual=np.asarray(frame.convert('RGBA'));v=visible[i]
            assert np.array_equal(actual[:,:,3]>0,v)
            assert np.array_equal(actual[:,:,:3][v],np.asarray(frames[i].convert('RGB'))[v])
            assert frame.info['duration']==durations[i] and frame.disposal_method==2 and frame.dispose_extent==(0,0,w,h)
            if i in selection:
                j=selection.index(i)
                # Review source RGBA on both backgrounds; GIF is checked above.
                im=Image.fromarray(arrays[i]);im.thumbnail((360,360))
                for name,board in boards.items():
                    board.paste(im,(j%3*360,j//3*380),im)
                    ImageDraw.Draw(board).text((j%3*360+6,j//3*380+360),f'{gender} PNG {i+1}',fill='white' if name=='dark' else 'black')
    for name,board in boards.items():board.save(out/f'review/transparent-{name}.jpg',quality=95)
    # Full-resolution detail comparison and the actual GIF preview on dark.
    review=Image.new('RGB',(1440,720),'#252c35')
    png=Image.fromarray(arrays[0]);review.paste(png,(0,0),png)
    with Image.open(target) as gif:
        im=gif.convert('RGBA');review.paste(im,(720,0),im)
    review.save(out/'review/png-gif-first.jpg',quality=95)
    assert sha(out/'source.mp4')==meta['source_sha256']==sha(Path(meta['source_download_path']))
    meta.update(transparent_frames=records,playback_source_indices=playback_indices,
        excluded_black_source_indices=[i+1 for i,r in enumerate(records) if r['empty_source_black']],
        matting_parameters=dict(ratio_cutoff=cutoff,foreground_excess=1,rolloff=.07,
            feather_kernel=[.135,.73,.135],watermarks='Disconnected components removed, including moving upper-left and lower-right marks',
            shadow='Green-tinted floor shadows removed with chroma background'),
        gif=dict(file=target.name,sha256=sha(target),frame_count=count,durations_ms=durations,duration_ms=sum(durations),loop='infinite',disposal=2,full_canvas_frames=True),
        validation=dict(all_source_png_frames_and_duplicates_retained=True,all_original_hashes_unchanged=True,all_gif_pixels_and_timing_verified=True,only_trailing_source_black_frames_excluded_from_playback=True))
    (out/'processing.json').write_text(json.dumps(meta,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
    print(gender,'playback_frames',count,'source_frames',len(records),'duration_ms',sum(durations),'soft_edge_min',min(f['soft_edge_pixels'] for f in records if not f['empty_source_black']),flush=True)

if __name__=='__main__':
    parser=argparse.ArgumentParser()
    parser.add_argument('genders',nargs='*',choices=['male','female'])
    parser.add_argument('--level',type=int,choices=[1,2],default=1)
    args=parser.parse_args()
    for gender in args.genders or ['male','female']:process(gender,args.level)
