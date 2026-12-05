from pathlib import Path
import re
p=Path(__file__).resolve().parent
for v in ('base','three'):
 sums=[0,0]
 for suite in ('test_dating_caption_style','test_scene_caption_style_refusal','test_reading_restore_admission','test_witnessed_transport_rail','test_witnessed_transport_button','test_scene_skip_all','test_witnessed_speech_projection','test_witnessed_speech_status'):
  text=(p/'regression'/f'{v}-{suite}.log').read_text()
  assert 'All tests passed!' in text and 'SCRIPT ERROR' not in text
  n=int(re.search(r'Passing Tests\s+(\d+)', text)[1]);a=int(re.search(r'Asserts\s+(\d+)',text)[1])
  assert n==int(re.search(r'^Tests\s+(\d+)',text,re.M)[1]) and a>0
  sums[0]+=n;sums[1]+=a
  print(v,suite,n,a)
 print(v,'total',*sums)
