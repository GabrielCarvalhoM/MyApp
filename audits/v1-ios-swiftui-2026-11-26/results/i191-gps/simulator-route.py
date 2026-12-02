# #191 synthetic simulator route: the replay's parametric loop (ellipse + wiggles), scaled to 2500 m, as waypoints. No real track.
import math, sys
LAT0, LON0, MLAT = -23.55, -46.63, 111195.0
def raw(u): return (330*math.cos(u)+35*math.cos(7*u), 250*math.sin(u)+30*math.sin(5*u))
def geo(p, k): return (LAT0 + p[1]*k/MLAT, LON0 + p[0]*k/(MLAT*math.cos(math.radians(LAT0))))
def hav(a, b):
    r=6371000.0; p=math.pi/180; dl=(b[0]-a[0])*p; dn=(b[1]-a[1])*p
    h=math.sin(dl/2)**2+math.cos(a[0]*p)*math.cos(b[0]*p)*math.sin(dn/2)**2; return 2*r*math.asin(min(1,math.sqrt(h)))
def length(pts): return sum(hav(a,b) for a,b in zip(pts,pts[1:]))
N=int(sys.argv[1]) if len(sys.argv)>1 else 500
dense=[geo(raw(2*math.pi*i/40000),1) for i in range(40001)]
k=2500/length(dense)
pts=[geo(raw(2*math.pi*i/N),k) for i in range(N+1)]
print(f"# waypoints={len(pts)} polyline_m={length(pts):.1f} curve_m={length([geo(raw(2*math.pi*i/40000),k) for i in range(40001)]):.1f}", file=sys.stderr)
for a in pts: print(f"{a[0]:.7f},{a[1]:.7f}")
