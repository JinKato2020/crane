"""Check past papers, archived mock exams and all chapters against the editorial pattern inventory."""
from collections import Counter
import json
from pathlib import Path
import re
import unicodedata


TOOLS = Path(__file__).resolve().parent
RESOURCES = TOOLS.parent / 'CraneExam' / 'Resources'
INVENTORY = TOOLS / 'exam_quality' / 'question_patterns.json'


def check_patterns(resources=RESOURCES, overrides=None):
    inventory = json.loads(INVENTORY.read_bytes())
    banks = overrides or {}
    exams = json.loads((resources / 'exams.json').read_bytes())
    if not all(e.get('publishedYM') for e in exams) or not exams:
        raise ValueError('同梱する過去問には公表年月が必要です')
    # 同梱版の収録範囲を保証。過去の配信先との章別重複チェックには強制しない。
    from verify_past_papers import ANSWER_KEYS
    if not set(ANSWER_KEYS) <= {exam['publishedYM'] for exam in exams}:
        raise ValueError('2014年4月から2026年10月までの過去問が不足しています')
    practice = [banks[n] if n in banks else json.loads(
        (resources / f'chapter_practice_{n}.json').read_bytes()) for n in range(1, 5)]
    check_groups(exams, practice, inventory, resources)


def check_groups(exams, practice, inventory=None, resources=RESOURCES):
    if inventory is None:
        inventory = json.loads(INVENTORY.read_bytes())
    questions = set()
    if any(e.get('publishedYM') for e in exams):
        # 公表問題には実際に繰り返された出題がある。模試の出題型制限は旧模試で検証する。
        from verify_past_papers import verify_papers
        verify_papers(exams, resources)
        for exam in exams:
            for question in exam['questions']:
                stem = re.sub(r'\s+', '', unicodedata.normalize('NFKC', question['text'].split('\n', 1)[-1]))
                questions.add((stem, tuple(sorted(question['choices']))))
        exams = json.loads((resources / 'legacy_exams.json').read_bytes())
    for scope, groups, limit in [('mock', exams, 1), ('practice', practice, 2)]:
        counts = Counter()
        numeric_stems = Counter()
        for group in groups:
            for question in group['questions']:
                key = f"{group['round']}-{question['no']}"
                pattern = question.get('pattern') or inventory[scope].get(key)
                if not isinstance(pattern, str) or not pattern.strip():
                    raise ValueError(f'{scope} {key}：解く手順に対応する出題型を指定してください')
                pattern = unicodedata.normalize('NFKC', pattern).strip()
                counts[pattern] += 1
                if counts[pattern] > limit:
                    raise ValueError(f'{scope} {key}：{pattern} は上限{limit}問を超えています')
                stem = re.sub(r'\s+', '', unicodedata.normalize('NFKC', question['text']))
                identity = (stem, tuple(sorted(question['choices'])))
                if identity in questions:
                    raise ValueError(f'{scope} {key}：同一設問・選択肢を重ねて収録しています')
                questions.add(identity)
                # Numeric substitutions must not bypass the limit under a new editorial label.
                if re.search(r'\d', stem):
                    form = re.sub(r'\d+(?:[.,]\d+)*', '#', stem)
                    numeric_stems[form] += 1
                    if numeric_stems[form] > limit:
                        raise ValueError(f'{scope} {key}：数値替えの同型設問が上限を超えています')


if __name__ == '__main__':
    check_patterns()
    print('模試は各型1問以内、全章の練習は各型2問以内')
