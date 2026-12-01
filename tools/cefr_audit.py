#!/usr/bin/env python3
"""Match Habla's own vocabulary to the PCIC inventory (not official certification).

No PCIC inventory text is redistributed. Exact standalone lexical mentions and
weaker tokens in inventory entries are kept separate. No level is inferred from
absence, and a mention may use a different sense. No automatic app mutations.
"""
import argparse
import collections
import csv
import html.parser
import json
import pathlib
import re
import sys
import unicodedata
import urllib.request

LEVELS = ('A1','A2','B1','B2','C1','C2')
BASE = 'https://cvc.cervantes.es/ensenanza/biblioteca_ele/plan_curricular/niveles/'
PAGES = [(f'{chapter}_nociones_{kind}_inventario_{pair.lower()}.htm', pair.split('-'))
         for chapter,kind in [('08','generales'),('09','especificas')]
         for pair in ('A1-A2','B1-B2','C1-C2')]
TOKEN = re.compile(r"[a-záéíóúüñ]+", re.I)
def norm(s):
    s = ' '.join(unicodedata.normalize('NFC', s).casefold().strip().split())
    return re.sub(r'^(el|la|los|las|un|una|unos|unas)\s+', '', s)
def level_order(s):
    return LEVELS.index(s)
class Inventory(html.parser.HTMLParser):
    def __init__(self):
        super().__init__(convert_charrefs=True)
        self.stack = []
        self.table = None
        self.row = None
        self.cell = None
        self.items = []
        self.tables = []
    def handle_starttag(self, tag, attrs):
        if tag in {'br','img','hr','meta','link','input','wbr','source','col','area','base'}:
            if tag == 'br' and self.items:
                self.items[-1]['parts'].append(' ')
            return
        self.stack.append(tag)
        if tag == 'table':
            if self.table is not None:
                raise ValueError('Nested table: inspect source before trusting audit')
            self.table = []
        elif tag == 'tr' and self.table is not None:
            self.row = []
        elif tag in ('td','th') and self.row is not None:
            self.cell = {'kind':tag, 'text':[], 'items':[]}
        elif tag == 'li' and self.cell is not None:
            if self.items:
                self.items[-1]['nested'] = True
            self.items.append({'parts':[], 'nested':False, 'depth':len(self.stack)})
    def handle_data(self, data):
        if self.cell is not None:
            self.cell['text'].append(data)
            if self.items:
                item = self.items[-1]
                # Ignore prose examples and references, as opposed to headword text.
                if not set(self.stack[item['depth']:]).intersection({'em','p','a','abbr','script','style'}):
                    item['parts'].append(data)
    def handle_endtag(self, tag):
        if tag == 'li' and self.items:
            item = self.items.pop()
            if not item['nested'] and self.cell is not None:
                s = ' '.join(''.join(item['parts']).split())
                if s: self.cell['items'].append(s)
        elif tag in ('td','th') and self.cell is not None:
            self.row.append(self.cell)
            self.cell = None
            self.items = []
        elif tag == 'tr' and self.row is not None:
            self.table.append(self.row); self.row = None
        elif tag == 'table' and self.table is not None:
            self.tables.append(self.table); self.table = None
        if tag in self.stack:
            idx = len(self.stack)-1-self.stack[::-1].index(tag)
            del self.stack[idx:]
def collect(markup, expected):
    parser = Inventory(); parser.feed(markup)
    entries = collections.defaultdict(list)
    for table in parser.tables:
        verified = False
        for row in table:
            if len(row) != 2: continue
            if all(c['kind']=='th' for c in row):
                cols = [''.join(c['text']).strip().upper() for c in row]
                verified = cols == expected
            elif verified and all(c['kind']=='td' for c in row):
                for level,cell in zip(expected,row):
                    entries[level].extend(cell['items'])
    return entries
def matches(entries):
    exact, tokens = collections.defaultdict(set), collections.defaultdict(set)
    for level,items in entries.items():
        for item in items:
            for word in TOKEN.findall(item):
                tokens[norm(word)].add(level)
            for piece in re.split(r'[,;/]', item):
                # Only literal, unambiguous segments; no partial collocations.
                piece = norm(piece.strip(' .'))
                if re.fullmatch(r'[a-záéíóúüñ]+(?: [a-záéíóúüñ]+)*',piece):
                    exact[piece].add(level)
    return exact,tokens
def test():
    fixture='<table><tr><th>A1</th><th>A2</th></tr><tr><td><ul><li>mesa, silla</li><li>tener ~ frío <em>Ejemplo</em></li></ul></td><td><ul><li>lavadora</li><li>cajero automático</li></ul></td></tr></table>'
    x,t=matches(collect(fixture,['A1','A2']))
    assert x['mesa']=={'A1'} and x['lavadora']=={'A2'} and x['cajero automático']=={'A2'}
    assert 'frío' not in x and 'frío' in t and 'ejemplo' not in t
    print('Parser fixture passed')
def main():
    ap=argparse.ArgumentParser()
    ap.add_argument('--input',default='index.html')
    ap.add_argument('--out',default='cefr-audit.csv')
    ap.add_argument('--fixtures',action='store_true')
    ap.add_argument('--html-dir',help='Optional directory with legally obtained local copies of six source pages')
    args=ap.parse_args()
    test()
    if args.fixtures:return
    data=pathlib.Path(args.input).read_text(encoding='utf-8')
    rows=json.loads(re.search(r'^const VOCAB_ROWS=(.*);)
    all_entries=collections.defaultdict(list)
    for filename,levels in PAGES:
        if args.html_dir:
            markup=(pathlib.Path(args.html_dir)/filename).read_text(encoding='utf-8')
        else:
            req=urllib.request.Request(BASE+filename,headers={'User-Agent':'Habla curriculum audit (educational; one request per page)'})
            with urllib.request.urlopen(req,timeout=20) as res:
                markup=res.read().decode('utf-8',errors='strict')
        found=collect(markup,levels)
        if any(len(found[l])<30 for l in levels):
            raise ValueError(f'Parser coverage too low: {filename}; do not infer level matches')
        print(filename, {l:len(found[l]) for l in levels})
        for l,items in found.items():all_entries[l].extend(items)
    exact,tokens=matches(all_entries)
    # Source sanity checks against manually inspected official table cells.
    for key,level in [('mesa','A1'),('farmacia','A1'),('lavadora','A2'),('cajero automático','A2'),('congelador','B1'),('ático','B2')]:
        if level not in exact.get(key,set()):
            raise ValueError(f'Sanity check failed: {key} {level}; review parser')
    report=[]
    summary=collections.defaultdict(collections.Counter)
    for level,items in rows.items():
        for r in items:
            key=norm(r['word']); literal=sorted(exact.get(key,set()),key=level_order)
            weak=sorted(tokens.get(key,set()),key=level_order) if ' ' not in key else []
            if literal:
                first=literal[0]
                if level=='A0':status='preA1_course_review'
                elif level_order(first)>level_order(level):status='later_literal_mention_review'
                elif level_order(first)<level_order(level):status='earlier_literal_mention_review'
                else:status='same_level_literal_mention'
            else:
                first=''
                status='token_only_manual_review' if weak else 'no_literal_match_manual_review'
            summary[level][status]+=1
            report.append({'id':r['id'],'word':r['word'],'habla_level':level,
              'pcic_literal_levels':'|'.join(literal),'earliest_literal_mention':first,
              'pcic_token_levels':'|'.join(weak),'status':status,
              'legacy_review':str(bool(r.get('legacyReview'))).lower()})
    with open(args.out,'w',newline='',encoding='utf-8') as f:
        writer=csv.DictWriter(f,fieldnames=list(report[0]));writer.writeheader();writer.writerows(report)
    print('AUDIT SUMMARY',json.dumps(summary,ensure_ascii=False,sort_keys=True))
    print('Rows',len(report),'distinct Habla targets',len({norm(r['word']) for r in report}))
    for r in report:
        if r['status']=='later_literal_mention_review':
            print('REVIEW',r['habla_level'],r['word'],'=>',r['earliest_literal_mention'])
    print('Candidate source mentions only. Do not treat as official per-word classifications.')
if __name__=='__main__':main()
,data,re.M).group(1))
    all_entries=collections.defaultdict(list)
    for filename,levels in PAGES:
        if args.html_dir:
            markup=(pathlib.Path(args.html_dir)/filename).read_text(encoding='utf-8')
        else:
            req=urllib.request.Request(BASE+filename,headers={'User-Agent':'Habla curriculum audit (educational; one request per page)'})
            with urllib.request.urlopen(req,timeout=20) as res:
                markup=res.read().decode('utf-8',errors='strict')
        found=collect(markup,levels)
        if any(len(found[l])<30 for l in levels):
            raise ValueError(f'Parser coverage too low: {filename}; do not infer level matches')
        print(filename, {l:len(found[l]) for l in levels})
        for l,items in found.items():all_entries[l].extend(items)
    exact,tokens=matches(all_entries)
    # Source sanity checks against manually inspected official table cells.
    for key,level in [('mesa','A1'),('farmacia','A1'),('lavadora','A2'),('cajero automático','A2'),('congelador','B1'),('ático','B2')]:
        if level not in exact.get(key,set()):
            raise ValueError(f'Sanity check failed: {key} {level}; review parser')
    report=[]
    summary=collections.defaultdict(collections.Counter)
    for level,items in rows.items():
        for r in items:
            key=norm(r['word']); literal=sorted(exact.get(key,set()),key=level_order)
            weak=sorted(tokens.get(key,set()),key=level_order) if ' ' not in key else []
            if literal:
                first=literal[0]
                if level=='A0':status='preA1_course_review'
                elif level_order(first)>level_order(level):status='later_literal_mention_review'
                elif level_order(first)<level_order(level):status='earlier_literal_mention_review'
                else:status='same_level_literal_mention'
            else:
                first=''
                status='token_only_manual_review' if weak else 'no_literal_match_manual_review'
            summary[level][status]+=1
            report.append({'id':r['id'],'word':r['word'],'habla_level':level,
              'pcic_literal_levels':'|'.join(literal),'earliest_literal_mention':first,
              'pcic_token_levels':'|'.join(weak),'status':status,
              'legacy_review':str(bool(r.get('legacyReview'))).lower()})
    with open(args.out,'w',newline='',encoding='utf-8') as f:
        writer=csv.DictWriter(f,fieldnames=list(report[0]));writer.writeheader();writer.writerows(report)
    print('AUDIT SUMMARY',json.dumps(summary,ensure_ascii=False,sort_keys=True))
    print('Rows',len(report),'distinct Habla targets',len({norm(r['word']) for r in report}))
    for r in report:
        if r['status']=='later_literal_mention_review':
            print('REVIEW',r['habla_level'],r['word'],'=>',r['earliest_literal_mention'])
    print('Candidate source mentions only. Do not treat as official per-word classifications.')
if __name__=='__main__':main()
