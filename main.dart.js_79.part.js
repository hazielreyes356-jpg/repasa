((a,b)=>{a[b]=a[b]||{}})(self,"$__dart_deferred_initializers__")
$__dart_deferred_initializers__.current=function(a,b,c,$){var J,A,C,E,B={cLi:function cLi(){},aHV:function aHV(d){this.a=d},Rj:function Rj(d,e,f){this.c=d
this.d=e
this.a=f},bc7:function bc7(d,e,f){this.a=d
this.b=e
this.c=f},
dpe(d){var x,w,v,u,t,s,r,q,p,o,n=y.s,m=A.a([],n),l=null
try{l=C.a4.ff(d,null)}catch(w){v=A.af(w)
if(y.Y.b(v)){x=v
return new B.pa(D.a5h,A.a(["JSON inv\xe1lido: "+x.gor()],n))}else throw w}if(!y.f.b(l))return D.baE
u=A.a([],y.h)
t=A.aj(y.N)
s=l.h(0,"cases")
n=y.j.b(s)
if(!n)m.push("Falta la lista \xabcases\xbb.")
v=A.pl(J.p5(n?s:C.fb,200),0,y.z)
r=J.a4(v.a)
q=v.b
v=new A.fX(r,q,A.y(v).i("fX<1>"))
while(v.p()){n=v.c
n=n>=0?new A.I(q+n,r.gC()):A.X(A.da())
p="Caso "+(n.a+1)
o=B.dpc(n.b,p,m)
if(o==null)continue
n=o.a
if(!t.D(0,n)){m.push(p+": id repetido \xab"+n+"\xbb.")
continue}u.push(o)}if(typeof l.h(0,"pack")=="string")A.aa(l.h(0,"pack"))
if(typeof l.h(0,"title")=="string")A.aa(l.h(0,"title"))
return new B.pa(u,m)},
yd(d,e){return typeof d.h(0,e)=="string"?C.c.T(A.aa(d.h(0,e))):""},
dpc(a0,a1,a2){var x,w,v,u,t,s,r,q,p,o,n,m,l,k,j,i,h,g="references",f="vancouver",e="url",d=y.f
if(!d.b(a0)){a2.push(a1+": no es un objeto.")
return null}x=a2.length
w=B.yd(a0,"id")
v=B.yd(a0,"title")
u=A.cSn(a0.h(0,"mode"))
t=A.eP(a0.h(0,"version"))?A.cz(a0.h(0,"version")):0
s=w.length===0
r=s?a1:a1+" (\xab"+w+"\xbb)"
if(s)a2.push(r+": falta \xabid\xbb.")
if(v.length===0)a2.push(r+": falta \xabtitle\xbb.")
s=u==null
if(s)a2.push(r+": \xabmode\xbb debe ser guardia o investigacion.")
if(t<1)a2.push(r+": \xabversion\xbb debe ser un entero \u2265 1.")
q=A.a([],y.R)
p=y.j
o=J.a4(p.b(a0.h(0,g))?p.a(a0.h(0,g)):C.fb)
n=r+": referencia sin \xabvancouver\xbb o sin enlace https."
while(o.p()){m=o.gC()
l=!1
if(d.b(m))if((typeof m.h(0,f)=="string"?C.c.T(A.aa(m.h(0,f))):"").length!==0)l=C.c.bc(typeof m.h(0,e)=="string"?C.c.T(A.aa(m.h(0,e))):"","https://")
if(l){l=typeof m.h(0,f)=="string"?C.c.T(A.aa(m.h(0,f))):""
q.push(new B.apA(l,typeof m.h(0,e)=="string"?C.c.T(A.aa(m.h(0,e))):""))}else a2.push(n)}if(q.length===0)a2.push(r+": necesita al menos una referencia verificable.")
k=A.a([],y.q)
j=A.aj(y.N)
d=p.b(a0.h(0,"steps"))?p.a(a0.h(0,"steps")):C.fb
d=A.pl(d,0,y.z)
p=J.a4(d.a)
o=d.b
d=new A.fX(p,o,A.y(d).i("fX<1>"))
n=r+", paso "
l=r+": paso repetido \xab"
while(d.p()){i=d.c
i=i>=0?new A.I(o+i,p.gC()):A.X(A.da())
h=B.dpd(i.b,n+(i.a+1),q.length,u,a2)
if(h==null)continue
i=h.a
if(!j.D(0,i))a2.push(l+i+"\xbb.")
k.push(h)}if(!C.b.ci(k,new B.bcV()))a2.push(r+": necesita al menos una pregunta.")
if(a2.length!==x||s)return null
return new B.BH(w,t,u,v,B.yd(a0,"specialty"),B.yd(a0,"summary"),k,q,B.yd(a0,"updated"))},
d2r(d){var x,w,v=A.a([],y.s)
if(y.j.b(d))for(x=J.a4(d);x.p();){w=x.gC()
if(typeof w=="string"&&C.c.T(w).length!==0)v.push(C.c.T(w))}return v},
dpd(a7,a8,a9,b0,b1){var x,w,v,u,t,s,r,q,p,o,n,m,l,k,j,i,h,g,f,e="id",d="text",a0="name",a1="result",a2=": la explicaci\xf3n necesita referencias.",a3="findings",a4="explanation",a5="feedback",a6=y.f
if(!a6.b(a7)){b1.push(a8+": no es un objeto.")
return null}x=B.yd(a7,e)
w=J.i(a7.h(0,"type"),"orders")?D.tK:D.pz
if(x.length===0)b1.push(a8+": falta \xabid\xbb.")
v=B.yd(a7,d)
if(v.length===0)b1.push(a8+": falta \xabtext\xbb.")
u=A.a([],y.t)
t=y.j
if(t.b(a7.h(0,"refs")))for(s=J.a4(t.a(a7.h(0,"refs")));s.p();){r=s.gC()
if(A.eP(r))u.push(r)}for(s=u.length,q=a8+": cita la referencia ",p=0;p<u.length;u.length===s||(0,A.x)(u),++p){r=u[p]
if(r<1||r>a9)b1.push(q+r+", que no existe.")}o=A.eP(a7.h(0,"seconds"))?A.cz(a7.h(0,"seconds")):null
if(w===D.tK){if(b0!==C.Ve)b1.push(a8+": solo Investigaci\xf3n puede pedir estudios.")
n=A.a([],y.F)
t=J.a4(t.b(a7.h(0,"studies"))?t.a(a7.h(0,"studies")):C.fb)
s=a8+": estudio incompleto (id, name, result)."
while(t.p()){m=t.gC()
q=!1
if(a6.b(m))if((typeof m.h(0,e)=="string"?C.c.T(A.aa(m.h(0,e))):"").length!==0)if((typeof m.h(0,a0)=="string"?C.c.T(A.aa(m.h(0,a0))):"").length!==0)q=(typeof m.h(0,a1)=="string"?C.c.T(A.aa(m.h(0,a1))):"").length!==0
if(q){q=typeof m.h(0,e)=="string"?C.c.T(A.aa(m.h(0,e))):""
l=typeof m.h(0,a0)=="string"?C.c.T(A.aa(m.h(0,a0))):""
k=typeof m.h(0,a1)=="string"?C.c.T(A.aa(m.h(0,a1))):""
n.push(new B.ye(q,l,k,J.i(m.h(0,"useful"),!0)))}else b1.push(s)}if(n.length<2)b1.push(a8+": hacen falta al menos 2 estudios para elegir.")
if(!C.b.ci(n,new B.bcW()))b1.push(a8+": ning\xfan estudio est\xe1 marcado como \xfatil.")
if(u.length===0)b1.push(a8+a2)
return new B.Ft(x,w,v,B.d2r(a7.h(0,a3)),"",C.y4,null,D.a5g,n,B.yd(a7,a4),u)}j=B.yd(a7,"question")
if(j.length===0)b1.push(a8+": falta \xabquestion\xbb.")
i=A.d2t(a7.h(0,"skill"))
s=i==null
if(s)b1.push(a8+": \xabskill\xbb no v\xe1lida.")
h=A.a([],y.Q)
t=J.a4(t.b(a7.h(0,"options"))?t.a(a7.h(0,"options")):C.fb)
q=a8+": opci\xf3n incompleta (id, text, feedback)."
while(t.p()){g=t.gC()
l=!1
if(a6.b(g))if((typeof g.h(0,e)=="string"?C.c.T(A.aa(g.h(0,e))):"").length!==0)if((typeof g.h(0,d)=="string"?C.c.T(A.aa(g.h(0,d))):"").length!==0)l=(typeof g.h(0,a5)=="string"?C.c.T(A.aa(g.h(0,a5))):"").length!==0
if(l){l=typeof g.h(0,e)=="string"?C.c.T(A.aa(g.h(0,e))):""
k=typeof g.h(0,d)=="string"?C.c.T(A.aa(g.h(0,d))):""
f=J.i(g.h(0,"correct"),!0)
h.push(new B.yc(l,k,f,typeof g.h(0,a5)=="string"?C.c.T(A.aa(g.h(0,a5))):""))}else b1.push(q)}if(h.length<2)b1.push(a8+": hacen falta al menos 2 opciones.")
if(new A.ay(h,new B.bcX(),y.d).gu(0)!==1)b1.push(a8+": debe haber exactamente una opci\xf3n correcta.")
if(B.yd(a7,a4).length===0)b1.push(a8+": falta \xabexplanation\xbb.")
if(u.length===0)b1.push(a8+a2)
if(o!=null)a6=o<15||o>600
else a6=!1
if(a6)b1.push(a8+": \xabseconds\xbb debe estar entre 15 y 600.")
a6=B.d2r(a7.h(0,a3))
t=s?C.y4:i
return new B.Ft(x,w,v,a6,j,t,o,h,D.bSV,B.yd(a7,a4),u)},
apA:function apA(d,e){this.a=d
this.b=e},
yc:function yc(d,e,f,g){var _=this
_.a=d
_.b=e
_.c=f
_.d=g},
ye:function ye(d,e,f,g){var _=this
_.a=d
_.b=e
_.c=f
_.d=g},
apB:function apB(d,e){this.a=d
this.b=e},
Ft:function Ft(d,e,f,g,h,i,j,k,l,m,n){var _=this
_.a=d
_.b=e
_.c=f
_.d=g
_.e=h
_.f=i
_.r=j
_.w=k
_.x=l
_.y=m
_.z=n},
BH:function BH(d,e,f,g,h,i,j,k,l){var _=this
_.a=d
_.b=e
_.c=f
_.d=g
_.e=h
_.f=i
_.r=j
_.w=k
_.x=l},
bcT:function bcT(){},
pa:function pa(d,e){this.c=d
this.d=e},
bcV:function bcV(){},
bcW:function bcW(){},
bcX:function bcX(){}},D
J=c[1]
A=c[0]
C=c[2]
E=c[68]
B=a.updateHolder(c[35],B)
D=c[58]
B.aHV.prototype={
B(d){var x=null
return A.c4(x,D.cMf,C.u,x,x,new A.bn(C.cy.N(0.14),x,A.dL(C.cy.N(0.6),C.t,1),A.be(10),x,x,x,C.a0),x,x,x,C.I6,x,x,1/0)}}
B.Rj.prototype={
B(d){var x,w,v,u,t,s,r,q,p,o,n=null,m=A.aT(d),l=this.c.w,k=this.d
if(k==null){x=A.a([],y.t)
for(w=1;w<=l.length;++w)x.push(w)
k=x}x=y.p
v=A.a([],x)
for(u=k.length,t=m.d,s=0;s<k.length;k.length===u||(0,A.x)(k),++s){r=k[s]
if(r>=1&&r<=l.length){q=A.j(""+r+". ",n,n,n,n,n,D.cY1,n,n,n)
p=r-1
o=A.Dp(l[p].a,E.mZ,n)
p=l[p]
v.push(new A.Y(C.f7,new A.ee(C.ad,C.i,C.j,C.z,n,C.aU,n,0,A.a([q,new A.eb(1,C.ba,A.a_(A.a([o,new A.ee(C.ad,C.i,C.j,C.m,n,C.aU,n,0,A.a([new A.eb(1,C.ba,A.Dp(p.b,new A.Z(!0,t,n,n,n,n,12,n,n,n,n,n,n,n,n,n,n,n,n,n,n,n,n,n,n,n),n),n),A.ca(n,n,n,D.bBn,n,n,n,new B.bc7(l,r,d),n,n,n,"Copiar enlace",C.ee)],x),n)],x),C.z,n,C.i,C.j),n)],x),n),n))}}return A.a_(v,C.z,n,C.i,C.j)}}
B.apA.prototype={}
B.yc.prototype={}
B.ye.prototype={}
B.apB.prototype={
K(){return"ClinicalStepKind."+this.b}}
B.Ft.prototype={}
B.BH.prototype={
gbXn(){var x=this.r
return new A.ay(x,new B.bcT(),A.a3(x).i("ay<1>"))}}
B.pa.prototype={
eJ(d){var x,w,v,u
for(x=this.c,w=x.length,v=0;v<w;++v){u=x[v]
if(u.a===d)return u}return null}}
var z=a.updateTypes(["C(Ft)","C(ye)","C(yc)"])
B.cLi.prototype={
$1(d){return this.aUO(d)},
aUO(d){var x=0,w=A.o(y.v),v,u
var $async$$1=A.k(function(e,f){if(e===1)return A.l(f,w)
for(;;)switch(x){case 0:u=B
x=3
return A.d($.a_u().bTh("assets/clinical/casos_base.json"),$async$$1)
case 3:v=u.dpe(f)
x=1
break
case 1:return A.m(v,w)}})
return A.n($async$$1,w)},
$S:1660}
B.bc7.prototype={
$0(){var x=0,w=A.o(y.H),v=this,u
var $async$$0=A.k(function(d,e){if(d===1)return A.l(e,w)
for(;;)switch(x){case 0:x=2
return A.d(A.yf(new A.tU(v.a[v.b-1].b)),$async$$0)
case 2:u=v.c
if(u.e!=null)A.bQ(u,"Enlace copiado",null)
return A.m(null,w)}})
return A.n($async$$0,w)},
$S:5}
B.bcT.prototype={
$1(d){return d.b===D.pz},
$S:z+0}
B.bcV.prototype={
$1(d){return d.b===D.pz},
$S:z+0}
B.bcW.prototype={
$1(d){return d.d},
$S:z+1}
B.bcX.prototype={
$1(d){return d.c},
$S:z+2};(function inheritance(){var x=a.inheritMany,w=a.inherit
x(A.e6,[B.cLi,B.bcT,B.bcV,B.bcW,B.bcX])
x(A.a1,[B.aHV,B.Rj])
w(B.bc7,A.f9)
x(A.F,[B.apA,B.yc,B.ye,B.Ft,B.BH,B.pa])
w(B.apB,A.tk)})()
A.fp(b.typeUniverse,JSON.parse('{"aHV":{"a1":[],"h":[]},"Rj":{"a1":[],"h":[]}}'))
var y=(function rtii(){var x=A.M
return{v:x("pa"),Y:x("de"),h:x("w<BH>"),Q:x("w<yc>"),R:x("w<apA>"),q:x("w<Ft>"),F:x("w<ye>"),s:x("w<f>"),p:x("w<h>"),t:x("w<e>"),j:x("B<@>"),f:x("D<@,@>"),N:x("f"),d:x("ay<yc>"),z:x("@"),H:x("~")}})();(function constants(){var x=a.makeConstList
D.a5h=x([],y.h)
D.bYN=x(["El paquete debe ser un objeto JSON."],y.s)
D.baE=new B.pa(D.a5h,D.bYN)
D.pz=new B.apB(0,"question")
D.tK=new B.apB(1,"orders")
D.bBn=new A.aG(C.ZR,16,null,null,null)
D.a5g=x([],y.Q)
D.bSV=x([],y.F)
D.byg=new A.a5(62269,"MaterialIcons",null,!1)
D.bBU=new A.aG(D.byg,18,null,null,null)
D.d3O=new A.L("SIMULACI\xd3N: caso ficticio con fines educativos. No describe a ning\xfan paciente real y no sustituye el juicio cl\xednico, las gu\xedas vigentes ni la supervisi\xf3n docente.",null,E.mZ,null,null,null,null,null,null,null,null)
D.btC=new A.eb(1,C.ba,D.d3O,null)
D.bW9=x([D.bBU,C.aI,D.btC],y.p)
D.cMf=new A.ee(C.ad,C.i,C.j,C.z,null,C.aU,null,0,D.bW9,null)
D.DA=new B.aHV(null)
D.cY1=new A.Z(!0,null,null,null,null,null,12.5,C.a5,null,null,null,null,null,null,null,null,null,null,null,null,null,null,null,null,null,null)})();(function lazyInitializers(){var x=a.lazyFinal
x($,"e2L","cRp",()=>A.ls(new B.cLi(),null,!1,null,null,y.v))})()};
(a=>{a["vkAVWXoHgYd16p/SfRdPMXS0Cwg="]=a.current})($__dart_deferred_initializers__);