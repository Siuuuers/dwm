import pathlib,re
p=pathlib.Path(__file__).resolve().parent
for experiment in ['path','linked']:
 for v in ['base','three']:
  folder=p/experiment/'regression'
  parity=(folder/(v+'-parity.log')).read_text()
  assert 'STYLE_PARITY' in parity and 'SCRIPT ERROR' not in parity
  counts=[]
  for test in ['test_dating_caption_style','test_scene_caption_style_refusal','test_reading_restore_admission']:
   log=(folder/(v+'-'+test+'.log')).read_text()
   assert 'All tests passed!' in log
   counts.append([int(re.search(r'Passing Tests +([0-9]+)',log)[1]),int(re.search(r'Asserts +([0-9]+)',log)[1])])
  print(experiment,v,'passing tests and asserts',list(map(sum,zip(*counts))))
