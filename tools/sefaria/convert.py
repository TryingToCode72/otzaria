#!/usr/bin/env python3
"""Convert Sefaria-Export Hebrew merged JSON into an Otzaria library folder.

Usage: convert.py <json_dir> <out_library_root>
Writes <out>/אוצריא/... .txt books (Otzaria format: <h1>/<h2>.. headings,
one paragraph per line) and <out>/metadata.json for ordering.
"""
import hashlib, json, os, re, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from sefsel import sel  # (group, books.json entry) pairs

JSON_DIR, OUT = sys.argv[1], sys.argv[2]
LIB = os.path.join(OUT, 'אוצריא')

def gem(n):
    vals = [(400,'ת'),(300,'ש'),(200,'ר'),(100,'ק'),(90,'צ'),(80,'פ'),(70,'ע'),(60,'ס'),(50,'נ'),(40,'מ'),(30,'ל'),(20,'כ'),(10,'י'),(9,'ט'),(8,'ח'),(7,'ז'),(6,'ו'),(5,'ה'),(4,'ד'),(3,'ג'),(2,'ב'),(1,'א')]
    out = ''
    while n >= 400: out += 'ת'; n -= 400
    if n == 15: return out + 'טו'
    if n == 16: return out + 'טז'
    for v, l in vals:
        if v < 400 and n >= v:
            out += l; n -= v
            if n in (15, 16): return out + ('טו' if n == 15 else 'טז')
    return out

SECTION_HE = {'Chapter':'פרק','Verse':'פסוק','Mishnah':'משנה','Halakhah':'הלכה',
  'Siman':'סימן','Seif':'סעיף','Seif Katan':'סעיף קטן','Paragraph':'','Comment':'',
  'Line':'','Section':'','Daf':'דף','Page':'עמוד','Chapters':'פרק','Volume':'חלק'}

SEDER = {'Seder Zeraim':'סדר זרעים','Seder Moed':'סדר מועד','Seder Nashim':'סדר נשים',
  'Seder Nezikin':'סדר נזיקין','Seder Kodashim':'סדר קדשים','Seder Tahorot':'סדר טהרות'}
RAMBAM_SEFER = {'Introduction':'הקדמה','Sefer Madda':'ספר המדע','Sefer Ahavah':'ספר אהבה',
  'Sefer Zemanim':'ספר זמנים','Sefer Nashim':'ספר נשים','Sefer Kedushah':'ספר קדושה',
  'Sefer Haflaah':'ספר הפלאה','Sefer Zeraim':'ספר זרעים','Sefer Avodah':'ספר עבודה',
  'Sefer Korbanot':'ספר קרבנות','Sefer Taharah':'ספר טהרה','Sefer Nezikim':'ספר נזיקין',
  'Sefer Kinyan':'ספר קנין','Sefer Mishpatim':'ספר משפטים','Sefer Shoftim':'ספר שופטים'}
TANAKH_PART = {'Torah':'תורה','Prophets':'נביאים','Writings':'כתובים'}

def folder(group, cats):
    if group == 'tanakh': return ['תנך', TANAKH_PART[cats[1]]]
    if group == 'onkelos': return ['תנך', 'תרגום אונקלוס']
    if group == 'rashi_tanakh': return ['תנך', 'מפרשים', 'רש״י', TANAKH_PART.get(cats[-1], '')]
    if group == 'mishnah': return ['משנה', SEDER[cats[1]]]
    if group == 'bartenura': return ['משנה', 'מפרשים', 'ברטנורא', SEDER.get(cats[-1], '')]
    if group == 'bavli': return ['תלמוד בבלי', SEDER[cats[2]]]
    if group == 'rashi_bavli': return ['תלמוד בבלי', 'מפרשים', 'רש״י', SEDER.get(cats[-1], '')]
    if group == 'tosafot_bavli': return ['תלמוד בבלי', 'מפרשים', 'תוספות', SEDER.get(cats[-1], '')]
    if group == 'rambam': return ['הלכה', 'משנה תורה לרמב״ם', RAMBAM_SEFER.get(cats[-1], cats[-1]) if len(cats) > 2 else '']
    if group in ('sa', 'mb'): return ['הלכה', 'שולחן ערוך']
    if group == 'tur': return ['הלכה', 'טור']
    raise ValueError(group)

def safe(name):
    name = name.replace('"', '״').replace("''", '״')
    return re.sub(r'[<>:/\\|?*\x00-\x1f]', ' ', name).strip().rstrip('.')

EMPTY_I = re.compile(r'<i data-commentator[^>]*></i>')
def clean(s):
    s = EMPTY_I.sub('', s.replace('\r', ' ').replace('\n', ' '))
    return s.strip()

def label(section, idx, is_talmud_daf):
    if is_talmud_daf:
        return f'דף {gem(idx // 2 + 1)}{"." if idx % 2 == 0 else ":"}'
    he = SECTION_HE.get(section, '')
    return f'{he} {gem(idx + 1)}'.strip()

def walk(node, names, level, out, talmud, schema_nodes=None):
    """names: remaining section names for this depth."""
    if isinstance(node, str):
        t = clean(node)
        if t: out.append(t)
        return
    if isinstance(node, list):
        if len(names) <= 1:
            # leaf level: lines
            for i, item in enumerate(node):
                if isinstance(item, list):
                    walk(item, names, level, out, talmud); continue
                t = clean(item) if isinstance(item, str) else ''
                if not t: continue
                if names and names[-1] in ('Verse', 'Mishnah', 'Halakhah', 'Seif'):
                    t = f'({gem(i + 1)}) ' + t
                out.append(t)
            return
        for i, item in enumerate(node):
            if not has_text(item): continue
            out.append(f'<h{min(level,6)}>{label(names[0], i, talmud and level == 2)}</h{min(level,6)}>')
            walk(item, names[1:], level + 1, out, False)
        return
    if isinstance(node, dict):  # complex schema: titled nodes
        snodes = schema_nodes or []
        for j, (key, item) in enumerate(node.items()):
            sn = snodes[j] if j < len(snodes) and isinstance(snodes[j], dict) else {}
            if not has_text(item): continue
            title = sn.get('heTitle') or key
            if title:
                out.append(f'<h{min(level,6)}>{title}</h{min(level,6)}>')
            sub_level = level + 1 if title else level
            if isinstance(item, dict):
                walk(item, [], sub_level, out, talmud, sn.get('nodes'))
            else:
                walk(item, default_names(item), sub_level, out, talmud)

def depth_of(v):
    return 1 + depth_of(next((x for x in v if has_text(x)), '')) if isinstance(v, list) else 0

def default_names(item):
    d = depth_of(item)
    return {1: ['Paragraph'], 2: ['Siman', 'Seif'], 3: ['Siman', 'Seif', 'Comment']}.get(d, ['Section'] * (d - 1) + ['Paragraph'])

def has_text(n):
    if isinstance(n, str): return bool(n.strip())
    if isinstance(n, list): return any(has_text(x) for x in n)
    if isinstance(n, dict): return any(has_text(x) for x in n.values())
    return False

def names_of(d):
    sn = d.get('sectionNames')
    if isinstance(sn, str):
        try: sn = eval(sn, {})  # stored as python-literal string
        except Exception: sn = []
    return sn or []

TANAKH_ORDER = ['Genesis','Exodus','Leviticus','Numbers','Deuteronomy','Joshua','Judges','I Samuel','II Samuel','I Kings','II Kings','Isaiah','Jeremiah','Ezekiel','Hosea','Joel','Amos','Obadiah','Jonah','Micah','Nahum','Habakkuk','Zephaniah','Haggai','Zechariah','Malachi','Psalms','Proverbs','Job','Song of Songs','Ruth','Lamentations','Ecclesiastes','Esther','Daniel','Ezra','Nehemiah','I Chronicles','II Chronicles']
TRACTATE_ORDER = ['Berakhot','Peah','Demai','Kilayim','Sheviit','Terumot','Maasrot','Maaser Sheni','Challah','Orlah','Bikkurim','Shabbat','Eruvin','Pesachim','Shekalim','Yoma','Sukkah','Beitzah','Rosh Hashanah','Taanit','Megillah','Moed Katan','Chagigah','Yevamot','Ketubot','Nedarim','Nazir','Sotah','Gittin','Kiddushin','Bava Kamma','Bava Metzia','Bava Batra','Sanhedrin','Makkot','Shevuot','Eduyot','Avodah Zarah','Avot','Horayot','Zevachim','Menachot','Chullin','Bekhorot','Arakhin','Temurah','Keritot','Meilah','Tamid','Middot','Kinnim','Kelim','Oholot','Negaim','Parah','Tahorot','Mikvaot','Niddah','Makhshirin','Zavim','Tevul Yom','Yadayim','Oktzin']
SA_ORDER = ['Introduction','Orach Chayim','Yoreh De\'ah','Even HaEzer','Choshen Mishpat']

def order_of(group, title):
    base = re.sub(r'^(Rashi on |Onkelos |Bartenura on Mishnah |Tosafot on |Mishnah )', '', title)
    for lst in (TANAKH_ORDER, TRACTATE_ORDER):
        if base in lst: return lst.index(base) + 1
    if title.startswith('Shulchan Arukh, '):
        p = title.split(', ', 1)[1]
        return SA_ORDER.index(p) + 1 if p in SA_ORDER else 50
    if group == 'mb': return 10
    return 999

meta = []
cat_order = {'תנך':1,'משנה':2,'תלמוד בבלי':3,'הלכה':4,'תורה':1,'נביאים':2,'כתובים':3,'תרגום אונקלוס':4,'מפרשים':9}
for i,(he,_) in enumerate(SEDER.items()): pass
for i, he in enumerate(SEDER.values()): cat_order[he] = i + 1
for i, he in enumerate(RAMBAM_SEFER.values()): cat_order[he] = i + 1
cat_order.update({'משנה תורה לרמב״ם':1,'שולחן ערוך':2,'טור':3,'רש״י':1,'תוספות':2,'ברטנורא':1})

done = 0; missing = []
for group, entry in sel:
    f = os.path.join(JSON_DIR, hashlib.md5((entry['json_url'] + '\n').encode()).hexdigest()[:16] + '.json')
    if not os.path.exists(f) or os.path.getsize(f) == 0:
        missing.append(entry['title']); continue
    try:
        d = json.load(open(f, encoding='utf-8'))
    except Exception:
        missing.append(entry['title'] + ' (bad json)'); continue
    he_title = safe(d.get('heTitle') or entry['title'])
    if group == 'mishnah' and not he_title.startswith('משנה'): he_title = 'משנה ' + he_title
    names = names_of(d)
    talmud = group == 'bavli' or group in ('rashi_bavli', 'tosafot_bavli')
    lines = [f'<h1>{he_title}</h1>']
    walk(d['text'], names, 2, lines, talmud, (d.get('schema') or {}).get('nodes'))
    if len(lines) < 2:
        missing.append(entry['title'] + ' (empty)'); continue
    parts = [p for p in folder(group, entry['categories']) if p]
    dest = os.path.join(LIB, *parts)
    os.makedirs(dest, exist_ok=True)
    with open(os.path.join(dest, he_title + '.txt'), 'w', encoding='utf-8') as fh:
        fh.write('\n'.join(lines) + '\n')
    meta.append({'title': he_title, 'order': order_of(group, entry['title']),
                 'author': '', 'heShortDesc': 'מקור: ספריא (Sefaria)'})
    done += 1

for name, o in cat_order.items():
    meta.append({'title': name, 'order': o})
json.dump(meta, open(os.path.join(OUT, 'metadata.json'), 'w', encoding='utf-8'), ensure_ascii=False)
print('converted', done, 'missing', len(missing), missing[:20])
