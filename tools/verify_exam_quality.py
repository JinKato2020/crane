"""本番形式の整合、改修対象の採点・参照・図表・保存IDを検証する。難易度の同等性の証明ではない。"""
from pathlib import Path
from collections import Counter
from fractions import Fraction
import json,re,math,hashlib,unicodedata

ROOT=Path(__file__).resolve().parents[1];RES=ROOT/'CraneExam/Resources'
original_mocks=json.loads((RES/'legacy_exams.json').read_text(encoding='utf-8'))
retired_exams=json.loads((RES/'retired_exams.json').read_text(encoding='utf-8'))
assert [e['round'] for e in original_mocks]==list(range(1,9))
assert [e['round'] for e in retired_exams]==list(range(9,13))
exams=original_mocks+retired_exams
ledger=json.loads((ROOT/'tools/exam_quality/changes.json').read_text(encoding='utf-8'))
qs={f"{e['round']}-{q['no']}":q for e in exams for q in e['questions']}
order=['クレーンに関する知識','関係法令','原動機・電気','力学']
origins=set()
for chapter,subject in enumerate(order,1):
 bank=json.loads((RES/f'chapter_practice_{chapter}.json').read_text(encoding='utf-8'))
 moved=[q for q in bank['questions'] if q.get('sourceMock')]
 assert all(q['subject']==subject for q in moved)
 for q in moved:
  origin=q['sourceMock']; key=f"{origin['round']}-{origin['question']}"
  assert key not in origins and origin['round'] in range(9,13)
  origins.add(key)
  old=qs[key]
  # These practice editions retain their original answer and bookmark identity.
  # Compare against the archived item plus only the reviewed editorial changes.
  if chapter == 4:
   old = dict(old)
   if key == '9-32':
    old['explanation'] = old['explanation'].replace('全スパンでなく3mで割った値', '腕を2.5mと取り違え、さらに支点間を3mとして18×2.5÷3とした値')
   elif key == '11-40':
    old['choices'] = [*old['choices'][:4], '6.40m']
    old['explanation'] = old['explanation'].replace('距離の関係を逆にする値', '比を逆にして1.60×4＝6.40mとした値')
   elif key == '10-36':
    old['explanation'] = old['explanation'].replace('係数を0.20','滑り出した後の動摩擦係数0.20')
   elif key == '11-34':
    old['figImgExp'] = '4-3_supplement_f54_20261023'
   elif key == '10-39':
    old['choices'] = ['A、B、D','B、C、E','A、C、E','A、C、D','B、D、E']
    assert Counter(''.join(old['choices']).replace('、','')) == dict.fromkeys('ABCDE',3)
    old['explanation'] = 'A・C・Dが正しい。内力は荷重に抵抗する材料内部の力。弾性の範囲では荷重を除くと元に戻り、引張ひずみは伸びを元の長さで割る。Bの分母は表面積ではなく引張方向に直角な断面積。Eの塑性変形は荷重を除いても残る。'
  # 保管した模試は元の採点・並びを保持する。移動先だけに章別IDと参照の優先順を適用する。
  for field in ('subject','choices','choiceHeaders','choiceRows','answer','figure','figImg','figImgExp'):
   assert q.get(field)==old.get(field),(key,field)
  if (chapter,q['no'],key)==(3,210,'9-30'):
   # The chapter edition explains exactly which part of the path was tested.
   assert q['explanation']=='(5)が誤り。車輪とレールの導通で確かめられたのは経路の前半だけで、レールから大地までつながっているかは別に確認する。人体への影響には電流の大きさ・通電時間・経路が関係する。湿った皮膚は抵抗が下がりやすく、人体を流れる電流による発熱はやけどの原因にもなる。'
  else:
   assert q['explanation']==old['explanation'],key
  extra_refs={
   (3,229,'11-29'):[('3-7','3-7-ct-heading','計器の読み方｜変流器の倍率を戻す')],
   (3,232,'12-22'):[('3-2','3-2-cfe11aa600e6','直列と並列が混ざった回路――例題（試験の典型）'),
                      ('3-2','3-2-b24185405084','分圧と分流の考え方')],
  }
  expected_refs=old['refs']+[dict(section=s,blockID=b,anchor=t,label=t) for s,b,t in extra_refs.get((chapter,q['no'],key),[])]
  assert sorted(q['refs'],key=lambda r:(r['section'],r['blockID']))==sorted(expected_refs,key=lambda r:(r['section'],r['blockID']))
  assert q['refs'][0]['section'].startswith(f'{chapter}-')
for exam in exams:
 assert [q['displayNo'] for q in exam['questions']]==list(range(1,41))
 assert len({q['no'] for q in exam['questions'] if q['no']>0})==40
 assert [q['subject'] for q in exam['questions']]==[s for s in order for _ in range(10)]
 for q in exam['questions']:
  assert len(q['choices'])==len(set(q['choices']))==5 and 1<=q['answer']<=5
  assert not re.search(r'\b(?:cos|sin|tan)\s*\d',q['text'],re.I)
  if q.get('choiceHeaders'):
   assert len(q['choiceRows'])==5
   assert all(len(row)==len(q['choiceHeaders']) for row in q['choiceRows'])
   for choice,row in zip(q['choices'],q['choiceRows']):
    assert all(cell.replace(' ','') in choice.replace(' ','') for cell in row),(q['no'],row)
  for name in [q.get('figImg'),q.get('figImgExp')]:
   if name:assert any((RES/'images'/(name+ext)).exists() for ext in ['.png','.jpg','.svg'])
from question_patterns import check_patterns
from exam_quality.prior_items import prior_questions
check_patterns()
mock_qs = {f"{e['round']}-{q['no']}":q for e in original_mocks for q in e['questions']}
qs = prior_questions(qs)
for record in ledger['changes']:
 q=qs[record['id']]
 digest=hashlib.sha256(json.dumps(q,ensure_ascii=False,sort_keys=True,separators=(',',':')).encode()).hexdigest()
 assert digest==record['afterSHA256'],record['id']
for key,record in ledger['truthChecks'].items():
 q=qs[key];bad=set(record['falseIndices'])
 if record['combination']:
  expected=bad if record['asksFalse'] else set(range(1,6))-bad
  chosen={ord(c)-ord('A')+1 for c in re.findall('[A-E]',q['choices'][q['answer']-1])}
  assert chosen==expected,(key,chosen,expected)
 else:
  assert record['statements']==q['choices'],key
  keyed=bad if record['asksFalse'] else set(range(1,6))-bad
  assert keyed=={q['answer']},key
for key,d in ledger['circuitFixtures'].items():
 rp=Fraction(d['a']) if d['openB'] else 1/(Fraction(1,d['a'])+Fraction(1,d['b']))
 rt=rp+d['series'];current=Fraction(d['voltage'])/rt
 assert math.isclose(float(rt),d['totalResistance'])
 assert math.isclose(float(current),d['current'])
 assert math.isclose(float(current*d['series']),d['seriesVoltage'])
 assert math.isclose(float(current*rp),d['parallelVoltage'])
 assert qs[key]['answer']==d['statementSourceOrder'].index(d['falseSourceIndex'])+1
checks=[('2-25',14.7*2/1.41/9.8,2.13),('11-38',3000*2/1.41/9.8,434),('4-23',1.41/1.16,1.22),('5-27',2/1.16,1.72),('12-38',2/1.16,1.72)]
for key,actual,expected in checks:
 numeric=[]
 for s in qs[key]['choices']:
  m=re.search(r'[\d.]+',s);assert m,(key,s);numeric.append(float(m[0]))
 closest=min(range(5),key=lambda i:abs(numeric[i]-actual))
 assert closest+1==qs[key]['answer'] and numeric[closest]==expected,(key,numeric,actual)
assert sorted(zip([3*1.16/2,2.4*1.41/2,1.8*2/2],'ABC'),reverse=True)[0][1]=='C'
assert qs['1-34']['choices'][qs['1-34']['answer']-1]=='C、A、B'
assert qs['10-38']['choices'][qs['10-38']['answer']-1]=='A、C、B'
# Independently recomputed from the stated loads, dimensions and circuit conditions.
# Values use the units displayed in each item's choices, including t, kN and mA.
scalar_cases={
 '1-31':math.hypot(6,8),'1-32':12*2/6,'1-36':3.14*.2**2*.5*7800,'1-37':math.hypot(.8,.6)*10,
 '2-21':800*9.8/2,'2-23':100*3/(300+100),'2-24':400*9.8,'2-25':14.7*2/1.41/9.8,'2-27':2*.5*.5*7.8,
 '3-22':2**2*10*30,'3-28':2/(.5**2),'3-31':math.sqrt(13**2-5**2),'3-32':600*2/3,'3-38':2*.5*.1*7800,
 '4-19':50/2000*1000,'4-21':300*2/3,'4-23':1.41/1.16,'4-25':(2*1-1*.4)*.05*7800,'4-26':2000*9.8*.3/1000,
 '5-22':600/200,'5-23':(400+80)*9.8/4,'5-25':(2*1-.4*.5)*.05*7800,'5-27':2/1.16,'5-29':500*9.8*.3,
 '6-21':math.hypot(12,5),'6-22':500*1.2/300,'6-24':2*9.8/2,'6-29':(.4*.3-.2*.1)*2*7800,
 '7-21':math.hypot(12-5,24),'7-22':(600*.8-200*.4)/2,'7-23':2*9.8/2,'7-25':1/2000,'7-28':196,
 '8-21':2*(9.8+.4)/2,'8-22':300*9.8*.8/2.4,'8-23':4*9.8/2*2,'8-28':200*9.8*.3,
 '9-32':18*3.5/6,'9-35':math.hypot(24,18),'9-38':750*9.8/2*2/1000,'9-39':180*9.8/(3.14*9**2),'9-40':360*9.8/2,
 '10-32':8.4*1.2/2.1,'10-33':.4*.3*.25*7800,'10-36':300*9.8*.25,'10-40':420*9.8/3,
 '11-32':(20*3.5+10*2.5)/5,'11-33':3.14*.1**2*.5*2700,'11-38':3000*2/1.41/9.8,'11-40':1.6/4,
 '12-5':900*18/54*20/100,'12-32':(12*4+6*1.5)/6,'12-35':2*3.14*15/(3*60),'12-38':2/1.16,'12-39':140*9.8/(3.14*7**2),'12-40':(280+20)*9.8/2,
}
def numbers(s):return [float(x.replace(',','')) for x in re.findall(r'\d[\d,]*(?:\.\d+)?',s)]
for key,expected in scalar_cases.items():
 values=[numbers(c)[0] for c in qs[key]['choices']]
 errors=[abs(v-expected) for v in values];best=min(errors)
 assert errors.count(best)==1 and errors.index(best)+1==qs[key]['answer'],(key,values,expected)
 assert math.isclose(values[qs[key]['answer']-1],expected,rel_tol=.01),(key,values,expected)
pairs={
 '1-33':(240*9.8/2,2*.5),'3-10':(900*20/80,900*20/80*24/72),
 '3-33':(1.2*9.8/4,4*.4),'4-22':(.4/4,1.2*9.8/4*.4),
 '5-14':(120*60/6,(1200-1140)/1200*100),'6-23':(1.2*9.8/4/.8,4*.5),
 '7-24':(3*9.8*2/3,3*9.8/3),'8-30':(2*.5,600*9.8*.5/1000),
}
for key,expected in pairs.items():
 # Parse cells separately: min⁻¹ is a unit, not an additional numerical value.
 rows=[[numbers(c)[0] for c in row] for row in qs[key]['choiceRows']]
 valid=[i+1 for i,row in enumerate(rows) if all(math.isclose(a,b,rel_tol=.005) for a,b in zip(row,expected))]
 assert valid==[qs[key]['answer']],(key,rows,expected)
# These items present pairs as ordinary prose. Verify the keyed alternative
# using physical quantities, not just the saved position of the answer.
frequency=60
poles=6
synchronous=120*frequency/poles
prose_pairs={
 '2-12': (100*5,100*5/1000*30/60),
 '6-13': (120*50/4,120*60/4),
 '7-14': (synchronous,(synchronous-1164)/synchronous*100),
 '5-13': (100,round(100*math.sqrt(2))),
 '7-29': (2.7*2.0,round(2.7*2.0*9.8,1)),
}
for key,expected in prose_pairs.items():
 q=qs[key]
 assert numbers(q['choices'][q['answer']-1])==list(expected),(key,expected)

# Heat or returned electrical energy must be graded together with its destination.
q=qs['5-20']
valid=[i+1 for i,s in enumerate(q['choices']) if '制動用抵抗器' in s and numbers(s)==[6*10]]
assert valid==[q['answer']]
# For each friction statement compare the proposed force to the force in that state.
q=qs['11-36']
forces=[30,50,.4*200,40,.3*200]
valid=[i+1 for i,(s,f) in enumerate(zip(q['choices'],forces)) if numbers(s)[-1]==f]
assert valid==[q['answer']] and '逆' in q['choices'][q['answer']-1]

# Count only characters presented to the learner. Table options display their
# cells, not the fallback string. Split a tie evenly among the tied options.
def length_only_score(questions, extreme):
 total=0.0
 for q in questions:
  options=[''.join(row) for row in q['choiceRows']] if q.get('choiceRows') else q['choices']
  lengths=[len(re.sub(r'\s+', '', unicodedata.normalize('NFKC',s))) for s in options]
  target=extreme(lengths)
  if lengths[q['answer']-1]==target:
   total+=1/lengths.count(target)
 return total/len(questions)

for group in [list(mock_qs.values())]+[[q for q in mock_qs.values() if q['subject']==s] for s in order]:
 # A coarse regression alarm, allowing three standard errors above chance.
 # A difficulty estimate would require actual learner responses.
 upper=.2+3*math.sqrt(.2*.8/len(group))
 for extreme in (max,min):
  score=length_only_score(group,extreme)
  assert score<=upper,(group[0]['subject'],extreme.__name__,score,upper)
print('PASS: length-only strategies across all questions and each subject; longest {:.1%}, shortest {:.1%}'.format(
 length_only_score(list(mock_qs.values()),max),length_only_score(list(mock_qs.values()),min)))
before=RES/'exams.json.bak_pre_quality_20261101'
if before.exists():
 old={f"{e['round']}-{q['no']}":q for e in json.loads(before.read_text(encoding='utf-8')) for q in e['questions']}
 assert set(old)==set(qs)
 for key in [f'4-{i}' for i in range(31,41)]:
  if key in {'4-34','4-38','4-40'}:
   # December revisions replaced the wind-inspection, chain-diameter and
   # wind-stoppage cases. Keep checking every untouched option against the snapshot.
   unchanged_count,answer_fragment,rule_fragment={
    '4-34':(4,'直前の月次自主検査','30m/sを超える'),
    '4-38':(3,'20%超','10%を超えて'),
    '4-40':(4,'作業中止も瞬間風速30m/s超','危険が予想されれば作業を中止'),
   }[key]
   q=qs[key]
   assert len(set(old[key]['choices']) & set(q['choices']))==unchanged_count,key
   assert answer_fragment in q['choices'][q['answer']-1] and rule_fragment in q['explanation'],key
   continue
  if key=='4-35':
   # The exception for a railway telpher is now phrased as a 6 t case.
   chosen=qs[key]['choices'][qs[key]['answer']-1]
   assert '6tの跨線テルハ' in chosen and '特別教育の修了では足りない' in chosen
   assert sorted(c for c in old[key]['choices'] if c!=old[key]['choices'][old[key]['answer']-1])==sorted(c for c in qs[key]['choices'] if c!=chosen)
   continue
  assert sorted(old[key]['choices'])==sorted(qs[key]['choices'])
  assert old[key]['choices'][old[key]['answer']-1]==qs[key]['choices'][qs[key]['answer']-1]
print(f'PASS: {len(mock_qs)} archived mock questions, subject order, choice tables, figure references and duplicate limits')
print(f'Historical answer fixtures: {len(ledger["truthChecks"])} truth tables, {len(ledger["circuitFixtures"])} circuits, 7 coefficient checks')
print(f'PASS: {len(scalar_cases)} independently calculated numerical answers and {len(pairs)+len(prose_pairs)} paired answers')
