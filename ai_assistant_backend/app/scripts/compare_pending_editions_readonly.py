from __future__ import annotations
import argparse, hashlib, json, re
from collections import Counter, defaultdict
from pathlib import Path
from typing import Any

from app.knowledge.ingestion.ashqar_series import parse_series
from app.knowledge.ingestion.fiqh_muyassar import parse_source_dir as parse_muyassar
from app.knowledge.ingestion.openiti_bidayat import load_source_file as load_bidaya
from app.knowledge.ingestion.openiti_hidaya import load_source_file as load_hidaya
from app.knowledge.ingestion.openiti_minhaj import load_source_file as load_minhaj
from app.knowledge.ingestion.openiti_fiqh import load_source_file as load_risala
from app.knowledge.ingestion.openiti_hadith_trio import BOOKS as TRIO_BOOKS, load_local_book
from app.knowledge.ingestion.openiti_nawawi_arbaeen import load_source_file as load_arbaeen
from app.knowledge.ingestion.open_hadith_bukhari import load_release_archive as load_bukhari
from app.knowledge.ingestion.open_hadith_muslim import load_release_archive as load_muslim
from app.knowledge.ingestion.tanzil_quran import parse_tanzil_file
from app.knowledge.ingestion.jaguar_hisn_muslim import load_archive as load_hisn

ROOT=Path(__file__).resolve().parents[3]
BACKEND=ROOT/'ai_assistant_backend'
CLOUD=Path(__import__('os').environ.get('TEMP','C:/Windows/Temp'))/'mujahid_pending_editions_cloud.json'
OUT=ROOT/'reports/rag_integration_audit/human_review/quality_comparisons'

# Convert a source parser's passage/page records to the persisted source_passages representation.
def fields(x: Any, default_type: str|None=None) -> dict[str,Any]:
    text=getattr(x,'original_text',None)
    if text is None: text=getattr(x,'original_html',None)
    if text is None: text=getattr(x,'text',None)
    key=getattr(x,'passage_key',None)
    typ=getattr(x,'passage_type',None) or default_type
    locator=getattr(x,'locator',None)
    digest=getattr(x,'content_sha256',None)
    if digest is None and isinstance(text,str): digest=hashlib.sha256(text.encode('utf-8')).hexdigest()
    return {'passage_key':key,'passage_type':typ,'original_text':text,'locator':locator,'content_sha256':digest}

def parsed_sources() -> dict[str,dict[str,Any]]:
    result={}
    for book in parse_series():
        result[book.definition.edition_key]={'title':book.definition.title,'source':str(book.source_path.relative_to(ROOT)),'source_sha256':book.source_sha256,'records':[fields(p,'aqida_source_page_html') for p in book.pages]}
    fm=parse_muyassar(BACKEND/'data/sources/fiqh_muyassar/shamela_22726')
    result['shamela-22726-'+fm.source_sha256]={'title':fm.title,'source':'ai_assistant_backend/data/sources/fiqh_muyassar/shamela_22726/ (HTML source bundle)','source_sha256':fm.source_sha256,'records':[fields(p,'book') for p in fm.passages]}
    modules=[('bidaya',load_bidaya),('hidaya',load_hidaya),('minhaj',load_minhaj),('risala',load_risala)]
    for key,loader in modules:
        source=loader()
        ids=[getattr(source,'openiti_id','')]
        ed=next((e for e in json.loads(CLOUD.read_text(encoding='utf-8'))['editions'] if any(i and i in e['edition_key'] for i in ids)),None)
        if ed:
            passages=getattr(source,'passages',())
            result[ed['edition_key']]={'title':ed['title'],'source':str(getattr(source,'source_path',None) or {'bidaya':'reports/fiqh_source_audit/openiti_files/bidaya.txt','hidaya':'reports/fiqh_source_audit/openiti_files/hidaya.txt','minhaj':'reports/fiqh_source_audit/openiti_files/minhaj.txt','risala':'reports/fiqh_source_audit/openiti_files/risala.txt'}[key]),'source_sha256':getattr(source,'source_sha256',None),'records':[fields(p) for p in passages]}
    trio_dir=BACKEND/'data/sources/hadith/openiti_trio'
    for book in TRIO_BOOKS:
        source=load_local_book(book,trio_dir)
        ed=next(e for e in json.loads(CLOUD.read_text(encoding='utf-8'))['editions'] if book.openiti_id in e['edition_key'])
        result[ed['edition_key']]={'title':ed['title'],'source':str((trio_dir/(book.openiti_id+'.mARkdown')).relative_to(ROOT)),'source_sha256':source.source_sha256,'records':[fields(p) for p in source.passages]}
    arbaeen_path=BACKEND/'data/sources/hadith/openiti/0676Nawawi.ArbacunaNawawiyya.Shamela0012836-ara1.mARkdown'
    arbaeen=load_arbaeen(arbaeen_path)
    arbaeen_id='0676Nawawi.ArbacunaNawawiyya.Shamela0012836-ara1'
    arbaeen_edition=next(e for e in json.loads(CLOUD.read_text(encoding='utf-8'))['editions'] if arbaeen_id in e['edition_key'])
    result[arbaeen_edition['edition_key']]={'title':arbaeen_edition['title'],'source':str(arbaeen_path.relative_to(ROOT)),'source_sha256':getattr(arbaeen,'source_sha256',None),'records':[fields(u) for u in arbaeen.units]}
    archive=BACKEND/'data/sources/hadith/open_hadith_data_v0.1.0/open-hadith-data-0.1.0.zip'
    for edition_key,loader in [('open-hadith-data-bukhari-v0-1-0',load_bukhari),('open-hadith-data-muslim-v0-1-0-shamela-711',load_muslim)]:
        source=loader(archive)
        records=getattr(source,'records',())
        result[edition_key]={'title':edition_key,'source':str(archive.relative_to(ROOT)),'source_sha256':getattr(source,'archive_sha256',None),'records':[fields(p) for p in records]}
    q=parse_tanzil_file(BACKEND/'data/sources/quran/tanzil/quran-uthmani.txt')
    ed=next(e for e in json.loads(CLOUD.read_text(encoding='utf-8'))['editions'] if e['edition_key']=='tanzil-uthmani-v1.1-hafs')
    records=getattr(q,'verses',()) or getattr(q,'ayahs',())
    result[ed['edition_key']]={'title':ed['title'],'source':'ai_assistant_backend/data/sources/quran/tanzil/quran-uthmani.txt','source_sha256':getattr(q,'source_sha256',None),'records':[fields(p,'quran') for p in records]}
    return result

def excerpt(s: Any, n=650) -> str:
    if not isinstance(s,str): return '[غير متوفر]'
    return s if len(s)<=n else s[:n]+' … [اقتُصر العرض؛ النص الكامل محفوظ دون تعديل]'

def md_cell(s:Any)->str:
    return str(s if s is not None else '').replace('|','\\|').replace('\r',' ').replace('\n',' <br> ')

def sort_cloud(rows:list[dict])->list[dict]:
    return sorted(rows,key=lambda p:(p.get('locator',{}).get('record_ordinal',10**9),p.get('locator',{}).get('surah_number',10**9),p.get('locator',{}).get('ayah_number',10**9),p.get('passage_key','')))

def compare(ed,source):
    exp={x['passage_key']:x for x in source['records'] if x.get('passage_key')}
    cloud=sort_cloud(ed['passages']); act={x['passage_key']:x for x in cloud}
    missing=sorted(set(exp)-set(act)); extra=sorted(set(act)-set(exp))
    checks={'expected':len(exp),'cloud':len(act),'missing_in_cloud':missing,'extra_in_cloud':extra,'text_mismatches':[],'hash_mismatches':[],'type_mismatches':[],'locator_mismatches':[]}
    for k in set(exp)&set(act):
        a,b=exp[k],act[k]
        if a.get('original_text')!=b.get('original_text'): checks['text_mismatches'].append(k)
        if a.get('content_sha256')!=b.get('content_sha256'): checks['hash_mismatches'].append(k)
        if a.get('passage_type') and a['passage_type']!=b.get('passage_type'): checks['type_mismatches'].append(k)
        if a.get('locator') is not None and a.get('locator')!=b.get('locator'): checks['locator_mismatches'].append(k)
    return checks,exp,act,cloud

def select_samples(exp,act,cloud):
    rows=[]; keys=list(exp)
    if not keys:return rows
    indices={0,len(keys)//2,len(keys)-1}
    # Include first change of passage type and the first matching content/hash anomaly.
    prev=None
    for i,k in enumerate(keys):
        typ=exp[k].get('passage_type')
        if prev is not None and typ!=prev: indices.update({max(0,i-1),i}); break
        prev=typ
    for i in sorted(indices):
        k=keys[i]
        if k in act: rows.append((('بداية' if i==0 else 'نهاية' if i==len(keys)-1 else 'منتصف/انتقال'),k,exp[k],act[k]))
    return rows

def main():
    cloud_data=json.loads(CLOUD.read_text(encoding='utf-8'))
    source_map=parsed_sources()
    OUT.mkdir(parents=True,exist_ok=True)
    summaries=[]
    for ed in cloud_data['editions']:
        key=ed['edition_key']; crows=ed['passages']
        source=source_map.get(key)
        if not source:
            path=OUT/slug(key)
            rows=sort_cloud(crows); samples=[rows[i] for i in sorted({0,len(rows)//2,len(rows)-1})] if rows else []
            content=[f"# مقارنة المصدر وCloud — {ed['title']}","",f"- edition ID: `{ed['id']}`",f"- edition key: `{key}`",f"- عدد مقاطع Cloud المقروءة: {len(rows)}", "- نتيجة: **تعذر إثبات المقارنة المصدرية**؛ لم يوجد الملف المثبت محليًا، فلا تُستخدم نصوص Cloud بديلًا عن المصدر الأصلي.","- الملفات المطلوبة: ملف OpenITI المثبت للأربعين النووية / أرشيف Jaguar16 `collections-json.zip` لحصن المسلم.","- مراجعة بشرية ممكنة الآن: تحقق هوية المصدر فقط بعد توفير الملف ذي بصمة المصدر المسجلة؛ النصوص أدناه أمثلة من Cloud وليست مقابلة مصدر.",""]
            for i,p in enumerate(samples,1):
                content += [f"## عينة Cloud {i}",f"- المفتاح: `{p['passage_key']}`",f"- locator: `{json.dumps(p.get('locator'),ensure_ascii=False)}`","- النص في Cloud:","```text",excerpt(p.get('original_text')),"```",""]
            path.write_text('\n'.join(content),encoding='utf-8')
            summaries.append({'title':ed['title'],'edition_key':key,'cloud_count':len(rows),'source':'missing','path':str(path.relative_to(ROOT))})
            continue
        checks,exp,act,cloud=compare(ed,source)
        samples=select_samples(exp,act,cloud)
        status='مطابقة حرفية كاملة للمصدر المحلي' if not any(checks[x] for x in ('missing_in_cloud','extra_in_cloud','text_mismatches','hash_mismatches','type_mismatches','locator_mismatches')) else 'تعارض مثبت'
        path=OUT/slug(key)
        lines=[f"# مقارنة المصدر وCloud — {ed['title']}","",f"- edition ID: `{ed['id']}`",f"- edition key: `{key}`",f"- المصدر المحلي المثبت: `{source['source']}`",f"- SHA-256 المصدر وفق parser: `{source['source_sha256']}`",f"- عدد سجلات المصدر / Cloud: {checks['expected']} / {checks['cloud']}",f"- النتيجة: **{status}**",f"- اختلافات النص/البصمة/النوع/locator: {len(checks['text_mismatches'])}/{len(checks['hash_mismatches'])}/{len(checks['type_mismatches'])}/{len(checks['locator_mismatches'])}",f"- مفاتيح ناقصة/زائدة: {len(checks['missing_in_cloud'])}/{len(checks['extra_in_cloud'])}","- المقارنة تطابق ما خزنه المستورد مع الملف المحلي المثبت؛ لا تثبت وحدها اكتمال الطبعة المطبوعة أو صحة علمية.",""]
        for label,k,a,b in samples:
            lines += [f"## عينة {label}",f"- المفتاح / locator: `{k}` / `{json.dumps(b.get('locator'),ensure_ascii=False)}`",f"- نوع المقطع: `{a.get('passage_type')}`",f"- المصدر الأصلي ({source['source']}):","```text",excerpt(a.get('original_text')),"```", "- Cloud:","```text",excerpt(b.get('original_text')),"```",f"- نتيجة: {'مطابق حرفيًا' if a.get('original_text')==b.get('original_text') and a.get('content_sha256')==b.get('content_sha256') else 'يحتاج فحص اختلاف'}.",""]
        if any(checks[x] for x in ('missing_in_cloud','extra_in_cloud','text_mismatches','hash_mismatches','type_mismatches','locator_mismatches')):
            for field in ('missing_in_cloud','extra_in_cloud','text_mismatches','hash_mismatches','type_mismatches','locator_mismatches'):
                if checks[field]: lines += [f"## {field}","",*['- `'+v+'`' for v in checks[field][:100]],""]
        else:
            lines += ['## سؤال المراجعة البشرية المتبقي','', 'المطابقة بين المصدر الرقمي المثبت وCloud آلية كاملة. أي سؤال عن مطابقة طبعة مطبوعة، أو دلالة فجوة/تكرار موثقة أدناه، يحتاج النظر في عينة المصدر الخارجي المناسبة؛ لا يُطلب فحص المواضع المتطابقة مرة أخرى.','']
        path.write_text('\n'.join(lines),encoding='utf-8')
        summaries.append({'title':ed['title'],'edition_key':key,'cloud_count':checks['cloud'],'source_count':checks['expected'],'source':'local','source_sha256':source['source_sha256'],'checks':checks,'path':str(path.relative_to(ROOT))})
    (OUT/'comparison_summary.json').write_text(json.dumps({'cloud_host':cloud_data['host'],'mode':'GET-only source-to-cloud comparison','editions':summaries},ensure_ascii=False,indent=2),encoding='utf-8')
    print(json.dumps({'output_dir':str(OUT.relative_to(ROOT)),'editions':len(summaries),'local_source_comparisons':sum(x['source']=='local' for x in summaries),'missing_pinned_sources':sum(x['source']=='missing' for x in summaries),'all_exact':sum(x.get('checks',{}).get('text_mismatches')==[] and x.get('checks',{}).get('hash_mismatches')==[] and x.get('checks',{}).get('missing_in_cloud')==[] and x.get('checks',{}).get('extra_in_cloud')==[] for x in summaries if x['source']=='local')},ensure_ascii=False,indent=2))

def slug(value):
    import re
    s=re.sub(r'[^A-Za-z0-9]+','_',value).strip('_').lower()
    return (s[:90] or hashlib.sha256(value.encode('utf-8')).hexdigest()[:16])+'_comparison.md'

if __name__=='__main__': main()
