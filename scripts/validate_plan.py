#!/usr/bin/env python3
"""Check the original seed manifest. Use resume.py for live repository state."""
from pathlib import Path
import json, re, sys
R=Path(__file__).resolve().parents[1]
p=json.loads((R/'plan.json').read_text(encoding="utf-8")); rules=json.loads((R/'contracts/gameplay-v3.json').read_text(encoding="utf-8"))
errors=[]
def require(c,m):
    if not c: errors.append(m)
rows=p['wayfinder']+p['implementation']; ids=[x['id'] for x in rows]; by={x['id']:x for x in rows}
require(len(by)==len(ids),'duplicate ticket IDs')
require(p['repo']=='Zero-State-LLC/Ultimate-Surveillance-Survivor' and p['visibility']=='private','wrong repository target')
accept=set(re.findall(r'^\| (A\d{2}) \|', (R/'specs/acceptance.md').read_text(encoding="utf-8"),re.M))
require(accept=={f'A{i:02d}' for i in range(1,21)},'acceptance registry missing IDs')
for x in rows:
    i=x['id']; require(i not in x['blocked_by'],f'{i}: self-edge'); require(len(x['blocked_by'])==len(set(x['blocked_by'])),f'{i}: duplicate edge'); require(set(x['blocked_by'])<=set(by),f'{i}: unknown dependency'); require(set(x['acceptance'])<=accept and bool(x['acceptance']),f'{i}: invalid acceptance refs')
    f=R/('wayfinder/tickets' if i.startswith('WF-') else '.scratch/ultimate/issues')/(i+'.md'); require(f.exists(),f'{i}: missing ticket file')
    if f.exists():
        s=f.read_text(encoding="utf-8"); require(x['title'] in s and all(a in s for a in x['acceptance']),f'{i}: ticket text mismatch'); require(all(b in s for b in x['blocked_by']),f'{i}: dependency text mismatch')
    if i.startswith('WF-'): require(all(b.startswith('WF-') for b in x['blocked_by']),f'{i}: planning depends on implementation')
visited=set(); active=set(); topo=[]
def dfs(i):
    if i in active: errors.append('cycle: '+i); return
    if i in visited or i not in by: return
    active.add(i)
    for b in by[i]['blocked_by']: dfs(b)
    active.remove(i); visited.add(i); topo.append(i)
for i in ids: dfs(i)
covered=set(a for x in p['implementation'] for a in x['acceptance']); require(covered==accept,'implementation does not cover all gates')
for name,sha in p['source_pins'].items(): require(bool(re.fullmatch('[0-9a-f]{40}',sha)),f'{name}: invalid pin format')
require(rules['simulation']['tick_hz']==60,'tick rate changed'); require(len(rules['weapons'])==4,'expected four weapons'); require(list(rules['surveillance']['thresholds'].values())==sorted(rules['surveillance']['thresholds'].values()),'threshold order invalid'); require(rules['surveillance']['thresholds']['lockdown']<=rules['surveillance']['exposure_max'],'invalid lockdown threshold'); require(rules['player']['dodge_invulnerable_ticks']<=rules['player']['dodge_ticks'],'invalid dodge window'); require(rules['director']['max_sector_enemies']<=rules['director']['max_live_enemies'],'invalid sector cap')
required=['README.md','AGENTS.md','GLOSSARY.md','specs/constitution.md','specs/intent.md','specs/product.md','specs/mechanics.md','specs/tuning-and-encounters.md','docs/mechanic-migration.md','specs/architecture.md','specs/acceptance.md','contracts/interfaces.md','docs/agents/runbook.md','docs/source-audit.md','docs/benchmark-protocol.md','docs/asset-policy.md','wayfinder/MAP.md','.scratch/ultimate/SPEC.md']
for f in required: require((R/f).is_file(),'missing '+f)
# Markdown relative links outside code fences, ignore directory references and URL anchors.
for f in R.rglob('*.md'):
    if '.git' in f.parts: continue
    for m in re.finditer(r'\[[^\]]+\]\(([^)]+)\)',f.read_text(encoding="utf-8")):
        link=m.group(1).split('#',1)[0]
        if link and not re.match(r'^[a-zA-Z][a-zA-Z0-9+.-]*:',link): require((f.parent/link).exists(),f'{f.relative_to(R)}: broken link {link}')
if errors:
    print('FAIL: '+ '\n'.join(errors)); sys.exit(1)
print(f'PASS: {len(p["wayfinder"])} decision tickets, {len(p["implementation"])} implementation tickets, {len(accept)} acceptance gates, acyclic graph, complete traceability, required files and relative links.')
print('Historical seed frontier (use scripts/resume.py --check-only for live tickets):', ', '.join(x['id']+' '+x['title'] for x in rows if not x['blocked_by']))
print('NOTE: validates specification package structure only; no game build, runtime, benchmark, human review or remote publication performed.')
