import json, urllib.request
LAT, LON = -0.2532, -79.1719
INI, FIN = "2026-01-01", "2026-12-10"
def get(url):
    return json.load(urllib.request.urlopen(url, timeout=60))
obs = get(f"https://archive-api.open-meteo.com/v1/archive?latitude={LAT}&longitude={LON}&start_date={INI}&end_date={FIN}&daily=precipitation_sum&models=era5&timezone=America%2FGuayaquil")["daily"]
fechas, real = obs["time"], (obs.get("precipitation_sum") or obs.get("precipitation_sum_era5"))
modelos = ["ecmwf_ifs025", "gfs_seamless", "icon_seamless", "best_match"]
pron = get(f"https://historical-forecast-api.open-meteo.com/v1/forecast?latitude={LAT}&longitude={LON}&start_date={INI}&end_date={FIN}&daily=precipitation_sum&models={','.join(modelos)}&timezone=America%2FGuayaquil")["daily"]
def corr(a,b):
    n=len(a); ma=sum(a)/n; mb=sum(b)/n
    c=sum((x-ma)*(y-mb) for x,y in zip(a,b)); va=sum((x-ma)**2 for x in a)**.5; vb=sum((y-mb)**2 for y in b)**.5
    return c/(va*vb)
print("Periodo", INI, "a", FIN, "| referencia: ERA5 (reanalisis)")
print("Dias con lluvia >=20 mm en ERA5:", sum(1 for r in real if r is not None and r>=20))
for U in (10, 20):
  print(f"\n-- Umbral {U} mm/dia --")
  for m in modelos:
    p = pron.get(f"precipitation_sum_{m}") or pron.get("precipitation_sum")
    pares=[(a,b) for a,b in zip(p,real) if a is not None and b is not None]
    a=[x for x,_ in pares]; b=[y for _,y in pares]
    acier=sum(1 for x,y in pares if x>=U and y>=U); fallo=sum(1 for x,y in pares if x<U and y>=U); falsa=sum(1 for x,y in pares if x>=U and y<U)
    pod=acier/(acier+fallo) if acier+fallo else 0; far=falsa/(acier+falsa) if acier+falsa else 0
    mae=sum(abs(x-y) for x,y in pares)/len(pares)
    print(f"{m:14s} n={len(pares)} corr={corr(a,b):.2f} error_medio={mae:.1f}mm detecta={pod:.0%} falsas_alarmas={far:.0%} media_pron={sum(a)/len(a):.1f} media_real={sum(b)/len(b):.1f}")
