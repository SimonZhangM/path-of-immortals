"""Prepare a narrowly scoped reset; apply only after the Godot copy check passes."""
import argparse
import hashlib
import json
import os
import tempfile
from datetime import datetime
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
WORK = ROOT / 'artifacts' / 'qingshihewan-golden-reset'


def digest(data):
    return hashlib.sha256(data).hexdigest()


def read(path):
    return json.loads(path.read_text(encoding='utf-8-sig'))


def write(path, data):
    path.write_text(json.dumps(data, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')


def make_candidate(original):
    before = json.loads(original.decode('utf-8-sig'))
    if not isinstance(before, dict) or before.get("is_test_save") is not True:
        raise ValueError("Only an explicitly marked test save can be reset")
    after = json.loads(json.dumps(before))
    rules = read(ROOT / 'data/cultivation_growth.json')
    realm = next(i for i, row in enumerate(rules['realms']) if row['id'] == 'golden_core')
    board = next(read(path) for path in (ROOT / 'data/boards').glob('*.json') if read(path)['id'] == before['board_id'])
    limits = {key: rules['realms'][realm]['base'][i] + board.get('resource_bonuses', {}).get(key, 0)
              for i, key in enumerate(('hp', 'stamina', 'spirit'))}
    growth = after['growth']
    growth['realm'], growth['layer'] = realm, 1
    if growth['progress'] >= rules['realms'][realm]['upgrade'] * 100 or 'breakthrough_attempt' in growth:
        raise ValueError("Resolve existing progress or breakthrough first")
    for key, limit in limits.items():
        growth['resources'][key] = min(growth['resources'][key], limit * 100)
    encounters = sorted(row['id'] for row in (read(path) for path in (ROOT / 'data/map_events').glob('*.json'))
                        if row.get('type') == 'encounter' and row.get('point_id', '').startswith('base.map.quyu.qingshihewan.point.'))
    if len(encounters) != 11 or len(set(encounters)) != 11:
        raise ValueError("Expected eleven distinct river encounters")
    removed = {key: after.get('encounter_cooldowns', {}).pop(key) for key in encounters if key in after.get('encounter_cooldowns', {})}
    for key in before:
        if key not in ('growth', 'encounter_cooldowns') and before[key] != after[key]:
            raise ValueError(f'Unexpected change: {key}')
    for key in before['growth']:
        if key not in ('realm', 'layer', 'resources') and before['growth'][key] != after['growth'][key]:
            raise ValueError(f'Unexpected change: growth.{key}')
    candidate = (json.dumps(after, ensure_ascii=False, indent=2) + '\n').encode('utf-8')
    return candidate, {
        'encounters': encounters, 'removed_cooldowns': removed,
        'maxima': limits, 'cultivation_required': rules['realms'][realm]['upgrade'],
        'lifespan': rules['realms'][realm]['lifespan']
    }


def prepare(source):
    original = source.read_bytes()
    candidate, details = make_candidate(original)
    WORK.mkdir(parents=True, exist_ok=True)
    work = Path(tempfile.mkdtemp(prefix="plan-", dir=WORK))
    (work / 'before.json').write_bytes(original)
    (work / 'candidate.json').write_bytes(candidate)
    plan = {'source': str(source), 'before_sha256': digest(original),
            'candidate_sha256': digest(candidate), **details}
    write(work / 'plan.json', plan)
    print(json.dumps({'work': str(work), **plan}, ensure_ascii=True))


def apply(source, work):
    if work.parent != WORK.resolve() or not work.name.startswith("plan-"):
        raise ValueError("Select the plan directory printed by prepare")
    plan = read(work / 'plan.json')
    check = read(work / 'verified.json')
    if not isinstance(check, dict) or check.get('passed') is not True or plan['source'] != str(source):
        raise ValueError("Wrong source or verification did not pass")
    original = source.read_bytes()
    if digest(original) != plan['before_sha256'] or original != (work / 'before.json').read_bytes():
        raise ValueError("Save changed; prepare and verify again")
    candidate = (work / 'candidate.json').read_bytes()
    if not (digest(candidate) == check.get('candidate_sha256') == plan['candidate_sha256']):
        raise ValueError("Candidate does not match the verified plan")
    if candidate != make_candidate(original)[0]:
        raise ValueError("Reset no longer matches the source and current rules")
    if (work / 'applied.json').exists():
        raise ValueError("Plan already applied")

    backup = source.with_name(source.name + '.before-qingshi-golden-' + datetime.now().strftime('%Y%m%d-%H%M%S-%f') + '.bak')
    with backup.open('xb') as stream:
        stream.write(original)
        stream.flush()
        os.fsync(stream.fileno())
    if backup.read_bytes() != original:
        raise OSError("Could not verify backup")
    temporary = None
    try:
        with tempfile.NamedTemporaryFile(dir=source.parent, prefix='.qingshi-', delete=False) as stream:
            temporary = Path(stream.name)
            stream.write(candidate)
            stream.flush()
            os.fsync(stream.fileno())
        if temporary.read_bytes() != candidate or source.read_bytes() != original:
            raise ValueError("File changed before replace")
        os.replace(temporary, source)
    finally:
        if temporary is not None:
            temporary.unlink(missing_ok=True)
    if source.read_bytes() != candidate:
        raise OSError(f"Could not verify replaced save. Backup: {backup}")
    write(work / 'applied.json', {'source': str(source), 'backup': str(backup), 'sha256': digest(candidate)})
    print('APPLIED; backup: ' + str(backup))


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--source', type=Path, required=True, help='Explicit test save copy, with the game closed')
    parser.add_argument('--apply', action='store_true')
    parser.add_argument('--work', type=Path, help='Prepared plan folder containing verified.json')
    options = parser.parse_args()
    if options.apply != (options.work is not None):
        parser.error("--apply and --work must be used together")
    try:
        source = options.source.resolve(strict=True)
        if options.apply:
            apply(source, options.work.resolve(strict=True))
        else:
            prepare(source)
    except (OSError, ValueError, KeyError, TypeError, StopIteration) as error:
        parser.exit(1, f"Reset failed: {error}\n")
