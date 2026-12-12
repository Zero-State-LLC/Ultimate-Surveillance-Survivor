#!/usr/bin/env python3
"""Publish the seed to the one authorized private repo; requires authenticated gh."""
import argparse, json, re, subprocess, sys
from pathlib import Path
R=Path(__file__).resolve().parents[1]
P=json.loads((R/'plan.json').read_text()); REPO=P['repo']; BASE='https://github.com/'+REPO

def run(*args, check=True):
    x=subprocess.run(args,cwd=R,encoding='utf-8',stdout=subprocess.PIPE,stderr=subprocess.PIPE)
    if check and x.returncode: raise RuntimeError(f'{args[0]} {args[1]} failed: {x.stderr.strip() or x.stdout.strip()}')
    return x

def gh(*args,check=True): return run('gh',*args,check=check)
def git(*args,check=True): return run('git',*args,check=check)
def clean(): return not git('status','--porcelain').stdout.strip()

def publish():
    gh('auth','status')
    # Never initialize inside an unrelated parent Git repo.
    top=git('rev-parse','--show-toplevel',check=False)
    if top.returncode==0 and Path(top.stdout.strip()).resolve()!=R: raise RuntimeError('Run from the standalone seed root, not inside another repository.')
    if top.returncode: git('init','-b','main')
    origin=git('remote','get-url','origin',check=False)
    if not origin.returncode and origin.stdout.strip().removesuffix('.git') not in [BASE,'git@github.com:'+REPO,'ssh://git@github.com/'+REPO]: raise RuntimeError('Refusing unrelated origin.')
    head=git('rev-parse','--verify','HEAD',check=False)
    if head.returncode:
        if not origin.returncode: raise RuntimeError('Existing origin with no local commit: clone the remote instead of overwriting.')
        # Add only files in this planning package; avoid user secrets and local caches.
        tracked=['README.md','AGENTS.md','GLOSSARY.md','GOAL.md','CODEX-HANDOFF.md','Start-Ultimate.ps1','plan.json','.gitignore','.github','specs','contracts','docs','wayfinder','.scratch','scripts']
        git('add','--',*tracked); git('commit','-m','docs: bootstrap Ultimate Surveillance Survivor specification and agent plan')
    if not clean(): raise RuntimeError('Working tree must be clean before publication.')
    view=gh('repo','view',REPO,'--json','nameWithOwner,visibility',check=False)
    if view.returncode:
        if not origin.returncode: raise RuntimeError('Origin exists but repo is unavailable; repair access instead of creating another repo.')
        # gh performs server-side permission checks; --private is deliberate.
        gh('repo','create',REPO,'--private','--description','Private next-generation Surveillance Survivor game and specifications','--source=.','--remote=origin','--push')
    else:
        info=json.loads(view.stdout)
        if info['nameWithOwner'].lower()!=REPO.lower() or info['visibility']!='PRIVATE': raise RuntimeError('Refusing non-private or mismatched destination.')
        if origin.returncode: raise RuntimeError('Remote already exists; clone it, inspect the history, and apply seed without overwriting. Refusing to adopt automatically.')
        if git('branch','--show-current').stdout.strip()!='main': raise RuntimeError('Run bootstrap from the clean main branch.')
        git('push','-u','origin','main')  # no force; conflicts fail closed
    info=json.loads(gh('repo','view',REPO,'--json','nameWithOwner,visibility').stdout)
    if info['nameWithOwner'].lower()!=REPO.lower() or info['visibility']!='PRIVATE': raise RuntimeError('Destination privacy verification failed.')
    labels={'wayfinder:map':'8b5cf6','wayfinder:research':'c4b5fd','wayfinder:task':'c4b5fd','wayfinder:prototype':'c4b5fd','wayfinder:grilling':'c4b5fd','needs-triage':'d4c5f9','needs-info':'f9d0c4','ready-for-agent':'0e8a16','ready-for-human':'fbca04','wontfix':'eeeeee'}
    existing=json.loads(gh('label','list','--repo',REPO,'--limit','1000','--json','name').stdout)
    names={x['name'] for x in existing}
    for n,c in labels.items():
        if n not in names: gh('label','create',n,'--repo',REPO,'--color',c)
    issues=json.loads(gh('issue','list','--repo',REPO,'--state','all','--limit','1000','--json','number,title,body,url,state').stdout)
    by={}
    for x in issues:
        if x['title'] in by: raise RuntimeError('Duplicate issue title; reconcile before publishing: '+x['title'])
        by[x['title']]=x
    def ensure(title,body,label):
        if title in by: return by[title]
        url=gh('issue','create','--repo',REPO,'--title',title,'--body',body,'--label',label).stdout.strip().splitlines()[-1]
        n=int(url.rstrip('/').split('/')[-1]); x={'number':n,'title':title,'body':body,'url':url,'state':'OPEN'}; by[title]=x; return x
    map_title='[WF-MAP] Ultimate implementation readiness'; spec_title='[USS-SPEC] Ultimate Surveillance Survivor implementation specification'
    map_body=(R/'wayfinder/MAP.md').read_text().replace('../docs/adr/',BASE+'/blob/main/docs/adr/')
    spec_body=(R/'.scratch/ultimate/SPEC.md').read_text()+'\n\nCanonical source: '+BASE+'/blob/main/specs/product.md'
    parents={'wayfinder':ensure(map_title,map_body,'wayfinder:map'),'implementation':ensure(spec_title,spec_body,'ready-for-agent')}
    created={}; blocks={x['id']:x for x in P['wayfinder']+P['implementation']}
    def add_ticket(i):
        if i in created: return
        x=blocks[i]
        for b in x['blocked_by']: add_ticket(b)
        k='wayfinder' if i.startswith('WF-') else 'implementation'; folder='wayfinder/tickets' if k=='wayfinder' else '.scratch/ultimate/issues'
        body=(R/folder/(i+'.md')).read_text(); refs='None (can start immediately)' if not x['blocked_by'] else ', '.join('#'+str(created[b]['number'])+' ('+blocks[b]['title']+')' for b in x['blocked_by'])
        body=re.sub(r'(?m)^\*\*Blocked by:\*\* .+$','**Blocked by:** '+refs,body)
        body='Part of #'+str(parents[k]['number'])+'\n\n'+body+'\n\nSource: '+BASE+'/blob/main/'+folder+'/'+i+'.md'
        label='wayfinder:'+x['type'] if k=='wayfinder' else ('ready-for-human' if i=='U-24' else 'ready-for-agent')
        created[i]=ensure('['+i+'] '+x['title'],body,label)
    for i in blocks: add_ticket(i)
    # API-native relationships, with explicit fallback already in issue bodies.
    dbids={}
    def dbid(n):
        if n not in dbids: dbids[n]=int(gh('api',f'repos/{REPO}/issues/{n}','--jq','.id').stdout.strip())
        return dbids[n]
    warnings=[]
    def wire(n,other,kind):
        endpoint=f'repos/{REPO}/issues/{n}/'+('sub_issues' if kind=='child' else 'dependencies/blocked_by'); field='sub_issue_id' if kind=='child' else 'issue_id'
        listing=gh('api',endpoint,'--paginate','--jq','.[].id',check=False)
        if listing.returncode:
            warnings.append(f'#{n} {kind} #{other}: native listing unavailable; body references retained.'); return
        if str(dbid(other)) in listing.stdout.split(): return
        res=gh('api','--method','POST',endpoint,'-F',f'{field}={dbid(other)}',check=False)
        if res.returncode: warnings.append(f'#{n} {kind} #{other}: native write unavailable; body references retained.')
    for i,x in blocks.items():
        n=created[i]['number']; k='wayfinder' if i.startswith('WF-') else 'implementation'; wire(parents[k]['number'],n,'child')
        for b in x['blocked_by']: wire(n,created[b]['number'],'blocker')
    print('Verified private repo:',BASE); print('Wayfinder:',parents['wayfinder']['url']); print('Implementation spec:',parents['implementation']['url']); print(f'Issue graph: {len(created)} child tickets (existing or newly published).')
    for w in warnings: print('WARNING:',w)
    if warnings: print('Native relationship gaps remain. Inspect body links and reconcile before autonomous claims.')
    print('No game build or release qualification claimed.')

def main():
    a=argparse.ArgumentParser(); g=a.add_mutually_exclusive_group(required=True);g.add_argument('--dry-run',action='store_true');g.add_argument('--publish',action='store_true'); x=a.parse_args()
    print(run(sys.executable,'scripts/validate_plan.py').stdout.strip())
    if x.dry_run:
        print(f'DRY RUN: would create private {REPO}, push clean seed main, create 2 parent issues + {len(P["wayfinder"])} decision + {len(P["implementation"])} implementation tickets, labels and native dependency links. No remote changes.'); return
    publish()
if __name__=='__main__':
    try: main()
    except (RuntimeError, OSError, ValueError) as e: print('STOP:',e,file=sys.stderr);sys.exit(1)
