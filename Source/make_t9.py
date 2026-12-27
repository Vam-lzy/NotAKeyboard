"""Index the bundled V0.1 lexicon for native fallback, without running JavaScript."""
import json, sqlite3, sys
from pathlib import Path
with Path('Resources/lex.js').open() as source, sqlite3.connect(sys.argv[1]) as db:
    db.execute('drop table if exists words')
    db.execute('create table words (digits text primary key, entries text) without rowid')
    tables = [json.loads(next(source).split('=',1)[1].strip().rstrip(';')) for _ in range(3)]
    for digits in sorted(set().union(*tables)):
        entries={}
        for table in tables:
            for word,py,*_ in table.get(digits,[]):
                entries.setdefault(word,py)
        db.execute('insert into words values (?,?)',(digits,json.dumps(list(entries.items())[:80],ensure_ascii=False)))
    for key,word in [('486542','国家'),('64426','你好'),('486','郭')]:
        assert word in db.execute('select entries from words where digits=?',(key,)).fetchone()[0]
