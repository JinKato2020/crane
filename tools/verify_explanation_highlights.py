"""Check bundled statement fragments and corrections against each dated paper."""
import json
from pathlib import Path
import re

RESOURCES = Path(__file__).resolve().parents[1] / 'CraneExam' / 'Resources'
MARKERS = '①②③④⑤'
FALSE_NOTE = re.compile(r'([①②③④⑤ABCDE]) ×　(.+)')


def check_highlights(papers, guide):
    keywords = re.compile(guide['keywordPattern'])
    pairs = guide['corrections']
    used = set()
    total = errors = 0
    for exam in papers:
        for q in exam['questions']:
            total += 1
            summary, notes = q['explanation'].split('\n\n覚えよう！\n')
            assert summary.startswith('答え　' + MARKERS[q['answer'] - 1]), q['no']
            stems = {s[0]: s[2:] for s in q['text'].splitlines() if re.match('[ABCDE]　', s)}
            choices = dict(zip(MARKERS, q['choices']))
            marked = False
            for line in notes.splitlines():
                match = FALSE_NOTE.fullmatch(line)
                if not match:
                    marked |= bool(keywords.search(line))
                    continue
                marker, reason = match.groups()
                statement = (choices if marker in MARKERS else stems)[marker]
                key = q['no'], marker, statement
                assert statement in pairs, key
                pair = pairs[statement]
                assert pair['fragment'] and statement.count(pair['fragment']) == 1, key
                assert pair['focus'] and pair['focus'] in reason, key
                if q['no'] == 20261001 and marker == '④':
                    assert pair == {'fragment': '走行', 'focus': '横行'}
                marked = True
                used.add(statement)
                errors += 1
            assert marked, q['no']
    assert used == pairs.keys(), pairs.keys() - used
    print(f'PASS {total} questions, {errors} wrong statements, {len(used)} distinct corrections')


if __name__ == '__main__':
    check_highlights(json.loads((RESOURCES / 'exams.json').read_bytes()),
                     json.loads((RESOURCES / 'explanation_highlights.json').read_bytes()))
