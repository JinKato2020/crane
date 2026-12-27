"""同梱過去問の公表回、解説と教材の参照先を検証する。"""
import json

# 2014年4月〜2026年10月。各行は公表年月、問1〜40の順。再構成した問題とは独立に照合。
# https://kako-mon.com/cd-c/ の実施期は4月公表なら前年後期、10月公表なら同年前期。
ANSWER_KEYS = {
    202610: '4133153542252133251112425215513113212334',
    202604: '5144323214435231345344353445512454541311',
    202510: '2135421345412352354213254242542341553431',
    202504: '1241532534135144234525314524231523415432',
    202410: '4315432513321533452433512343455231545341',
    202404: '4215322534432553412312524534311454335231',
    202310: '4525421531123421435413245143241532341452',
    202304: '3445354142155354423445215352111455235331',
    202210: '4453512312435142225341523534323145355211',
    202204: '5241434532325314224551232425332254352141',
    202110: '1423453254331215412535523142412523144351',
    202104: '2423315154131455224353243325413325422541',
    202010: '2445311453251342135414255312443451542332',
    202004: '2555541314541241352342453531313354424132',
    201910: '4345224135215453342334252121531524345312',
    201904: '2513545341152443415335352325413445142312',
    201810: '1452352235241533243135253142434241445233',
    201804: '5213432414124351342543225131544322341551',
    201710: '4233525134335212341433512425145243413215',
    201704: '3535224142411433154123353542533132245434',
    201610: '1212453542345442535525441353134141344322',
    201604: '2543223254523345335435552554534453224235',
    201510: '1253131324431155342113241314134125354234',
    201504: '4231521525323154343154215342145352451221',
    201410: '3431232233555235531551433414112253112334',
    201404: '1432423235234514314352154311442231531333',
}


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
        if ym in ANSWER_KEYS:
            answers = ''.join(str(q['answer']) for q in exam['questions'])
            assert answers == ANSWER_KEYS[ym], (ym, '正答番号の不一致')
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
