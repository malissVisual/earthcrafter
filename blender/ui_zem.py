# Obrázky UI (okna ze země, kamenná destička) do složky ui/. Spuštění: blender -b --factory-startup --python blender/ui_zem.py
# Za -- jdou jména dílů, které se mají udělat (bez nich všechny): ... -- kamen zem_menu
import bpy, numpy as np, math, sys, time, os
OUT=os.path.join(os.path.dirname(os.path.abspath(__file__)),"..","ui"); only=sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else []
sc=bpy.context.scene
def srgb(h):
    c=np.array([int(h[i:i+2],16)/255 for i in (1,3,5)]);return np.where(c<=.04045,c/12.92,((c+.055)/1.055)**2.4)
def noise(x,y,scale,seed,octv=4):
    out=0;amp=1;tot=0
    for o in range(octv):
        g=np.random.default_rng(seed+o).random((256,256));u=x/scale+1000.3;v=y/scale+1000.7
        i=np.floor(u).astype(int);j=np.floor(v).astype(int);a=u-i;b=v-j;a=a*a*(3-2*a);b=b*b*(3-2*b);i%=256;j%=256;k=(i+1)%256;l=(j+1)%256
        out=out+amp*((g[i,j]*(1-a)+g[k,j]*a)*(1-b)+(g[i,l]*(1-a)+g[k,l]*a)*b);tot+=amp;amp*=.5;scale/=2
    return out/tot*2-1
def mat(bump,scale,rough):
    m=bpy.data.materials.new("m");m.use_nodes=True;n=m.node_tree;b=n.nodes["Principled BSDF"];b.inputs["Roughness"].default_value=rough
    a=n.nodes.new("ShaderNodeVertexColor");a.layer_name="C";n.links.new(a.outputs[0],b.inputs["Base Color"])
    if bump:
        t=n.nodes.new("ShaderNodeTexNoise");t.inputs["Scale"].default_value=scale;t.inputs["Detail"].default_value=6
        c=n.nodes.new("ShaderNodeTexCoord");n.links.new(c.outputs["Object"],t.inputs["Vector"])
        u=n.nodes.new("ShaderNodeBump");u.inputs["Strength"].default_value=bump;u.inputs["Distance"].default_value=.03;n.links.new(t.outputs[0],u.inputs["Height"]);n.links.new(u.outputs[0],b.inputs["Normal"])
    return m
def mesh(v,f,c,m):
    me=bpy.data.meshes.new("x");me.from_pydata((np.asarray(v)/100).tolist(),[],f);a=me.color_attributes.new("C","FLOAT_COLOR","POINT")
    c=np.asarray(c);a.data.foreach_set("color",np.c_[c,np.ones(len(c))].astype(np.float32).ravel());me.shade_smooth();me.materials.append(m)
    o=bpy.data.objects.new("x",me);sc.collection.objects.link(o);return o
def sdf(x,y,w,h,r):
    qx=np.abs(x)-w/2+r;qy=np.abs(y)-h/2+r;return np.hypot(np.maximum(qx,0),np.maximum(qy,0))+np.minimum(np.maximum(qx,qy),0)-r
def slab(w,h,r,step,B,colf,wob=0,rough=.8,bump=.2,bs=6,rim=0,sink=0,surf=0,seed=1):
    xs=np.arange(-w/2-12,w/2+12+step,step);ys=np.arange(-h/2-12,h/2+12+step,step);X,Y=np.meshgrid(xs,ys,indexing="ij")
    D=sdf(X,Y,w,h,r)+wob*noise(X,Y,46,seed)+wob*.45*noise(X,Y,13,seed+9)
    gx,gy=np.gradient(D,step);g2=np.maximum(gx*gx+gy*gy,.3);out=D>0;k=np.where(out,D/g2,0);PX=X-gx*k;PY=Y-gy*k
    keep=D<step*1.5;t=np.clip(-D/B,0,1);Z=B*np.sqrt(1-(1-t)**2)+surf*noise(X,Y,18,seed+3)*t
    if rim:
        s=np.clip((-D-rim)/7,0,1);s=s*s*(3-2*s);Z=Z*(1-s)+(B-sink+surf*.12*noise(X,Y,60,seed+5))*s
    else: s=np.zeros_like(D)
    C=colf(X,Y,D,s);idx=-np.ones(X.shape,int);idx[keep]=np.arange(keep.sum())
    q=np.stack([idx[:-1,:-1],idx[1:,:-1],idx[1:,1:],idx[:-1,1:]],-1).reshape(-1,4);q=q[(q>=0).all(1)]
    return mesh(np.c_[PX[keep],PY[keep],Z[keep]],q.tolist(),C[keep],mat(bump,bs,rough))
def rocks(w,h,n,cols,z,rim,seed,ylo=.0):
    R=np.random.default_rng(seed);import bmesh
    for _ in range(n):
        s=R.uniform(3.5,rim*.62);side=R.random();p=R.uniform(-.5,.5)
        if side<.36:x,y=-w/2+rim*.55,p*h*.86-8
        elif side<.72:x,y=w/2-rim*.55,p*h*.86-8
        else:x,y=p*w*.95,-h/2+rim*.55
        bm=bmesh.new();bmesh.ops.create_icosphere(bm,subdivisions=3,radius=1);v=np.array([q.co[:] for q in bm.verts]);f=[[a.index for a in q.verts] for q in bm.faces];bm.free()
        for _ in range(9):
            d=R.normal(size=3);d/=np.linalg.norm(d);e=v@d-R.uniform(.62,.85);v-=np.outer(np.maximum(e,0),d)
        v*=s*np.array([R.uniform(1,1.4),R.uniform(.8,1),.7]);a=R.uniform(-.5,.5);v[:,:2]=v[:,:2]@np.array([[math.cos(a),-math.sin(a)],[math.sin(a),math.cos(a)]])
        c=srgb(cols[R.integers(len(cols))])*R.uniform(.8,1.15);mesh(v+[x+R.uniform(-3,3),y,z],f,np.tile(c,(len(v),1)),MR)
def grass(w,h,seed,L):
    R=np.random.default_rng(seed);V=[];F=[];C=[];a,b,cc=srgb("#2f5718"),srgb("#5d8f2a"),srgb("#8fb53f");n=int(w*5.5)
    for i in range(n):
        x=R.uniform(-w/2+3,w/2-3);down=R.random()<.3;edge=min(1,(w/2-abs(x))/10+.45);l=(R.uniform(.35,.8) if down else R.uniform(.45,1.05))*L*edge
        l*=1+.35*float(noise(np.array(x),np.array(0.),38,seed,2));z=R.uniform(20,27) if down else R.uniform(2,22);y=h/2-(R.uniform(-3,3) if down else R.uniform(-5,8));lean=R.normal(0,.3);wd=R.uniform(1.3,2.3);m=R.random();k=len(V)
        for j in range(5):
            t=j/4;yy=y+(l*(.35*t-1.15*t*t) if down else l*(t-.12*t*t));xx=x+lean*l*t*t;zz=z+(5*math.sin(t*2.4) if down else 6*t*t);ww=wd*(1-t)**.7
            col=(a*(1-t)+(b*(1-m)+cc*m)*t if not down else (b*(1-m*.6)+cc*m*.6)*(1-t*.45)+a*t*.3)
            V+=[[xx-ww,yy,zz],[xx,yy,zz+1.2],[xx+ww,yy,zz]];C+=[col]*3
            if j:q=k+j*3;F+=[[q-3,q-2,q+1,q],[q-2,q-1,q+2,q+1]]
    mesh(V,F,C,MG)
    def tc(X,Y,D,s):return np.tile(srgb("#4f7d27"),X.shape+(1,))*(1+.3*noise(X,Y,9,4))[...,None]
    o=slab(w-2,16,7,1.5,8,tc,wob=3,bump=.5,seed=seed+4);o.location=(0,(h/2-4)/100,.13)
def earth(h,bands,inner):
    def f(X,Y,D,s):
        t=.5-Y/h+.012*noise(X,Y,70,8);C=np.zeros(X.shape+(3,))
        for a,c in bands:
            k=np.clip((t-a)/.012,0,1)[...,None];C=C*(1-k)+srgb(c)*k
        C=C*(1+.28*noise(X,Y,24,3)+.16*noise(X,Y,5,6,2))[...,None];I=C*.0+srgb(inner);I=I*(1+.09*noise(X,Y,120,2)-.10*(t-.5))[...,None]
        return np.clip(C*(1-s[...,None])+I*s[...,None],0,1)
    return f
def flat(c,v=.07):
    b=srgb(c)
    def f(X,Y,D,s):return np.clip(b*(1+v*noise(X,Y,30,5)+v*.6*noise(X,Y,6,7,2))[...,None],0,1)
    return f
def shoot(name,w,h,top=0,pad=6,scale=2,samples=28):
    H=h+top+pad*2;W=w+pad*2;cd=bpy.data.cameras.new("c");cd.type="ORTHO";cd.ortho_scale=max(W,H)/100;cd.clip_end=50;c=bpy.data.objects.new("c",cd);c.location=(0,top/200,10);sc.collection.objects.link(c);sc.camera=c
    s=bpy.data.lights.new("s","SUN");s.energy=3.4;s.angle=.35;s.color=(1,.95,.86) if not name.startswith("kamen") else (1,1,1);o=bpy.data.objects.new("s",s);o.rotation_euler=(-.75,-.42,0);sc.collection.objects.link(o)
    sc.render.resolution_x=int(W*scale);sc.render.resolution_y=int(H*scale);sc.cycles.samples=samples;sc.render.filepath=f"{OUT}/{name}.png";t=time.time();bpy.ops.render.render(write_still=True);print("DONE",name,round(time.time()-t,1),flush=True)
sc.render.engine="CYCLES";sc.cycles.use_denoising=True;sc.render.film_transparent=True;sc.view_settings.view_transform="Standard";sc.render.image_settings.color_mode="RGBA";sc.cycles.max_bounces=4
try:
    p=bpy.context.preferences.addons["cycles"].preferences
    for d in ("OPTIX","CUDA","HIP","ONEAPI"):
        try:p.compute_device_type=d
        except TypeError:continue
        p.get_devices()
        if any(x.type==d for x in p.devices):
            for x in p.devices:x.use=x.type==d
            sc.cycles.device="GPU";print("GPU",d);break
except Exception as e:print(e)
wd=bpy.data.worlds.new("w");sc.world=wd;wd.use_nodes=True;wd.node_tree.nodes["Background"].inputs[0].default_value=(.75,.85,1,1);wd.node_tree.nodes["Background"].inputs[1].default_value=.55
def clear():
    for o in list(bpy.data.objects):bpy.data.objects.remove(o)
    global MR,MG;MR=mat(.35,9,.75);MG=mat(0,1,.6)
RC=["#8b7a68","#74695f","#a08c74","#6b5a4a"]
IN="#432a1b"
def okno(n,w,h,g,nr,wob=2.6,rim=13,sink=9,B=17,scale=2,s=24):
    if only and n not in only:return
    clear();slab(w,h,20,2 if w*h>150000 else 1.5,B,earth(h,[(0,"#4a3223"),(.2,"#6d4830"),(.8,"#8a5233")],IN),wob=wob,rough=.95,bump=.7,bs=9,rim=rim,sink=sink,surf=2.3,seed=w%97)
    rocks(w,h,nr,RC,B-5,rim,h%89)
    if g:grass(w,h,5,g)
    shoot(n,w,h,(g+4) if g else 0,scale=scale,samples=s)
okno("zem_okno",920,576,30,52,wob=3.2)
okno("zem_vyska",476,714,30,46,wob=3)
okno("zem_menu",660,470,30,42)
okno("zem_stred",600,240,26,28,rim=11,sink=8,B=15)
okno("zem_panel",640,136,24,20,rim=9,sink=7,B=15)
okno("zem_deska",274,72,0,0,wob=1.2,rim=6,sink=5,B=9,scale=3)
if not only or "kamen" in only:
    clear();slab(160,80,14,1,9,flat("#d8d8d8",.09),wob=.6,rough=.65,bump=.22,bs=7,surf=.7);wd.node_tree.nodes["Background"].inputs[0].default_value=(1,1,1,1);shoot("kamen",160,80,scale=3)

