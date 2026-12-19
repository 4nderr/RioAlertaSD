import json, urllib.request
u="https://archive-api.open-meteo.com/v1/archive?latitude=-0.2532&longitude=-79.1719&start_date=2000-01-01&end_date=2025-12-31&daily=precipitation_sum&models=era5&timezone=America%2FGuayaquil"
d=json.load(urllib.request.urlopen(u,timeout=120))["daily"]
v=[x for x in (d.get("precipitation_sum") or d.get("precipitation_sum_era5")) if x is not None]
def pct(a,p):
    a=sorted(a); i=(len(a)-1)*p/100; f=int(i); return a[f]+(a[min(f+1,len(a)-1)]-a[f])*(i-f)
print("dias",len(v),"media anual mm",round(sum(v)/len(v)*365))
print("24h  p75 p90 p95 p99:",[round(pct(v,p),1) for p in (75,90,95,99)])
a3=[sum(v[i:i+3]) for i in range(len(v)-2)]
print("72h  p75 p90 p95 p99:",[round(pct(a3,p),1) for p in (75,90,95,99)])
