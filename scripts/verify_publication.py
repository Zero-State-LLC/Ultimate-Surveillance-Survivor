#!/usr/bin/env python3
"""Read-only verification of private remote, main commit and seeded issue graph."""
import json, re, subprocess, sys
from pathlib import Path
ROOT = Path(__file__).resolve().parents[1]
REPO = 'Zero-State-LLC/Ultimate-Surveillance-Survivor'

def command(*args):
    result = subprocess.run(args, cwd=ROOT, encoding='utf-8', capture_output=True)
    if result.returncode:
        raise RuntimeError(f'{args[0]} {args[1]} failed: {result.stderr.strip()}')
    return result.stdout.strip()

def verify():
    p = json.loads((ROOT / 'plan.json').read_text(encoding='utf-8'))
    if p['repo'] != REPO or p['visibility'] != 'private':
        raise RuntimeError('Unexpected plan destination.')
    remote = json.loads(command('gh','repo','view',REPO,'--json','nameWithOwner,visibility,url'))
    if remote['nameWithOwner'].lower() != REPO.lower() or remote['visibility'] != 'PRIVATE':
        raise RuntimeError('Remote identity or privacy check failed.')
    origin = command('git','remote','get-url','origin')
    allowed = {'https://github.com/'+REPO, 'git@github.com:'+REPO, 'ssh://git@github.com/'+REPO}
    if origin.removesuffix('.git') not in allowed:
        raise RuntimeError('Wrong origin.')
    head = command('git','rev-parse','HEAD')
    main = command('git','ls-remote','origin','refs/heads/main').split()
    if len(main) != 2 or main[0] != head:
        raise RuntimeError('Remote main does not equal the local bootstrap HEAD.')
    rows = json.loads(command('gh','issue','list','--repo',REPO,'--state','all','--limit','1000','--json','number,title,body,url,state,labels'))
    expected = {'[WF-MAP] Ultimate implementation readiness':'wayfinder:map', '[USS-SPEC] Ultimate Surveillance Survivor implementation specification':'ready-for-agent'}
    tickets = p['wayfinder']+p['implementation']
    for t in tickets:
        i=t['id']; expected[f'[{i}] {t["title"]}']='wayfinder:'+t['type'] if i.startswith('WF-') else ('ready-for-human' if i=='U-24' else 'ready-for-agent')
    by = {}
    for row in rows:
        title=row['title']
        if title in expected:
            if title in by: raise RuntimeError(f'Duplicate issue: {title}')
            by[title]=row
    missing=set(expected)-set(by)
    if missing: raise RuntimeError('Missing issues: '+', '.join(sorted(missing)))
    for title,label in expected.items():
        row=by[title]
        if row['state']=='OPEN' and label not in {x['name'] for x in row['labels']}:
            raise RuntimeError(f'Open seeded issue lacks expected label: {title}')
    ids={t['id']:by[f'[{t["id"]}] {t["title"]}'] for t in tickets}
    for t in tickets:
        row=ids[t['id']]; body=row['body']; parent=by['[WF-MAP] Ultimate implementation readiness' if t['id'].startswith('WF-') else '[USS-SPEC] Ultimate Surveillance Survivor implementation specification']['number']
        if not re.search(r'(?m)^Part of #'+str(parent)+r'\b',body): raise RuntimeError(f'Missing parent body reference for {t["id"]}')
        block_line=next((s for s in body.splitlines() if s.startswith('**Blocked by:**')), '')
        for b in t['blocked_by']:
            if not re.search(r'#'+str(ids[b]['number'])+r'\b',block_line): raise RuntimeError(f'Missing dependency body reference: {t["id"]} -> {b}')
    print(f'PASS: {remote["url"]} is private; remote main matches {head}; {len(by)} seeded issue identities, open labels and dependency body references verified.')
    print('Native issue relationships: reconcile any bootstrap warnings before claiming tickets. No runtime or release gate is implied.')
if __name__=='__main__':
    try: verify()
    except (RuntimeError, ValueError, OSError, KeyError) as exc:
        print('STOP:',exc,file=sys.stderr);sys.exit(1)
