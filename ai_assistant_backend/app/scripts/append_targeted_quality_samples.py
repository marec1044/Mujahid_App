from __future__ import annotations
import json,re
from pathlib import Path
from collections import defaultdict
from app.scripts.compare_pending_editions_readonly import ROOT,CLOUD,OUT,parsed_sources,slug,excerpt,sort_cloud

MANUAL={
'openiti-0595IbnRushdHafid.BidayatMujtahid.JK000222-ara1-b9d1ba7f5ebe8250b4a3df6f4e54d51eb2806b1f':{
'openiti:0595IbnRushdHafid.BidayatMujtahid.JK000222-ara1:b9d1ba7f5ebe8250b4a3df6f4e54d51eb2806b1f:section:0001':'تتابع PageV01P002–005 ثم PageV01P001–004 داخل المقدمة؛ هل تفسير إعادة الترقيم في التقرير السابق يناسب صورة الطبعة؟',
'openiti:0595IbnRushdHafid.BidayatMujtahid.JK000222-ara1:b9d1ba7f5ebe8250b4a3df6f4e54d51eb2806b1f:section:0002':'بداية أول كتاب فقهي؛ هل عنوان «كتاب الطهارة من الحدث» وسياق المسألة واضحان في العرض؟',
'openiti:0595IbnRushdHafid.BidayatMujtahid.JK000222-ara1:b9d1ba7f5ebe8250b4a3df6f4e54d51eb2806b1f:section:0217':'عينة وسطية لربط عنوان الفصل وأقوال المسألة؛ هل locator والعنوان كافيان؟',
},
'openiti:0256Bukhari.AdabMufrad.JK000011-ara1':{
'openiti:0256Bukhari.AdabMufrad.JK000011-ara1:section:00003':'قفزة PageV01P001→PageV01P014 حول هذا القسم: هل هي فجوة وسم فقط؟ المصدر والـCloud متطابقان بايتًا؛ لا يستنتج سقوط من العلامة وحدها.',
'openiti:0256Bukhari.AdabMufrad.JK000011-ara1:section:00403':'الرقم الأصلي 270 في باب «المزاح مع الصبي»: هل ينبغي عرض معرف مصدر/باب مميز بجانب الرقم؟ لا تعِد الترقيم.',
'openiti:0256Bukhari.AdabMufrad.JK000011-ara1:section:00405':'الرقم الأصلي 270 في باب «حسن الخلق»، بمحتوى مختلف عن 00403: هل العرض المرجعي يميز البابين؟',
},
'openiti:0676Nawawi.RiyadSalihin.Shamela0012014-ara1@392e5507e87835ec4ecde5bb7845010074dea245':{
'openiti:0676Nawawi.RiyadSalihin.Shamela0012014-ara1:section:00016':'الرقم 13 في باب التوبة؛ قارن مع المقطع 01916 ولا تعتبرهما حديثًا واحدًا.',
'openiti:0676Nawawi.RiyadSalihin.Shamela0012014-ara1:section:01916':'الرقم 13 في باب آخر؛ YAML يذكر تغييرات/إضافات سابقة. هل يبقى رقم المصدر كما هو ويُميز بالباب؟',
'openiti:0676Nawawi.RiyadSalihin.Shamela0012014-ara1:section:01999':'قفزة علامة الصفحة PageV01P468→P470؛ هل تقبل بوصفها فجوة ترقيم غير مثبتة كسقوط؟',
},
'open-hadith-data-bukhari-v0-1-0':{
'open-hadith-data:v0.1.0:bukhari:62':'الرقم 62، باب طرح الإمام المسألة على أصحابه.',
'open-hadith-data:v0.1.0:bukhari:62.2':'الرقم الأساسي نفسه 62 في باب ما جاء في العلم وبنص مختلف؛ هل يعرض المرجع بمعرف المصدر/الباب كي لا يلتبس؟',
},
}

def main():
 cloud=json.loads(CLOUD.read_text(encoding='utf-8'))
 sources=parsed_sources(); total=0
 for ed in cloud['editions']:
  key=ed['edition_key']; source=sources.get(key)
  if not source: continue
  expected={r['passage_key']:r for r in source['records'] if r.get('passage_key')}
  actual={r['passage_key']:r for r in ed['passages']}
  targets=dict(MANUAL.get(key,{}))
  # For OpenITI/Quran source pages, add a concrete first page-label gap (neighboring passages) where present.
  if key.startswith('ketabonline-'):
   vals=list(expected.values())
   pages=[]
   for r in vals:
    loc=r.get('locator') or {}
    page=loc.get('source_api_page_number')
    if isinstance(page,int): pages.append((page,r['passage_key']))
   for (p1,k1),(p2,k2) in zip(pages,pages[1:]):
    if p2>p1+1:
     for k in (k1,k2): targets.setdefault(k,f'فجوة رقم صفحة مصدر ({p1}→{p2}). هل تمثل ترقيمًا فقط أم مادة مفقودة؟ لا يمكن الحسم من اختلاف الرقم وحده.')
     break
  # Add a source-number duplicate pair for hadith collections where source locator retains that number.
  if key.startswith(('openiti:','open-hadith-data')) and not targets:
   groups=defaultdict(list)
   for r in source['records']:
    loc=r.get('locator') or {}
    n=loc.get('source_hadith_number') or loc.get('hadith_number') or loc.get('number')
    if n is not None: groups[str(n)].append(r['passage_key'])
   pair=next((ks for ks in groups.values() if len(ks)>1),None)
   if pair:
    for k in pair[:2]: targets[k]=f'الرقم الأصلي {next(n for n,ks in groups.items() if k in ks)} مكرر في المصدر؛ هل locator المركب يميز الروايتين؟ لا تدمج ولا تعِد الترقيم.'
  if not targets: continue
  path=OUT/slug(key)
  lines=['','## مواضع الاستثناء للمراجعة المحددة','', 'النص والـCloud معروضان من المفتاح الأصلي نفسه؛ المقارنة الكاملة أعلاه تثبت التطابق الحرفي. الأسئلة أدناه تتعلق بدلالة الموضع أو طريقة الاستشهاد، لا بتصحيح النص.','']
  seen=set()
  for k,q in targets.items():
   if k in seen or k not in expected or k not in actual: continue
   seen.add(k); a=expected[k]; b=actual[k]
   lines += [f'### `{k}`',f'- locator المصدر/Cloud: `{json.dumps(a.get("locator"),ensure_ascii=False)}`',f'- سؤال المراجع: {q}','- المصدر الأصلي:','```text',excerpt(a.get('original_text'),1000),'```','- النص المقابل في Cloud:','```text',excerpt(b.get('original_text'),1000),'```',f'- نتيجة المقارنة: نص={a.get("original_text")==b.get("original_text")}; بصمة={a.get("content_sha256")==b.get("content_sha256")}; locator={a.get("locator")==b.get("locator")}.','']
  if seen:
   with path.open('a',encoding='utf-8') as f:f.write('\n'.join(lines))
   total+=len(seen)
 print(json.dumps({'targeted_samples_appended':total},ensure_ascii=False))
if __name__=='__main__':main()
