import json, pathlib
p=pathlib.Path(__file__).resolve().parent
keys=['_', 'A0_b','0','123key','', 'two words','dash-key','a.b','東京','🌱','é','é','A"B','x\\y','line\nbreak','\t','\x00', 'a'*4096]
keys.extend('k'*n for n in (61,62,63,64,65))
docs=['{}','[]','null','{"a":9223372036854775808}', '{"a":9223372036854775807}', '{"a":-9223372036854775808}', '{"a":1,"\\u0061":2}', '{"\\ud800":1}', '{"\\udc00":2}', '{"\\ud83c\\udf31":1}', '{"a\nx":1}', '{"a":"\\z"}']
for key in keys:
 for ascii_only in (True,False):
  token=json.dumps(key,ensure_ascii=ascii_only)
  for doc in ['{'+token+': [{"value":1},false]}','{\r\n\t'+token+'\r\n ?}', '{'+token+':2,'+token+':1}']:
   docs.append(doc)
   if len(doc)<180: docs.extend(doc[:i] for i in range(len(doc)))
(p/'corpus.json').write_text(json.dumps(list(dict.fromkeys(docs)),ensure_ascii=False))
