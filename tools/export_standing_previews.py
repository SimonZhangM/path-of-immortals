"""Export the approved idle frames to standard H.264 MP4 with a green background."""
from pathlib import Path
import argparse
import hashlib
import json
import subprocess
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
OUTPUT = ROOT / 'output/animations/standing-mp4-20261130'


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--ffmpeg', type=Path, default=ROOT/'tmp/animation-deps/ffmpeg.exe')
    args = parser.parse_args()
    OUTPUT.mkdir(parents=True, exist_ok=True)
    (OUTPUT/'.gdignore').touch()
    male = ROOT/'output/animations/standing-ribbon-v02-compatible-source'
    female = ROOT/'output/animations/female-standing-v01-source'
    timing = json.loads((male/'processing.json').read_text(encoding='utf-8'))['durations_ms']
    profiles = [
        ('male', male, 50, [ms//20 for ms in timing], '男性站立_6秒_绿幕.mp4'),
        ('female', female, 30, [1]*150, '女性站立_30fps_5秒_绿幕.mp4'),
    ]
    records = {}
    for gender,source,fps,repeats,name in profiles:
        files = sorted((source/'transparent_frames').glob('*.png'))
        assert len(files)==len(repeats)
        target = OUTPUT/name
        command = [str(args.ffmpeg),'-hide_banner','-loglevel','error','-y',
                   '-f','rawvideo','-pixel_format','rgb24','-video_size','512x512',
                   '-framerate',str(fps),'-i','pipe:0','-an','-c:v','libx264',
                   '-preset','slow','-crf','12','-pix_fmt','yuv420p','-movflags','+faststart',str(target)]
        with (OUTPUT/(gender+'-encode.log')).open('wb') as log:
            process = subprocess.Popen(command,stdin=subprocess.PIPE,stderr=log)
            for file,repeat in zip(files,repeats):
                image = Image.open(file).convert('RGBA')
                assert image.size==(512,512)
                green = Image.new('RGBA',image.size,(0,255,0,255))
                rgb = Image.alpha_composite(green,image).convert('RGB').tobytes()
                for _ in range(repeat): process.stdin.write(rgb)
            process.stdin.close()
            assert process.wait()==0
        # Decode the entire video, count actual RGB frames and inspect first frame.
        decode = subprocess.run([str(args.ffmpeg),'-v','error','-i',str(target),'-f','rawvideo',
                                 '-pix_fmt','rgb24','pipe:1'],capture_output=True,check=True)
        assert not decode.stderr
        assert len(decode.stdout)==sum(repeats)*512*512*3
        Image.frombytes('RGB',(512,512),decode.stdout[:512*512*3]).save(OUTPUT/(gender+'-decoded-first.png'))
        records[gender] = dict(file=name,source=str(source.relative_to(ROOT)),source_frames=len(files),
            encoded_frames=sum(repeats),fps=fps,seconds=sum(repeats)/fps,size=[512,512],
            background_rgb=[0,255,0],codec='H.264 / yuv420p',audio=False,
            note='Male uses repeated 20 ms ticks to preserve the two 20 ms frames and all 40 ms frames exactly; no interpolation.',
            sha256=hashlib.sha256(target.read_bytes()).hexdigest(),decoded_all_frames=True)
        print(json.dumps(records[gender],ensure_ascii=False),flush=True)
    (OUTPUT/'export.json').write_text(json.dumps(records,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')


if __name__=='__main__':
    main()
