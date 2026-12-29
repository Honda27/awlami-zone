#!/usr/bin/env python3
# ٢٩-١٢ (main ٠٢:١٧): اختبار هندسي دقيق (ray vs AABB) لمداخل الـ٩ على كوليدرها.
# السبب: probe الـPhysicsServer3D ما سجّلش الأشكال في الفضاء (center_ray_hit=false لكل أصل)،
# فاستخدمنا تقاطع راي-صندوق بالحساب المباشر على نفس الصناديق — مع تحكّم: راي على حيطة لازم يتصدّ.
import json, sys, os
def ray_aabb(o,d,bmin,bmax):
    t0,t1=0.0,1.0
    for i in range(3):
        if abs(d[i])<1e-9:
            if o[i]<bmin[i] or o[i]>bmax[i]: return False
        else:
            ta=(bmin[i]-o[i])/d[i]; tb=(bmax[i]-o[i])/d[i]
            if ta>tb: ta,tb=tb,ta
            t0=max(t0,ta); t1=min(t1,tb)
            if t0>t1: return False
    return True
root=sys.argv[1] if len(sys.argv)>1 else "."
g=json.load(open(os.path.join(root,"data/_gaps.json")))
inside=blocked=wo=wb=0
for a in sorted(g):
    d=g[a]; sp=d["span"]; fx=d["fixed"]; ax=d["axis"]; side=d["side"]; mid=(sp[0]+sp[1])/2
    j=json.load(open(os.path.join(root,f"data/colliders_{a}.json")))
    B=[]
    for b in j.get("boxes",[]):
        c=b["box"]; B.append(((min(c[0],c[1]),min(c[2],c[3]),min(c[4],c[5])),(max(c[0],c[1]),max(c[2],c[3]),max(c[4],c[5]))))
    sgn=-1 if side in ("z0","x0") else 1
    def ray(at):
        if ax=="x": o=(at,1.0,fx+4.0*sgn); e=(at,1.0,fx-0.25*sgn)
        else: o=(fx+4.0*sgn,1.0,at); e=(fx-0.25*sgn,1.0,at)
        dv=(e[0]-o[0],e[1]-o[1],e[2]-o[2])
        return any(ray_aabb(o,dv,b[0],b[1]) for b in B)
    hit=ray(mid); ins=not hit
    inside+=ins; blocked+= (not ins)
    print("DOOR asset=%-12s side=%s width=%.2f inside=%s blocked=%s"%(a,side,sp[1]-sp[0],"yes" if ins else "no","no" if ins else "yes"))
    w=d.get("wall_at")
    if w is not None:
        wh=ray(w); wo+=wh; wb+= (not wh)
print("DOORS total=%d inside=%d blocked=%d"%(len(g),inside,blocked))
print("WALLS control blocked=%d passed=%d"%(wo,wb))
