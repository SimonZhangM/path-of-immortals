from pathlib import Path
import sys,json,hashlib,shutil,argparse
import numpy as np
from PIL import Image,ImageDraw
ROOT=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT/'tmp/animation-deps'))
import cv2
def extract(gender,name,level=1,out=None):
    src=Path('C:/Users/Administrator/Downloads')/name
    level_part='' if level==1 else f'level{level}-'
    if out is None:
        out=ROOT/f'output/animations/doubao-{gender}-{level_part}idle-20261201-v01'
    out.mkdir(exist_ok=True)
    (out/'.gdignore').touch()
    for folder in ['original_frames','transparent_frames','review']:(out/folder).mkdir(exist_ok=True)
    dest=out/'source.mp4'
    if not dest.exists():shutil.copyfile(src,dest)
    digest=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
    assert digest(src)==digest(dest)
    cap=cv2.VideoCapture(str(dest));assert cap.isOpened()
    count=int(cap.get(cv2.CAP_PROP_FRAME_COUNT));fps=cap.get(cv2.CAP_PROP_FPS)
    w,h=int(cap.get(cv2.CAP_PROP_FRAME_WIDTH)),int(cap.get(cv2.CAP_PROP_FRAME_HEIGHT))
    selection=sorted(set(round(i*(count-1)/5) for i in range(6)))
    board=Image.new('RGB',(1080,760),'#ddd');records=[]
    for i in range(count):
        ok,bgr=cap.read();assert ok
        rgb=cv2.cvtColor(bgr,cv2.COLOR_BGR2RGB)
        target=out/'original_frames'/f'frame-{i+1:04d}.png'
        if not target.exists():Image.fromarray(rgb).save(target)
        assert np.array_equal(np.array(Image.open(target)),rgb)
        records.append(dict(index=i+1,file=target.name,timestamp_ms=cap.get(cv2.CAP_PROP_POS_MSEC),sha256=digest(target)))
        if i in selection:
            j=selection.index(i);im=Image.fromarray(rgb);im.thumbnail((360,360))
            board.paste(im,(j%3*360,j//3*380));ImageDraw.Draw(board).text((j%3*360+6,j//3*380+360),f'{gender} {i+1}',fill='black')
    assert not cap.read()[0];cap.release()
    board.save(out/'review/original.jpg',quality=93)
    meta=dict(source_name=name,source_download_path=str(src),source_sha256=digest(src),width=w,height=h,fps=fps,frame_count=count,duration_ms=count*1000/fps,original_frames=records)
    (out/'processing.json').write_text(json.dumps(meta,ensure_ascii=False,indent=2),encoding='utf-8')
    print(gender,w,h,count,fps,meta['duration_ms'])

if __name__=='__main__':
    parser=argparse.ArgumentParser()
    parser.add_argument('--level',type=int,choices=[1,2],default=1)
    level=parser.parse_args().level
    for gender,prefix in [('male','男主'),('female','女主')]:
        extract(gender,prefix+('' if level==1 else str(level))+'站立.mp4',level)
