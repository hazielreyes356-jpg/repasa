((a,b)=>{a[b]=a[b]||{}})(self,"$__dart_deferred_initializers__")
$__dart_deferred_initializers__.current=function(a,b,c,$){var J,A,C,D={
cVB(d,e,f,g){var x,w=new A.O(0,0,0+e.a,0+e.b)
$.a5()
x=A.ah()
x.seL(new A.d9(C.b7,C.aX,C.an,f,g,null).fj(w))
d.d5(w,x)},
cVy(d,e,f,g,h){var x,w=A.kz(e,f)
$.a5()
x=A.ah()
x.seL(new A.jr(C.U,0.5,C.an,null,0,A.a([g.N(h),g.N(0)],y.c),null,null).fj(w))
d.cG(e,f,x)},
dDw(d,e,f,g,h,i){var x,w,v,u,t,s,r,q,p,o,n,m=$.a5(),l=A.ah()
l.r=g.N(i).gq()
x=f.a*0.9
for(w=e.a,v=e.b,u=h*3.141592653589793*2*0.15,t=y.a,m=m.r,s=0;s<12;++s){r=s/12*3.141592653589793*2+u
q=A.a([],t)
p=new A.aI(m,C.w,null,null,q)
q.push(new A.b2(w,v))
p.b7()
o=r-0.04
o=new A.au(w+Math.cos(o)*x,v+Math.sin(o)*x)
q.push(o)
n=p.f
if(n!=null)o.bg(n)
p.b7()
o=r+0.04
o=new A.au(w+Math.cos(o)*x,v+Math.sin(o)*x)
q.push(o)
n=p.f
if(n!=null)o.bg(n)
p.b7()
o=new A.cy()
q.push(o)
q=p.f
if(q!=null)o.bg(q)
p.b7()
d.aN(p,l)}},
dDv(d,e,f,g,h,i){var x,w,v,u,t,s,r,q=new A.oW()
q.qs(i)
x=$.a5()
w=A.a([],y.a)
v=new A.aI(x.r,C.w,null,null,w)
x=e.b
v.F(new A.b2(0,x))
v.F(new A.au(0,f))
for(u=e.a,t=1;t<=6;++t){s=new A.co(u*(t-0.5)/6,f-g*(0.4+q.h3()),u*t/6,f-g*q.h3()*0.5)
w.push(s)
r=v.f
if(r!=null)s.bg(r)
v.b7()}v.F(new A.au(u,x))
v.F(new A.cy())
$.a5()
x=A.ah()
x.r=h.gq()
d.aN(v,x)},
YZ(d,a0,a1,a2,a3,a4,a5,a6){var x,w,v,u,t,s,r,q,p,o,n,m,l,k,j,i,h,g,f=null,e=new A.oW()
e.qs(a4)
x=$.a5()
w=A.ah()
w.r=a3.gq()
v=y.a
u=new A.aI(x.r,C.w,f,f,A.a([],v))
u.F(new A.b2(0,a1-a2*0.08))
x=a0.a
u.F(new A.au(x,a1-a2*0.1))
t=a0.b
u.F(new A.au(x,t))
u.F(new A.au(0,t))
u.F(new A.cy())
d.aN(u,w)
for(x+=20,s=-20;s<x;){r=a2*(0.55+e.h3()*0.45)
q=r*(a6?0.22:0.34)*a5
p=a1-r
t=$.a5()
o=A.a([],v)
n=new A.aI(t.r,C.w,f,f,o)
if(a6){o.push(new A.b2(s,a1))
n.b7()
t=new A.au(s+q*0.35,p+r*0.35)
o.push(t)
m=n.f
if(m!=null)t.bg(m)
n.b7()
t=new A.au(s+q*0.5,p)
o.push(t)
m=n.f
if(m!=null)t.bg(m)
n.b7()
t=new A.au(s+q*0.65,p+r*0.28)
o.push(t)
m=n.f
if(m!=null)t.bg(m)
n.b7()
t=new A.au(s+q,a1)
o.push(t)
m=n.f
if(m!=null)t.bg(m)
n.b7()
t=new A.cy()
o.push(t)
o=n.f
if(o!=null)t.bg(o)
n.b7()}else{for(t=s+q/2,m=r*0.34,l=0;l<4;){k=p+r*(l/4)*0.8;++l
j=new A.b2(t,k)
o.push(j)
i=n.f
if(i!=null)j.bg(i)
n.b7()
j=q*(0.45+0.55*l/4)/2
i=k+m
h=new A.au(t+j,i)
o.push(h)
g=n.f
if(g!=null)h.bg(g)
n.b7()
j=new A.au(t-j,i)
o.push(j)
i=n.f
if(i!=null)j.bg(i)
n.b7()
j=new A.cy()
o.push(j)
i=n.f
if(i!=null)j.bg(i)
n.b7()}t-=q*0.05
m=r*0.2
j=a1-m
m=new A.lh(new A.O(t,j,t+q*0.1,j+m))
o.push(m)
t=n.f
if(t!=null)m.bg(t)
n.b7()}d.aN(n,w)
s+=q*(0.45+e.h3()*0.5)}},
cVz(d,e,f,g,h,i,j){var x,w,v,u,t,s,r,q
for(x=h+i,w=e.a,v=w*0.3,u=w*0.9,t=y.c,s=0;s<3;++s){r=A.hq(new A.t(C.e.a7(x+s/3,1)*w*1.6-v,f),g,u)
$.a5()
q=new A.d7(C.aD,C.az,C.aJ,C.aK,C.aH)
q.seL(new A.jr(C.U,0.5,C.an,null,0,A.a([B.VE.N(j),B.VE.N(0)],t),null,null).fj(r))
d.kx(r,q)}},
dDu(d,e,f){var x,w,v,u,t,s,r,q,p,o=new A.oW()
o.qs(97)
x=$.a5()
w=A.a([],y.a)
v=new A.aI(x.r,C.w,null,null,w)
x=e.b
v.F(new A.b2(0,x))
v.F(new A.au(0,f))
for(u=e.a,t=x*0.03,s=0;s<u;){r=u*(0.03+o.h3()*0.05)
q=new A.au(s+r*0.5,f-x*(0.04+o.h3()*0.16))
w.push(q)
p=v.f
if(p!=null)q.bg(p)
v.b7()
s+=r
q=new A.au(s,f-t*o.h3())
w.push(q)
p=v.f
if(p!=null)q.bg(p)
v.b7()}v.F(new A.au(u,x))
v.F(new A.cy())
$.a5()
x=A.ah()
x.r=B.blE.gq()
d.aN(v,x)},
cVA(d,e,f,g,h,i,j,k,a0){var x,w,v,u,t,s,r,q,p,o,n,m,l=new A.oW()
l.qs(i)
for(x=e.a,w=e.b,v=h*8,u=0;u<f;++u){t=l.h3()
s=l.h3()
r=l.h3()
q=l.h3()
p=l.h3()
o=k?C.e.a7(s-h*(0.3+r*0.7)*2,1):s
if(o<0)++o
n=C.e.a7(t+Math.sin((h+p)*3.141592653589793*2)*0.01,1)
m=a0?0.25+0.75*(0.5+0.5*Math.sin((v+p)*3.141592653589793*2)):0.7
$.a5()
r=new A.d7(C.aD,C.az,C.aJ,C.aK,C.aH)
r.r=g.N(m).gq()
r.y=B.bsh
d.cG(new A.t(n*x,o*w),0.6+q*j,r)}},
W2:function W2(d,e,f){this.c=d
this.d=e
this.a=f},
b0P:function b0P(d,e){var _=this
_.d=$
_.f9$=d
_.bG$=e
_.c=_.a=null},
b_7:function b_7(d,e,f,g){var _=this
_.b=d
_.c=e
_.d=f
_.a=g},
alN:function alN(){}},B
J=c[1]
A=c[0]
C=c[2]
D=a.updateHolder(c[47],D)
B=c[172]
D.W2.prototype={
a0(){return new D.b0P(null,null)}}
D.b0P.prototype={
ga07(){var x,w=this,v=w.d
if(v===$){x=A.c2(null,B.bpz,null,1,null,w)
w.d!==$&&A.av()
w.d=x
v=x}return v},
cF(){var x,w,v=this
v.ed()
x=v.c
x.toString
if(A.b4(x,C.F3,y.k).w.ax){x=v.ga07()
x.ec()
x.sq(0.3)}else{x=v.ga07()
w=x.r
if(!(w!=null&&w.a!=null))x.zz()}},
m(){this.ga07().m()
this.b46()},
B(d){var x=null,w=this.a.c,v=this.ga07()
return new A.fr(!0,new A.js(A.ea(C.ju,x,x,new D.b_7(w,v,this.a.d,v),C.a9),x),x)}}
D.b_7.prototype={
aV(d,e){var x,w,v,u,t,s,r,q,p,o=this.c.x
o===$&&A.b()
x=d.c
J.bl(x.save())
w=e.a
v=e.b
u=0+w
t=0+v
x.clipRect(A.fy(new A.O(0,0,u,t)),$.kh()[1],!0)
switch(this.b.a){case 0:D.cVB(d,e,B.bJy,B.bLo)
s=new A.t(w*0.56,v*0.66)
D.cVy(d,s,w*0.45,C.VC,0.55)
D.dDw(d,s,e,B.blI,o,0.1)
$.a5()
r=A.ah()
r.r=B.bjZ.gq()
d.cG(s,w*0.075,r)
D.dDv(d,e,v*0.7,v*0.06,B.bgh,3)
D.YZ(d,e,v*0.78,v*0.2,B.beM,11,0.9,!1)
D.YZ(d,e,v*0.88,v*0.28,B.bi8,23,1,!1)
D.YZ(d,e,v*1.02,v*0.42,B.bgC,37,1.2,!1)
D.cVA(d,e,26,B.bg8,o,5,2.2,!0,!1)
break
case 1:D.cVB(d,e,B.bHG,C.a17)
D.cVy(d,new A.t(w*0.2,v*0.78),w*0.6,B.biZ,0.35)
D.YZ(d,e,v*0.7,v*0.26,B.bjx,41,0.8,!1)
D.cVz(d,e,v*0.66,v*0.12,o,0,0.18)
D.YZ(d,e,v*0.84,v*0.34,B.bdC,53,1,!1)
D.cVz(d,e,v*0.8,v*0.14,o,0.37,0.22)
D.YZ(d,e,v*1.03,v*0.48,B.bba,67,1.3,!1)
D.cVz(d,e,v*0.95,v*0.1,o,0.71,0.16)
D.cVA(d,e,14,B.bh1,o,9,1.8,!1,!0)
break
case 2:D.cVB(d,e,B.bKl,B.bQC)
s=new A.t(w*0.5,v*0.46)
q=w*0.12
D.cVy(d,s,q*3.2,B.bfs,0.6)
$.a5()
w=A.ah()
w.r=B.bkV.gq()
d.cG(s,q*1.06,w)
w=A.ah()
w.r=B.bkK.gq()
d.cG(s,q,w)
D.dDu(d,e,v*0.72)
D.YZ(d,e,v*1.02,v*0.3,B.bgZ,71,1.4,!0)
D.cVA(d,e,34,B.biM,o,13,2,!0,!0)
p=C.e.a7(o*6,1)
if(p>0.93){o=A.ah()
o.r=C.q.N((1-(p-0.93)/0.07)*0.12).gq()
d.d5(new A.O(0,0,u,t),o)}break}o=this.d
if(o>0){$.a5()
w=A.ah()
w.r=C.p.N(C.e.b8(o,0,1)).gq()
d.d5(new A.O(0,0,u,t),w)}x.restore()},
em(d){return d.b!==this.b||d.d!==this.d}}
D.alN.prototype={
m(){var x=this,w=x.bG$
if(w!=null)w.V(x.ghr())
x.bG$=null
x.av()},
cw(){this.dw()
this.dt()
this.hs()}}
var z=a.updateTypes([]);(function aliases(){var x=D.alN.prototype
x.b46=x.m})();(function inheritance(){var x=a.mixinHard,w=a.inherit
w(D.W2,A.J)
w(D.alN,A.a9)
w(D.b0P,D.alN)
w(D.b_7,A.rq)
x(D.alN,A.fF)})()
A.fn(b.typeUniverse,JSON.parse('{"W2":{"J":[],"f":[]},"b0P":{"a9":["W2"]},"b_7":{"aL":[]}}'))
var y={c:A.N("w<u>"),a:A.N("w<fM>"),h:A.N("w<R>"),k:A.N("hc")};(function constants(){var x=a.makeConstList
B.bba=new A.u(1,0.03137254901960784,0.058823529411764705,0.07058823529411765,C.f)
B.bdC=new A.u(1,0.08627450980392157,0.1450980392156863,0.16470588235294117,C.f)
B.beM=new A.u(1,0.41568627450980394,0.3254901960784314,0.4745098039215686,C.f)
B.bfs=new A.u(1,1,0.23137254901960785,0.16470588235294117,C.f)
B.bg8=new A.u(1,1,0.8901960784313725,0.6274509803921569,C.f)
B.bgh=new A.u(1,0.6039215686274509,0.48627450980392156,0.6196078431372549,C.f)
B.bgC=new A.u(1,0.10588235294117647,0.08627450980392157,0.14901960784313725,C.f)
B.bgZ=new A.u(1,0.043137254901960784,0.00784313725490196,0.0196078431372549,C.f)
B.bh1=new A.u(1,1,0.2901960784313726,0.2,C.f)
B.VE=new A.u(1,0.792156862745098,0.8392156862745098,0.8392156862745098,C.f)
B.bi8=new A.u(1,0.23137254901960785,0.1843137254901961,0.30980392156862746,C.f)
B.biM=new A.u(1,1,0.5411764705882353,0.23921568627450981,C.f)
B.biZ=new A.u(1,0.5411764705882353,0.12549019607843137,0.09411764705882353,C.f)
B.bjx=new A.u(1,0.16470588235294117,0.23921568627450981,0.25098039215686274,C.f)
B.bjZ=new A.u(1,1,0.9450980392156862,0.7803921568627451,C.f)
B.bkK=new A.u(1,0.08627450980392157,0.01568627450980392,0.0392156862745098,C.f)
B.bkV=new A.u(1,1,0.41568627450980394,0.23921568627450981,C.f)
B.blE=new A.u(1,0.16470588235294117,0.01568627450980392,0.043137254901960784,C.f)
B.blI=new A.u(1,1,0.9019607843137255,0.6588235294117647,C.f)
B.a6m=x([0.55,1],y.h)
B.bpz=new A.b8(24e6)
B.bsh=new A.o8(C.aE,1.2)
B.bhW=new A.u(1,0.027450980392156862,0.050980392156862744,0.06274509803921569,C.f)
B.bhR=new A.u(1,0.07450980392156863,0.13333333333333333,0.14901960784313725,C.f)
B.blW=new A.u(1,0.16862745098039217,0.23137254901960785,0.23137254901960785,C.f)
B.blJ=new A.u(1,0.24313725490196078,0.14901960784313725,0.14901960784313725,C.f)
B.bHG=x([B.bhW,B.bhR,B.blW,B.blJ],y.c)
B.bj5=new A.u(1,0.10980392156862745,0.16470588235294117,0.30196078431372547,C.f)
B.bkq=new A.u(1,0.3607843137254902,0.2901960784313726,0.49019607843137253,C.f)
B.bh7=new A.u(1,0.9411764705882353,0.596078431372549,0.41568627450980394,C.f)
B.biD=new A.u(1,1,0.8588235294117647,0.5568627450980392,C.f)
B.bJy=x([B.bj5,B.bkq,B.bh7,B.biD],y.c)
B.bga=new A.u(1,0.054901960784313725,0.00784313725490196,0.027450980392156862,C.f)
B.bjY=new A.u(1,0.23921568627450981,0.023529411764705882,0.06274509803921569,C.f)
B.be8=new A.u(1,0.6196078431372549,0.06666666666666667,0.12549019607843137,C.f)
B.bdv=new A.u(1,0.8862745098039215,0.2627450980392157,0.17254901960784313,C.f)
B.bKl=x([B.bga,B.bjY,B.be8,B.bdv],y.c)
B.bLo=x([0,0.35,0.72,1],y.h)
B.bQC=x([0,0.4,0.78,1],y.h)
B.VF=new A.u(1,0.8549019607843137,0.8666666666666667,0.8901960784313725,C.f)})()};
(a=>{a["mPpXRrzATztU8LIJQgi6PQSvX+8="]=a.current})($__dart_deferred_initializers__);