"""Rebuild the fixed ID set covered by the 2026 answer and link audit fixtures."""
from pathlib import Path
import json


def prior_questions(current):
    before = {key: q for key, q in current.items() if q['no'] <= 40}
    for record in json.loads(Path(__file__).with_name('superseded_20261221.json').read_bytes()):
        q = record['question']
        key = f"{record['round']}-{q['no']}"
        if key in current:
            raise ValueError(f'引退した設問の保存番号が再使用されています {key}')
        before[key] = q
    return before
