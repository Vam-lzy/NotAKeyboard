"""Index the bundled V0.1 lexicon for native fallback, without running JavaScript."""
import json, sqlite3, sys
from pathlib import Path
with Path('Resources/lex.js').open() as source, sqlite3.connect(sys.argv[1]) as db:
    db.execute('drop table if exists words')
    db.execute('create table words (digits text primary key, entries text) without rowid')
    tables = [json.loads(next(source).split('=',1)[1].strip().rstrip(';')) for _ in range(3)]
    # Supply common multi-syllable phrases missing from the legacy index.
    extra={}
    mapping=str.maketrans('abcdefghijklmnopqrstuvwxyz','22233344455566677778889999')
    for word,py in [('还不','hai bu'),('还不错','hai bu cuo'),('还不知道','hai bu zhi dao'),('还不是','hai bu shi'),('还不好','hai bu hao'),('还不如','hai bu ru'),('还不错吧','hai bu cuo ba'),('感觉还不错','gan jue hai bu cuo')]:
        digits=py.replace(' ','').translate(mapping)
        for n in range(len(digits),5,-1):
            extra.setdefault(digits[:n],[]).append((word,py))
        extra.setdefault(digits,[]).insert(0,(word,py))
    tables.insert(0,extra)
    for digits in sorted(set().union(*tables)):
        entries={}
        for table in tables:
            for word,py,*_ in table.get(digits,[]):
                entries.setdefault(word,py)
        db.execute('insert into words values (?,?)',(digits,json.dumps(list(entries.items())[:80],ensure_ascii=False)))
    for key,word in [('486542','国家'),('64426','你好'),('486','郭'),('42428286','还不错')]:
        assert word in db.execute('select entries from words where digits=?',(key,)).fetchone()[0]
