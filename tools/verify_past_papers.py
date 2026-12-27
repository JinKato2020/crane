"""同梱過去問の公表回、解説と教材の参照先を検証する。"""
import json


def verify_papers(papers, resources):
    book = json.loads((resources / 'textbook.json').read_bytes())
    blocks = {(s['id'], b['id']) for c in book['chapters'] for s in c['sections'] for b in s['blocks']}
    subjects = ['クレーンに関する知識', '関係法令', '原動機・電気', '力学']
    original = [202610, 202604, 202510, 202504, 202410, 202404, 202310, 202304]
    rounds = {e['round']: e['publishedYM'] for e in papers}
    assert len(rounds) == len(set(rounds.values())) == len(papers)
    assert [rounds[n] for n in range(1, 9)] == original
    for exam in papers:
        ym = exam['publishedYM']
        assert 190001 <= ym <= 999912 and 1 <= ym % 100 <= 12
        assert exam['round'] in range(1, 9) or exam['round'] == ym
        assert len(exam['questions']) == 40
        for n, q in enumerate(exam['questions'], 1):
            key = (ym, n)
            assert q['displayNo'] == n and q['no'] == ym * 100 + n, key
            assert q['subject'] == subjects[(n - 1) // 10] and q['text'].strip(), key
            assert len(set(q['choices'])) == len(q['choices']) == 5 and all(q['choices']), key
            assert 1 <= q['answer'] <= 5, key
            marks = '①②③④⑤'
            assert q['explanation'].startswith('答え　' + marks[q['answer'] - 1]), key
            _, sep, notes = q['explanation'].partition('覚えよう！')
            assert sep and len(notes.strip().splitlines()) >= 2, key
            assert q['ref'] == q['refs'][0], key
            assert all((ref['section'], ref['blockID']) in blocks for ref in q['refs']), key
            for name in [q.get('figImg'), q.get('figImgExp')]:
                if name:
                    assert any((resources / 'images' / (name + ext)).is_file()
                               for ext in ('.jpg', '.png', '.svg')), (key, name)
