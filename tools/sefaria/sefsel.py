import os
import json,sys
b=json.load(open(os.environ.get('SEFARIA_BOOKS_JSON', 'books.json')))['books']
h=[x for x in b if x['language']=='Hebrew' and x['versionTitle']=='merged']
def pick(x):
    c=x['categories'];t=x['title']
    if c[0]=='Tanakh' and len(c)==2 and c[1] in('Torah','Prophets','Writings'): return 'tanakh'
    if c[0]=='Tanakh' and t.startswith('Onkelos '): return 'onkelos'
    if c[0]=='Tanakh' and t.startswith('Rashi on '): return 'rashi_tanakh'
    if c[0]=='Mishnah' and len(c)==2 and c[1].startswith('Seder'): return 'mishnah'
    if c[0]=='Mishnah' and t.startswith('Bartenura on '): return 'bartenura'
    if c[:2]==['Talmud','Bavli'] and len(c)==3 and c[2].startswith('Seder'): return 'bavli'
    if c[:2]==['Talmud','Bavli'] and len(c)>3 and c[3] in('Rashi','Tosafot') and (t.startswith('Rashi on ') or t.startswith('Tosafot on ')): return c[3].lower()+'_bavli'
    if c[:2]==['Halakhah','Mishneh Torah'] and t.startswith('Mishneh Torah, '): return 'rambam'
    if t.startswith('Shulchan Arukh, ') and c==['Halakhah','Shulchan Arukh']: return 'sa'
    if t=='Mishnah Berurah': return 'mb'
    if t.startswith('Tur, ') or t=='Tur': return 'tur'
    return None
sel=[(pick(x),x) for x in h]; sel=[(g,x) for g,x in sel if g]
if __name__=='__main__':
    import collections;print(collections.Counter(g for g,x in sel))
    with open('urls.txt','w') as f:
        for g,x in sel: f.write(x['json_url']+'\n')
    for g in set(g for g,x in sel): print(g,[x['title'] for gg,x in sel if gg==g][:3], [x['categories'] for gg,x in sel if gg==g][0])
