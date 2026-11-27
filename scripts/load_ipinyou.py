import bz2,sqlite3,glob,sys,os,re
src,dbp=sys.argv[1],sys.argv[2]
if os.path.exists(dbp): os.remove(dbp)
db=sqlite3.connect(dbp); c=db.cursor()
c.executescript("""
create table impressions(bid_id text primary key, ts text, log_date text, log_hour int, region_id int, ad_exchange int,
  slot_width int, slot_height int, slot_visibility text, slot_format text, floor_price int, paying_price int, advertiser_id int, device text);
create table clicks(bid_id text, ts text);
create table conversions(bid_id text, ts text);
create table regions(region_id int primary key, region text);
""")
def dev(ua):
    u=ua.lower()
    return 'mobile' if re.search(r'android|iphone|ipad|mobile|symbian|windows phone',u) else 'desktop'
for f in sorted(glob.glob(src+'/imp.*.bz2')):
    rows=[]
    for line in bz2.open(f,'rt',encoding='utf-8',errors='replace'):
        p=line.rstrip('\n').split('\t')
        ts=p[1]; d=f"{ts[:4]}-{ts[4:6]}-{ts[6:8]}"
        rows.append((p[0],ts,d,int(ts[8:10]),int(p[6]),int(p[8]) if p[8].isdigit() else None,int(p[13]),int(p[14]),p[15],p[16],int(p[17]),int(p[20]),int(p[22]),dev(p[4])))
    c.executemany('insert or ignore into impressions values (?,?,?,?,?,?,?,?,?,?,?,?,?,?)',rows); print(f,len(rows),flush=True)
for kind,tbl in (('clk','clicks'),('conv','conversions')):
    for f in sorted(glob.glob(src+f'/{kind}.*.bz2')):
        rows=[(l.split('\t')[0],l.split('\t')[1]) for l in bz2.open(f,'rt',encoding='utf-8',errors='replace')]
        c.executemany(f'insert into {tbl} values (?,?)',rows)
c.executemany('insert into regions values (?,?)',[tuple(l.rstrip('\n').split('\t')) for l in open(src+'/region.en.txt')])
db.commit()
for t in ('impressions','clicks','conversions'): print(t,c.execute(f'select count(*) from {t}').fetchone())
