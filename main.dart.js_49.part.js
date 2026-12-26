((a,b)=>{a[b]=a[b]||{}})(self,"$__dart_deferred_initializers__")
$__dart_deferred_initializers__.current=function(a,b,c,$){var J,A,C,D={
cZ3(d,e,f,g){var x,w=new A.P(0,0,0+e.a,0+e.b)
$.a9()
x=A.ah()
x.seW(new A.dd(C.ba,C.aZ,C.ao,f,g,null).fv(w))
d.di(w,x)},
cZ0(d,e,f,g,h){var x,w=A.k5(e,f)
$.a9()
x=A.ah()
x.seW(new A.jw(C.W,0.5,C.ao,null,0,A.a([g.P(h),g.P(0)],y.c),null,null).fv(w))
d.cF(e,f,x)},
dHH(d,e,f,g,h,i){var x,w,v,u,t,s,r,q,p,o,n,m=$.a9(),l=A.ah()
l.r=g.P(i).gq()
x=f.a*0.9
for(w=e.a,v=e.b,u=h*3.141592653589793*2*0.15,t=y.a,m=m.r,s=0;s<12;++s){r=s/12*3.141592653589793*2+u
q=A.a([],t)
p=new A.aJ(m,C.x,null,null,q)
q.push(new A.b3(w,v))
p.b9()
o=r-0.04
o=new A.av(w+Math.cos(o)*x,v+Math.sin(o)*x)
q.push(o)
n=p.f
if(n!=null)o.bi(n)
p.b9()
o=r+0.04
o=new A.av(w+Math.cos(o)*x,v+Math.sin(o)*x)
q.push(o)
n=p.f
if(n!=null)o.bi(n)
p.b9()
o=new A.cC()
q.push(o)
q=p.f
if(q!=null)o.bi(q)
p.b9()
d.aN(p,l)}},
dHG(d,e,f,g,h,i){var x,w,v,u,t,s,r,q=new A.p8()
q.qO(i)
x=$.a9()
w=A.a([],y.a)
v=new A.aJ(x.r,C.x,null,null,w)
x=e.b
v.F(new A.b3(0,x))
v.F(new A.av(0,f))
for(u=e.a,t=1;t<=6;++t){s=new A.cs(u*(t-0.5)/6,f-g*(0.4+q.hg()),u*t/6,f-g*q.hg()*0.5)
w.push(s)
r=v.f
if(r!=null)s.bi(r)
v.b9()}v.F(new A.av(u,x))
v.F(new A.cC())
$.a9()
x=A.ah()
x.r=h.gq()
d.aN(v,x)},
Zv(d,a0,a1,a2,a3,a4,a5,a6){var x,w,v,u,t,s,r,q,p,o,n,m,l,k,j,i,h,g,f=null,e=new A.p8()
e.qO(a4)
x=$.a9()
w=A.ah()
w.r=a3.gq()
v=y.a
u=new A.aJ(x.r,C.x,f,f,A.a([],v))
u.F(new A.b3(0,a1-a2*0.08))
x=a0.a
u.F(new A.av(x,a1-a2*0.1))
t=a0.b
u.F(new A.av(x,t))
u.F(new A.av(0,t))
u.F(new A.cC())
d.aN(u,w)
for(x+=20,s=-20;s<x;){r=a2*(0.55+e.hg()*0.45)
q=r*(a6?0.22:0.34)*a5
p=a1-r
t=$.a9()
o=A.a([],v)
n=new A.aJ(t.r,C.x,f,f,o)
if(a6){o.push(new A.b3(s,a1))
n.b9()
t=new A.av(s+q*0.35,p+r*0.35)
o.push(t)
m=n.f
if(m!=null)t.bi(m)
n.b9()
t=new A.av(s+q*0.5,p)
o.push(t)
m=n.f
if(m!=null)t.bi(m)
n.b9()
t=new A.av(s+q*0.65,p+r*0.28)
o.push(t)
m=n.f
if(m!=null)t.bi(m)
n.b9()
t=new A.av(s+q,a1)
o.push(t)
m=n.f
if(m!=null)t.bi(m)
n.b9()
t=new A.cC()
o.push(t)
o=n.f
if(o!=null)t.bi(o)
n.b9()}else{for(t=s+q/2,m=r*0.34,l=0;l<4;){k=p+r*(l/4)*0.8;++l
j=new A.b3(t,k)
o.push(j)
i=n.f
if(i!=null)j.bi(i)
n.b9()
j=q*(0.45+0.55*l/4)/2
i=k+m
h=new A.av(t+j,i)
o.push(h)
g=n.f
if(g!=null)h.bi(g)
n.b9()
j=new A.av(t-j,i)
o.push(j)
i=n.f
if(i!=null)j.bi(i)
n.b9()
j=new A.cC()
o.push(j)
i=n.f
if(i!=null)j.bi(i)
n.b9()}t-=q*0.05
m=r*0.2
j=a1-m
m=new A.lm(new A.P(t,j,t+q*0.1,j+m))
o.push(m)
t=n.f
if(t!=null)m.bi(t)
n.b9()}d.aN(n,w)
s+=q*(0.45+e.hg()*0.5)}},
cZ1(d,e,f,g,h,i,j){var x,w,v,u,t,s,r,q
for(x=h+i,w=e.a,v=w*0.3,u=w*0.9,t=y.c,s=0;s<3;++s){r=A.hs(new A.t(C.e.a5(x+s/3,1)*w*1.6-v,f),g,u)
$.a9()
q=new A.db(C.aE,C.aB,C.aK,C.aL,C.aI)
q.seW(new A.jw(C.W,0.5,C.ao,null,0,A.a([B.Ws.P(j),B.Ws.P(0)],t),null,null).fv(r))
d.kP(r,q)}},
dHF(d,e,f){var x,w,v,u,t,s,r,q,p,o=new A.p8()
o.qO(97)
x=$.a9()
w=A.a([],y.a)
v=new A.aJ(x.r,C.x,null,null,w)
x=e.b
v.F(new A.b3(0,x))
v.F(new A.av(0,f))
for(u=e.a,t=x*0.03,s=0;s<u;){r=u*(0.03+o.hg()*0.05)
q=new A.av(s+r*0.5,f-x*(0.04+o.hg()*0.16))
w.push(q)
p=v.f
if(p!=null)q.bi(p)
v.b9()
s+=r
q=new A.av(s,f-t*o.hg())
w.push(q)
p=v.f
if(p!=null)q.bi(p)
v.b9()}v.F(new A.av(u,x))
v.F(new A.cC())
$.a9()
x=A.ah()
x.r=B.bn8.gq()
d.aN(v,x)},
cZ2(d,e,f,g,h,i,j,k,a0){var x,w,v,u,t,s,r,q,p,o,n,m,l=new A.p8()
l.qO(i)
for(x=e.a,w=e.b,v=h*8,u=0;u<f;++u){t=l.hg()
s=l.hg()
r=l.hg()
q=l.hg()
p=l.hg()
o=k?C.e.a5(s-h*(0.3+r*0.7)*2,1):s
if(o<0)++o
n=C.e.a5(t+Math.sin((h+p)*3.141592653589793*2)*0.01,1)
m=a0?0.25+0.75*(0.5+0.5*Math.sin((v+p)*3.141592653589793*2)):0.7
$.a9()
r=new A.db(C.aE,C.aB,C.aK,C.aL,C.aI)
r.r=g.P(m).gq()
r.y=B.btR
d.cF(new A.t(n*x,o*w),0.6+q*j,r)}},
Ww:function Ww(d,e,f){this.c=d
this.d=e
this.a=f},
b2d:function b2d(d,e){var _=this
_.d=$
_.fh$=d
_.bF$=e
_.c=_.a=null},
b0w:function b0w(d,e,f,g){var _=this
_.b=d
_.c=e
_.d=f
_.a=g},
amR:function amR(){}},B
J=c[1]
A=c[0]
C=c[2]
D=a.updateHolder(c[47],D)
B=c[172]
D.Ww.prototype={
a0(){return new D.b2d(null,null)}}
D.b2d.prototype={
ga1c(){var x,w=this,v=w.d
if(v===$){x=A.c2(null,B.br4,null,1,null,w)
w.d!==$&&A.au()
w.d=x
v=x}return v},
cr(){var x,w,v=this
v.e9()
x=v.c
x.toString
if(A.aD(x,C.Fx,y.k).w.ax){x=v.ga1c()
x.dI()
x.sq(0.3)}else{x=v.ga1c()
w=x.r
if(!(w!=null&&w.a!=null))x.zZ()}},
m(){this.ga1c().m()
this.b6e()},
B(d){var x=null,w=this.a.c,v=this.ga1c()
return new A.f_(!0,new A.jx(A.ed(C.jG,x,x,new D.b0w(w,v,this.a.d,v),C.a9),x),x)}}
D.b0w.prototype={
aW(d,e){var x,w,v,u,t,s,r,q,p,o=this.c.x
o===$&&A.b()
x=d.c
J.bl(x.save())
w=e.a
v=e.b
u=0+w
t=0+v
x.clipRect(A.fB(new A.P(0,0,u,t)),$.km()[1],!0)
switch(this.b.a){case 0:D.cZ3(d,e,B.bLk,B.bNb)
s=new A.t(w*0.56,v*0.66)
D.cZ0(d,s,w*0.45,C.Wq,0.55)
D.dHH(d,s,e,B.bnc,o,0.1)
$.a9()
r=A.ah()
r.r=B.blt.gq()
d.cF(s,w*0.075,r)
D.dHG(d,e,v*0.7,v*0.06,B.bhM,3)
D.Zv(d,e,v*0.78,v*0.2,B.bgg,11,0.9,!1)
D.Zv(d,e,v*0.88,v*0.28,B.bjD,23,1,!1)
D.Zv(d,e,v*1.02,v*0.42,B.bi6,37,1.2,!1)
D.cZ2(d,e,26,B.bhD,o,5,2.2,!0,!1)
break
case 1:D.cZ3(d,e,B.bJr,C.a23)
D.cZ0(d,new A.t(w*0.2,v*0.78),w*0.6,B.bkt,0.35)
D.Zv(d,e,v*0.7,v*0.26,B.bl1,41,0.8,!1)
D.cZ1(d,e,v*0.66,v*0.12,o,0,0.18)
D.Zv(d,e,v*0.84,v*0.34,B.bf6,53,1,!1)
D.cZ1(d,e,v*0.8,v*0.14,o,0.37,0.22)
D.Zv(d,e,v*1.03,v*0.48,B.bcF,67,1.3,!1)
D.cZ1(d,e,v*0.95,v*0.1,o,0.71,0.16)
D.cZ2(d,e,14,B.biw,o,9,1.8,!1,!0)
break
case 2:D.cZ3(d,e,B.bM7,B.bSq)
s=new A.t(w*0.5,v*0.46)
q=w*0.12
D.cZ0(d,s,q*3.2,B.bgX,0.6)
$.a9()
w=A.ah()
w.r=B.bmp.gq()
d.cF(s,q*1.06,w)
w=A.ah()
w.r=B.bme.gq()
d.cF(s,q,w)
D.dHF(d,e,v*0.72)
D.Zv(d,e,v*1.02,v*0.3,B.bit,71,1.4,!0)
D.cZ2(d,e,34,B.bkg,o,13,2,!0,!0)
p=C.e.a5(o*6,1)
if(p>0.93){o=A.ah()
o.r=C.r.P((1-(p-0.93)/0.07)*0.12).gq()
d.di(new A.P(0,0,u,t),o)}break}o=this.d
if(o>0){$.a9()
w=A.ah()
w.r=C.q.P(C.e.ba(o,0,1)).gq()
d.di(new A.P(0,0,u,t),w)}x.restore()},
ew(d){return d.b!==this.b||d.d!==this.d}}
D.amR.prototype={
m(){var x=this,w=x.bF$
if(w!=null)w.V(x.ghC())
x.bF$=null
x.ap()},
cD(){this.dJ()
this.dF()
this.hD()}}
var z=a.updateTypes([]);(function aliases(){var x=D.amR.prototype
x.b6e=x.m})();(function inheritance(){var x=a.mixinHard,w=a.inherit
w(D.Ww,A.J)
w(D.amR,A.a7)
w(D.b2d,D.amR)
w(D.b0w,A.rC)
x(D.amR,A.fz)})()
A.ft(b.typeUniverse,JSON.parse('{"Ww":{"J":[],"f":[]},"b2d":{"a7":["Ww"]},"b0w":{"aN":[]}}'))
var y={c:A.N("w<u>"),a:A.N("w<fO>"),h:A.N("w<Q>"),k:A.N("hd")};(function constants(){var x=a.makeConstList
B.bcF=new A.u(1,0.03137254901960784,0.058823529411764705,0.07058823529411765,C.f)
B.bf6=new A.u(1,0.08627450980392157,0.1450980392156863,0.16470588235294117,C.f)
B.bgg=new A.u(1,0.41568627450980394,0.3254901960784314,0.4745098039215686,C.f)
B.bgX=new A.u(1,1,0.23137254901960785,0.16470588235294117,C.f)
B.bhD=new A.u(1,1,0.8901960784313725,0.6274509803921569,C.f)
B.bhM=new A.u(1,0.6039215686274509,0.48627450980392156,0.6196078431372549,C.f)
B.bi6=new A.u(1,0.10588235294117647,0.08627450980392157,0.14901960784313725,C.f)
B.bit=new A.u(1,0.043137254901960784,0.00784313725490196,0.0196078431372549,C.f)
B.biw=new A.u(1,1,0.2901960784313726,0.2,C.f)
B.Ws=new A.u(1,0.792156862745098,0.8392156862745098,0.8392156862745098,C.f)
B.bjD=new A.u(1,0.23137254901960785,0.1843137254901961,0.30980392156862746,C.f)
B.bkg=new A.u(1,1,0.5411764705882353,0.23921568627450981,C.f)
B.bkt=new A.u(1,0.5411764705882353,0.12549019607843137,0.09411764705882353,C.f)
B.bl1=new A.u(1,0.16470588235294117,0.23921568627450981,0.25098039215686274,C.f)
B.blt=new A.u(1,1,0.9450980392156862,0.7803921568627451,C.f)
B.bme=new A.u(1,0.08627450980392157,0.01568627450980392,0.0392156862745098,C.f)
B.bmp=new A.u(1,1,0.41568627450980394,0.23921568627450981,C.f)
B.bn8=new A.u(1,0.16470588235294117,0.01568627450980392,0.043137254901960784,C.f)
B.bnc=new A.u(1,1,0.9019607843137255,0.6588235294117647,C.f)
B.a7l=x([0.55,1],y.h)
B.br4=new A.bb(24e6)
B.btR=new A.oi(C.aF,1.2)
B.bjq=new A.u(1,0.027450980392156862,0.050980392156862744,0.06274509803921569,C.f)
B.bjl=new A.u(1,0.07450980392156863,0.13333333333333333,0.14901960784313725,C.f)
B.bnq=new A.u(1,0.16862745098039217,0.23137254901960785,0.23137254901960785,C.f)
B.bnd=new A.u(1,0.24313725490196078,0.14901960784313725,0.14901960784313725,C.f)
B.bJr=x([B.bjq,B.bjl,B.bnq,B.bnd],y.c)
B.bkA=new A.u(1,0.10980392156862745,0.16470588235294117,0.30196078431372547,C.f)
B.blV=new A.u(1,0.3607843137254902,0.2901960784313726,0.49019607843137253,C.f)
B.biC=new A.u(1,0.9411764705882353,0.596078431372549,0.41568627450980394,C.f)
B.bk7=new A.u(1,1,0.8588235294117647,0.5568627450980392,C.f)
B.bLk=x([B.bkA,B.blV,B.biC,B.bk7],y.c)
B.bhF=new A.u(1,0.054901960784313725,0.00784313725490196,0.027450980392156862,C.f)
B.bls=new A.u(1,0.23921568627450981,0.023529411764705882,0.06274509803921569,C.f)
B.bfD=new A.u(1,0.6196078431372549,0.06666666666666667,0.12549019607843137,C.f)
B.bf_=new A.u(1,0.8862745098039215,0.2627450980392157,0.17254901960784313,C.f)
B.bM7=x([B.bhF,B.bls,B.bfD,B.bf_],y.c)
B.bNb=x([0,0.35,0.72,1],y.h)
B.bSq=x([0,0.4,0.78,1],y.h)
B.Wt=new A.u(1,0.8549019607843137,0.8666666666666667,0.8901960784313725,C.f)})()};
(a=>{a["BmwejYDsM5ZtdqzyZOq737SWC/s="]=a.current})($__dart_deferred_initializers__);