((a,b)=>{a[b]=a[b]||{}})(self,"$__dart_deferred_initializers__")
$__dart_deferred_initializers__.current=function(a,b,c,$){var J,A,C,E,B={cKf:function cKf(){},aHv:function aHv(d){this.a=d},R4:function R4(d,e,f){this.c=d
this.d=e
this.a=f},bbC:function bbC(d,e,f){this.a=d
this.b=e
this.c=f},
dnq(d){var x,w,v,u,t,s,r,q,p,o,n=y.s,m=A.a([],n),l=null
try{l=C.a4.fe(d,null)}catch(w){v=A.af(w)
if(y.Y.b(v)){x=v
return new B.p7(D.a4X,A.a(["JSON inv\xe1lido: "+x.goq()],n))}else throw w}if(!y.f.b(l))return D.bab
u=A.a([],y.h)
t=A.ai(y.N)
s=l.h(0,"cases")
n=y.j.b(s)
if(!n)m.push("Falta la lista \xabcases\xbb.")
v=A.pi(J.p2(n?s:C.fa,200),0,y.z)
r=J.a4(v.a)
q=v.b
v=new A.fW(r,q,A.y(v).i("fW<1>"))
while(v.p()){n=v.c
n=n>=0?new A.I(q+n,r.gD()):A.X(A.d8())
p="Caso "+(n.a+1)
o=B.dno(n.b,p,m)
if(o==null)continue
n=o.a
if(!t.C(0,n)){m.push(p+": id repetido \xab"+n+"\xbb.")
continue}u.push(o)}if(typeof l.h(0,"pack")=="string")A.aa(l.h(0,"pack"))
if(typeof l.h(0,"title")=="string")A.aa(l.h(0,"title"))
return new B.p7(u,m)},
y7(d,e){return typeof d.h(0,e)=="string"?C.c.T(A.aa(d.h(0,e))):""},
dno(a0,a1,a2){var x,w,v,u,t,s,r,q,p,o,n,m,l,k,j,i,h,g="references",f="vancouver",e="url",d=y.f
if(!d.b(a0)){a2.push(a1+": no es un objeto.")
return null}x=a2.length
w=B.y7(a0,"id")
v=B.y7(a0,"title")
u=A.cRc(a0.h(0,"mode"))
t=A.eO(a0.h(0,"version"))?A.cA(a0.h(0,"version")):0
s=w.length===0
r=s?a1:a1+" (\xab"+w+"\xbb)"
if(s)a2.push(r+": falta \xabid\xbb.")
if(v.length===0)a2.push(r+": falta \xabtitle\xbb.")
s=u==null
if(s)a2.push(r+": \xabmode\xbb debe ser guardia o investigacion.")
if(t<1)a2.push(r+": \xabversion\xbb debe ser un entero \u2265 1.")
q=A.a([],y.R)
p=y.j
o=J.a4(p.b(a0.h(0,g))?p.a(a0.h(0,g)):C.fa)
n=r+": referencia sin \xabvancouver\xbb o sin enlace https."
while(o.p()){m=o.gD()
l=!1
if(d.b(m))if((typeof m.h(0,f)=="string"?C.c.T(A.aa(m.h(0,f))):"").length!==0)l=C.c.bd(typeof m.h(0,e)=="string"?C.c.T(A.aa(m.h(0,e))):"","https://")
if(l){l=typeof m.h(0,f)=="string"?C.c.T(A.aa(m.h(0,f))):""
q.push(new B.ape(l,typeof m.h(0,e)=="string"?C.c.T(A.aa(m.h(0,e))):""))}else a2.push(n)}if(q.length===0)a2.push(r+": necesita al menos una referencia verificable.")
k=A.a([],y.q)
j=A.ai(y.N)
d=p.b(a0.h(0,"steps"))?p.a(a0.h(0,"steps")):C.fa
d=A.pi(d,0,y.z)
p=J.a4(d.a)
o=d.b
d=new A.fW(p,o,A.y(d).i("fW<1>"))
n=r+", paso "
l=r+": paso repetido \xab"
while(d.p()){i=d.c
i=i>=0?new A.I(o+i,p.gD()):A.X(A.d8())
h=B.dnp(i.b,n+(i.a+1),q.length,u,a2)
if(h==null)continue
i=h.a
if(!j.C(0,i))a2.push(l+i+"\xbb.")
k.push(h)}if(!C.b.cj(k,new B.bco()))a2.push(r+": necesita al menos una pregunta.")
if(a2.length!==x||s)return null
return new B.BC(w,t,u,v,B.y7(a0,"specialty"),B.y7(a0,"summary"),k,q,B.y7(a0,"updated"))},
d14(d){var x,w,v=A.a([],y.s)
if(y.j.b(d))for(x=J.a4(d);x.p();){w=x.gD()
if(typeof w=="string"&&C.c.T(w).length!==0)v.push(C.c.T(w))}return v},
dnp(a7,a8,a9,b0,b1){var x,w,v,u,t,s,r,q,p,o,n,m,l,k,j,i,h,g,f,e="id",d="text",a0="name",a1="result",a2=": la explicaci\xf3n necesita referencias.",a3="findings",a4="explanation",a5="feedback",a6=y.f
if(!a6.b(a7)){b1.push(a8+": no es un objeto.")
return null}x=B.y7(a7,e)
w=J.i(a7.h(0,"type"),"orders")?D.tH:D.px
if(x.length===0)b1.push(a8+": falta \xabid\xbb.")
v=B.y7(a7,d)
if(v.length===0)b1.push(a8+": falta \xabtext\xbb.")
u=A.a([],y.t)
t=y.j
if(t.b(a7.h(0,"refs")))for(s=J.a4(t.a(a7.h(0,"refs")));s.p();){r=s.gD()
if(A.eO(r))u.push(r)}for(s=u.length,q=a8+": cita la referencia ",p=0;p<u.length;u.length===s||(0,A.x)(u),++p){r=u[p]
if(r<1||r>a9)b1.push(q+r+", que no existe.")}o=A.eO(a7.h(0,"seconds"))?A.cA(a7.h(0,"seconds")):null
if(w===D.tH){if(b0!==C.UX)b1.push(a8+": solo Investigaci\xf3n puede pedir estudios.")
n=A.a([],y.F)
t=J.a4(t.b(a7.h(0,"studies"))?t.a(a7.h(0,"studies")):C.fa)
s=a8+": estudio incompleto (id, name, result)."
while(t.p()){m=t.gD()
q=!1
if(a6.b(m))if((typeof m.h(0,e)=="string"?C.c.T(A.aa(m.h(0,e))):"").length!==0)if((typeof m.h(0,a0)=="string"?C.c.T(A.aa(m.h(0,a0))):"").length!==0)q=(typeof m.h(0,a1)=="string"?C.c.T(A.aa(m.h(0,a1))):"").length!==0
if(q){q=typeof m.h(0,e)=="string"?C.c.T(A.aa(m.h(0,e))):""
l=typeof m.h(0,a0)=="string"?C.c.T(A.aa(m.h(0,a0))):""
k=typeof m.h(0,a1)=="string"?C.c.T(A.aa(m.h(0,a1))):""
n.push(new B.y8(q,l,k,J.i(m.h(0,"useful"),!0)))}else b1.push(s)}if(n.length<2)b1.push(a8+": hacen falta al menos 2 estudios para elegir.")
if(!C.b.cj(n,new B.bcp()))b1.push(a8+": ning\xfan estudio est\xe1 marcado como \xfatil.")
if(u.length===0)b1.push(a8+a2)
return new B.Fj(x,w,v,B.d14(a7.h(0,a3)),"",C.y0,null,D.a4W,n,B.y7(a7,a4),u)}j=B.y7(a7,"question")
if(j.length===0)b1.push(a8+": falta \xabquestion\xbb.")
i=A.d16(a7.h(0,"skill"))
s=i==null
if(s)b1.push(a8+": \xabskill\xbb no v\xe1lida.")
h=A.a([],y.Q)
t=J.a4(t.b(a7.h(0,"options"))?t.a(a7.h(0,"options")):C.fa)
q=a8+": opci\xf3n incompleta (id, text, feedback)."
while(t.p()){g=t.gD()
l=!1
if(a6.b(g))if((typeof g.h(0,e)=="string"?C.c.T(A.aa(g.h(0,e))):"").length!==0)if((typeof g.h(0,d)=="string"?C.c.T(A.aa(g.h(0,d))):"").length!==0)l=(typeof g.h(0,a5)=="string"?C.c.T(A.aa(g.h(0,a5))):"").length!==0
if(l){l=typeof g.h(0,e)=="string"?C.c.T(A.aa(g.h(0,e))):""
k=typeof g.h(0,d)=="string"?C.c.T(A.aa(g.h(0,d))):""
f=J.i(g.h(0,"correct"),!0)
h.push(new B.y6(l,k,f,typeof g.h(0,a5)=="string"?C.c.T(A.aa(g.h(0,a5))):""))}else b1.push(q)}if(h.length<2)b1.push(a8+": hacen falta al menos 2 opciones.")
if(new A.ay(h,new B.bcq(),y.d).gu(0)!==1)b1.push(a8+": debe haber exactamente una opci\xf3n correcta.")
if(B.y7(a7,a4).length===0)b1.push(a8+": falta \xabexplanation\xbb.")
if(u.length===0)b1.push(a8+a2)
if(o!=null)a6=o<15||o>600
else a6=!1
if(a6)b1.push(a8+": \xabseconds\xbb debe estar entre 15 y 600.")
a6=B.d14(a7.h(0,a3))
t=s?C.y0:i
return new B.Fj(x,w,v,a6,j,t,o,h,D.bSl,B.y7(a7,a4),u)},
ape:function ape(d,e){this.a=d
this.b=e},
y6:function y6(d,e,f,g){var _=this
_.a=d
_.b=e
_.c=f
_.d=g},
y8:function y8(d,e,f,g){var _=this
_.a=d
_.b=e
_.c=f
_.d=g},
apf:function apf(d,e){this.a=d
this.b=e},
Fj:function Fj(d,e,f,g,h,i,j,k,l,m,n){var _=this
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
BC:function BC(d,e,f,g,h,i,j,k,l){var _=this
_.a=d
_.b=e
_.c=f
_.d=g
_.e=h
_.f=i
_.r=j
_.w=k
_.x=l},
bcm:function bcm(){},
p7:function p7(d,e){this.c=d
this.d=e},
bco:function bco(){},
bcp:function bcp(){},
bcq:function bcq(){}},D
J=c[1]
A=c[0]
C=c[2]
E=c[68]
B=a.updateHolder(c[35],B)
D=c[58]
B.aHv.prototype={
B(d){var x=null
return A.c2(x,D.cLx,C.u,x,x,new A.bm(C.cy.N(0.14),x,A.dK(C.cy.N(0.6),C.t,1),A.bb(10),x,x,x,C.a0),x,x,x,C.HZ,x,x,1/0)}}
B.R4.prototype={
B(d){var x,w,v,u,t,s,r,q,p,o,n=null,m=A.aT(d),l=this.c.w,k=this.d
if(k==null){x=A.a([],y.t)
for(w=1;w<=l.length;++w)x.push(w)
k=x}x=y.p
v=A.a([],x)
for(u=k.length,t=m.d,s=0;s<k.length;k.length===u||(0,A.x)(k),++s){r=k[s]
if(r>=1&&r<=l.length){q=A.k(""+r+". ",n,n,n,n,n,D.cX9,n,n,n)
p=r-1
o=A.Di(l[p].a,E.mX,n)
p=l[p]
v.push(new A.Y(C.f7,new A.ee(C.ad,C.i,C.j,C.z,n,C.aU,n,0,A.a([q,new A.eb(1,C.ba,A.a_(A.a([o,new A.ee(C.ad,C.i,C.j,C.m,n,C.aU,n,0,A.a([new A.eb(1,C.ba,A.Di(p.b,new A.Z(!0,t,n,n,n,n,12,n,n,n,n,n,n,n,n,n,n,n,n,n,n,n,n,n,n,n),n),n),A.ca(n,n,n,D.bAR,n,n,n,new B.bbC(l,r,d),n,n,n,"Copiar enlace",C.ee)],x),n)],x),C.z,n,C.i,C.j),n)],x),n),n))}}return A.a_(v,C.z,n,C.i,C.j)}}
B.ape.prototype={}
B.y6.prototype={}
B.y8.prototype={}
B.apf.prototype={
K(){return"ClinicalStepKind."+this.b}}
B.Fj.prototype={}
B.BC.prototype={
gbWw(){var x=this.r
return new A.ay(x,new B.bcm(),A.a3(x).i("ay<1>"))}}
B.p7.prototype={
eJ(d){var x,w,v,u
for(x=this.c,w=x.length,v=0;v<w;++v){u=x[v]
if(u.a===d)return u}return null}}
var z=a.updateTypes(["C(Fj)","C(y8)","C(y6)"])
B.cKf.prototype={
$1(d){return this.aUm(d)},
aUm(d){var x=0,w=A.p(y.v),v,u
var $async$$1=A.l(function(e,f){if(e===1)return A.m(f,w)
for(;;)switch(x){case 0:u=B
x=3
return A.d($.a_d().bSr("assets/clinical/casos_base.json"),$async$$1)
case 3:v=u.dnq(f)
x=1
break
case 1:return A.n(v,w)}})
return A.o($async$$1,w)},
$S:1647}
B.bbC.prototype={
$0(){var x=0,w=A.p(y.H),v=this,u
var $async$$0=A.l(function(d,e){if(d===1)return A.m(e,w)
for(;;)switch(x){case 0:x=2
return A.d(A.y9(new A.tQ(v.a[v.b-1].b)),$async$$0)
case 2:u=v.c
if(u.e!=null)A.bU(u,"Enlace copiado",null)
return A.n(null,w)}})
return A.o($async$$0,w)},
$S:5}
B.bcm.prototype={
$1(d){return d.b===D.px},
$S:z+0}
B.bco.prototype={
$1(d){return d.b===D.px},
$S:z+0}
B.bcp.prototype={
$1(d){return d.d},
$S:z+1}
B.bcq.prototype={
$1(d){return d.c},
$S:z+2};(function inheritance(){var x=a.inheritMany,w=a.inherit
x(A.e5,[B.cKf,B.bcm,B.bco,B.bcp,B.bcq])
x(A.a1,[B.aHv,B.R4])
w(B.bbC,A.f7)
x(A.F,[B.ape,B.y6,B.y8,B.Fj,B.BC,B.p7])
w(B.apf,A.tf)})()
A.fn(b.typeUniverse,JSON.parse('{"aHv":{"a1":[],"f":[]},"R4":{"a1":[],"f":[]}}'))
var y=(function rtii(){var x=A.N
return{v:x("p7"),Y:x("dd"),h:x("w<BC>"),Q:x("w<y6>"),R:x("w<ape>"),q:x("w<Fj>"),F:x("w<y8>"),s:x("w<h>"),p:x("w<f>"),t:x("w<e>"),j:x("B<@>"),f:x("D<@,@>"),N:x("h"),d:x("ay<y6>"),z:x("@"),H:x("~")}})();(function constants(){var x=a.makeConstList
D.a4X=x([],y.h)
D.bYd=x(["El paquete debe ser un objeto JSON."],y.s)
D.bab=new B.p7(D.a4X,D.bYd)
D.px=new B.apf(0,"question")
D.tH=new B.apf(1,"orders")
D.bAR=new A.aH(C.Zw,16,null,null,null)
D.a4W=x([],y.Q)
D.bSl=x([],y.F)
D.bxM=new A.a7(62269,"MaterialIcons",null,!1)
D.bBl=new A.aH(D.bxM,18,null,null,null)
D.d2T=new A.L("SIMULACI\xd3N: caso ficticio con fines educativos. No describe a ning\xfan paciente real y no sustituye el juicio cl\xednico, las gu\xedas vigentes ni la supervisi\xf3n docente.",null,E.mX,null,null,null,null,null,null,null,null)
D.bt7=new A.eb(1,C.ba,D.d2T,null)
D.bVA=x([D.bBl,C.aI,D.bt7],y.p)
D.cLx=new A.ee(C.ad,C.i,C.j,C.z,null,C.aU,null,0,D.bVA,null)
D.Du=new B.aHv(null)
D.cX9=new A.Z(!0,null,null,null,null,null,12.5,C.a6,null,null,null,null,null,null,null,null,null,null,null,null,null,null,null,null,null,null)})();(function lazyInitializers(){var x=a.lazyFinal
x($,"e0m","cQf",()=>A.m2(new B.cKf(),null,!1,null,null,y.v))})()};
(a=>{a["rqSuVFUvxYDo15OmUzZ13OlmXS0="]=a.current})($__dart_deferred_initializers__);