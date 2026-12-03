"""Archive and pack a supplied Qi-stage movement animation from its source frames."""
import argparse
import json

from build_male_player_atlases import compact_config
from build_player_level_atlases import ROOT, build_action_atlas
from extract_standing_videos_20261201 import extract
from process_standing_videos_20261201 import process

VIDEO_INPUTS = {
    ('male', 'walk'): ('男主2走路.mp4', .28, '20261202-v02'),
    ('male', 'run'): ('男主2跑步.mp4', .35, '20261203-v02'),
    ('female', 'walk'): ('女主2走路.mp4', .20, '20261202-v01'),
    ('female', 'run'): ('女主2跑步.mp4', .36, '20261202-v01'),
}


def build(action='walk', from_video=False, gender='male'):
    filename, cutoff, revision = VIDEO_INPUTS[gender, action]
    source = ROOT / f'output/animations/doubao-{gender}-level2-{action}-{revision}'
    if from_video:
        extract(gender, filename, 2, source)
        process(gender, 2, source, action, cutoff=cutoff)
    path = ROOT / 'data/maps/player.json'
    config = json.loads(path.read_text(encoding='utf-8'))
    fps = config['animations_by_level']['level2'][gender][action]['fps']
    entry, record = build_action_atlas(source, source, gender, 2, action, fps)
    # Reload after encoding so edits to other actions during packing are preserved.
    config = json.loads(path.read_text(encoding='utf-8'))
    config['animations_by_level']['level2'][gender][action] = entry
    (source / 'adoption.json').write_text(json.dumps(record, indent=2) + '\n', encoding='utf-8')
    path.write_text(compact_config(config) + '\n', encoding='utf-8')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--gender', choices=('male', 'female'), default='male')
    parser.add_argument('--action', choices=('walk', 'run'), default='walk')
    parser.add_argument('--from-video', action='store_true', help='Also re-extract and key the archived frames.')
    args = parser.parse_args()
    if (args.gender, args.action) not in VIDEO_INPUTS:
        parser.error('No source video configured for the selected character and action.')
    build(args.action, args.from_video, args.gender)


if __name__ == '__main__':
    main()
