# API.md ni openapi.json dan yaratadi: python3 gen_api_md.py (shu papkada)
import json,re,collections
d=json.load(open('openapi.json'));S=d['components']['schemas']
def ref(s):
    if not s: return ''
    if '$ref' in s: return s['$ref'].split('/')[-1]
    if s.get('type')=='array': return ref(s.get('items'))+'[]'
    return s.get('type','')
def schema_tbl(name):
    s=S.get(name,{});props=s.get('properties',{})
    if not props: return ''
    req=set(s.get('required',[]))
    out=['| Maydon | Tur | Majburiy |','|---|---|---|']
    for k,v in props.items(): out.append(f"| `{k}` | {ref(v) or v.get('type','')} | {'ha' if k in req else ''} |")
    return '\n'.join(out)
by=collections.OrderedDict()
for p,ops in d['paths'].items():
    for m,o in ops.items():
        if m not in('get','post','put','patch','delete'):continue
        by.setdefault((o.get('tags') or ['other'])[0],[]).append((p,m.upper(),o))
L=['# iBlog Blog API — Endpoint reference','',
 '> OpenAPI 3.0 spec\'dan avtomatik yaratilgan ([openapi.json](openapi.json), Spector). Yangilash: `Doc/backend/README.md` ga qarang.',
 '> Umumiy konventsiyalar (envelope, xatolar, pagination, auth) — [TECHNICAL.md](TECHNICAL.md#4-api-konventsiyalari).','',
 f"Jami: **{sum(len(v) for v in by.values())}** operatsiya, **{len(by)}** bo'lim.",'','## Mundarija','']
for t,ops in by.items(): L.append(f"- [{t}](#{t.lower()}) ({len(ops)})")
used=set()
for t,ops in by.items():
    L+=['',f'## {t}','']
    for p,m,o in ops:
        L+=[f"### `{m} {p}`",'']
        if o.get('summary'):L+=[o['summary'],'']
        if o.get('description'):L+=[o['description'].strip(),'']
        ps=[x for x in o.get('parameters',[]) if x['name']!='X-Real-IP']
        if ps:
            L+=['| Parametr | Joyi | Tur | Majburiy |','|---|---|---|---|']
            for x in ps:L.append(f"| `{x['name']}` | {x['in']} | {ref(x.get('schema'))} | {'ha' if x.get('required') else ''} |")
            L.append('')
        rb=o.get('requestBody')
        if rb:
            for ct,c in rb.get('content',{}).items():
                n=ref(c.get('schema'));L.append(f"**Body** (`{ct}`): `{n}`");used.add(n.rstrip('[]'))
            L.append('')
        L.append('**Javoblar:** '+', '.join(f"`{k}`" for k in o.get('responses',{})))
        src=o.get('x-spector-source')
        if src:L.append(f"  \nManba: `Backend/monolith/golang/{src['file']}:{src['line']}`")
        L.append('')
L+=['','## Request sxemalari','']
for n in sorted(used):
    t=schema_tbl(n)
    if t:L+=[f'### {n}','',t,'']
open('API.md','w').write('\n'.join(L))
