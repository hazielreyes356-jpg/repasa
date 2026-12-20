((a,b)=>{a[b]=a[b]||{}})(self,"$__dart_deferred_initializers__")
$__dart_deferred_initializers__.current=function(a,b,c,$){var J,A,C,E,F,B={cGn:function cGn(){},aGa:function aGa(d){this.a=d},Qq:function Qq(d,e,f){this.c=d
this.d=e
this.a=f},b9V:function b9V(d,e,f){this.a=d
this.b=e
this.c=f},
dis(d){var x,w,v,u,t,s,r,q,p,o,n=y.s,m=A.a([],n),l=null
try{l=C.a5.fC(d,null)}catch(w){v=A.ae(w)
if(y.Y.b(v)){x=v
return new B.oL(D.a4g,A.a(["JSON inv\xe1lido: "+x.glS()],n))}else throw w}if(!y.f.b(l))return D.b8W
u=A.a([],y.h)
t=A.ah(y.N)
s=l.h(0,"cases")
n=y.j.b(s)
if(!n)m.push("Falta la lista \xabcases\xbb.")
v=A.u_(J.oG(n?s:C.f9,200),0,y.z)
r=J.a3(v.a)
q=v.b
v=new A.hH(r,q,A.y(v).i("hH<1>"))
while(v.p()){n=v.c
n=n>=0?new A.Y(q+n,r.gD()):A.Z(A.dg())
p="Caso "+(n.a+1)
o=B.diq(n.b,p,m)
if(o==null)continue
n=o.a
if(!t.C(0,n)){m.push(p+": id repetido \xab"+n+"\xbb.")
continue}u.push(o)}if(typeof l.h(0,"pack")=="string")A.a9(l.h(0,"pack"))
if(typeof l.h(0,"title")=="string")A.a9(l.h(0,"title"))
return new B.oL(u,m)},
xL(d,e){return typeof d.h(0,e)=="string"?C.c.S(A.a9(d.h(0,e))):""},
diq(a0,a1,a2){var x,w,v,u,t,s,r,q,p,o,n,m,l,k,j,i,h,g="references",f="vancouver",e="url",d=y.f
if(!d.b(a0)){a2.push(a1+": no es un objeto.")
return null}x=a2.length
w=B.xL(a0,"id")
v=B.xL(a0,"title")
u=A.cMX(a0.h(0,"mode"))
t=A.eV(a0.h(0,"version"))?A.cx(a0.h(0,"version")):0
s=w.length===0
r=s?a1:a1+" (\xab"+w+"\xbb)"
if(s)a2.push(r+": falta \xabid\xbb.")
if(v.length===0)a2.push(r+": falta \xabtitle\xbb.")
s=u==null
if(s)a2.push(r+": \xabmode\xbb debe ser guardia o investigacion.")
if(t<1)a2.push(r+": \xabversion\xbb debe ser un entero \u2265 1.")
q=A.a([],y.R)
p=y.j
o=J.a3(p.b(a0.h(0,g))?p.a(a0.h(0,g)):C.f9)
n=r+": referencia sin \xabvancouver\xbb o sin enlace https."
while(o.p()){m=o.gD()
l=!1
if(d.b(m))if((typeof m.h(0,f)=="string"?C.c.S(A.a9(m.h(0,f))):"").length!==0)l=C.c.bc(typeof m.h(0,e)=="string"?C.c.S(A.a9(m.h(0,e))):"","https://")
if(l){l=typeof m.h(0,f)=="string"?C.c.S(A.a9(m.h(0,f))):""
q.push(new B.anZ(l,typeof m.h(0,e)=="string"?C.c.S(A.a9(m.h(0,e))):""))}else a2.push(n)}if(q.length===0)a2.push(r+": necesita al menos una referencia verificable.")
k=A.a([],y.q)
j=A.ah(y.N)
d=p.b(a0.h(0,"steps"))?p.a(a0.h(0,"steps")):C.f9
d=A.u_(d,0,y.z)
p=J.a3(d.a)
o=d.b
d=new A.hH(p,o,A.y(d).i("hH<1>"))
n=r+", paso "
l=r+": paso repetido \xab"
while(d.p()){i=d.c
i=i>=0?new A.Y(o+i,p.gD()):A.Z(A.dg())
h=B.dir(i.b,n+(i.a+1),q.length,u,a2)
if(h==null)continue
i=h.a
if(!j.C(0,i))a2.push(l+i+"\xbb.")
k.push(h)}if(!C.b.co(k,new B.baG()))a2.push(r+": necesita al menos una pregunta.")
if(a2.length!==x||s)return null
return new B.B8(w,t,u,v,B.xL(a0,"specialty"),B.xL(a0,"summary"),k,q,B.xL(a0,"updated"))},
cXx(d){var x,w,v=A.a([],y.s)
if(y.j.b(d))for(x=J.a3(d);x.p();){w=x.gD()
if(typeof w=="string"&&C.c.S(w).length!==0)v.push(C.c.S(w))}return v},
dir(a7,a8,a9,b0,b1){var x,w,v,u,t,s,r,q,p,o,n,m,l,k,j,i,h,g,f,e="id",d="text",a0="name",a1="result",a2=": la explicaci\xf3n necesita referencias.",a3="findings",a4="explanation",a5="feedback",a6=y.f
if(!a6.b(a7)){b1.push(a8+": no es un objeto.")
return null}x=B.xL(a7,e)
w=J.i(a7.h(0,"type"),"orders")?D.tv:D.pk
if(x.length===0)b1.push(a8+": falta \xabid\xbb.")
v=B.xL(a7,d)
if(v.length===0)b1.push(a8+": falta \xabtext\xbb.")
u=A.a([],y.t)
t=y.j
if(t.b(a7.h(0,"refs")))for(s=J.a3(t.a(a7.h(0,"refs")));s.p();){r=s.gD()
if(A.eV(r))u.push(r)}for(s=u.length,q=a8+": cita la referencia ",p=0;p<u.length;u.length===s||(0,A.x)(u),++p){r=u[p]
if(r<1||r>a9)b1.push(q+r+", que no existe.")}o=A.eV(a7.h(0,"seconds"))?A.cx(a7.h(0,"seconds")):null
if(w===D.tv){if(b0!==C.Uq)b1.push(a8+": solo Investigaci\xf3n puede pedir estudios.")
n=A.a([],y.F)
t=J.a3(t.b(a7.h(0,"studies"))?t.a(a7.h(0,"studies")):C.f9)
s=a8+": estudio incompleto (id, name, result)."
while(t.p()){m=t.gD()
q=!1
if(a6.b(m))if((typeof m.h(0,e)=="string"?C.c.S(A.a9(m.h(0,e))):"").length!==0)if((typeof m.h(0,a0)=="string"?C.c.S(A.a9(m.h(0,a0))):"").length!==0)q=(typeof m.h(0,a1)=="string"?C.c.S(A.a9(m.h(0,a1))):"").length!==0
if(q){q=typeof m.h(0,e)=="string"?C.c.S(A.a9(m.h(0,e))):""
l=typeof m.h(0,a0)=="string"?C.c.S(A.a9(m.h(0,a0))):""
k=typeof m.h(0,a1)=="string"?C.c.S(A.a9(m.h(0,a1))):""
n.push(new B.xM(q,l,k,J.i(m.h(0,"useful"),!0)))}else b1.push(s)}if(n.length<2)b1.push(a8+": hacen falta al menos 2 estudios para elegir.")
if(!C.b.co(n,new B.baH()))b1.push(a8+": ning\xfan estudio est\xe1 marcado como \xfatil.")
if(u.length===0)b1.push(a8+a2)
return new B.EK(x,w,v,B.cXx(a7.h(0,a3)),"",C.xN,null,D.a4f,n,B.xL(a7,a4),u)}j=B.xL(a7,"question")
if(j.length===0)b1.push(a8+": falta \xabquestion\xbb.")
i=A.cXz(a7.h(0,"skill"))
s=i==null
if(s)b1.push(a8+": \xabskill\xbb no v\xe1lida.")
h=A.a([],y.Q)
t=J.a3(t.b(a7.h(0,"options"))?t.a(a7.h(0,"options")):C.f9)
q=a8+": opci\xf3n incompleta (id, text, feedback)."
while(t.p()){g=t.gD()
l=!1
if(a6.b(g))if((typeof g.h(0,e)=="string"?C.c.S(A.a9(g.h(0,e))):"").length!==0)if((typeof g.h(0,d)=="string"?C.c.S(A.a9(g.h(0,d))):"").length!==0)l=(typeof g.h(0,a5)=="string"?C.c.S(A.a9(g.h(0,a5))):"").length!==0
if(l){l=typeof g.h(0,e)=="string"?C.c.S(A.a9(g.h(0,e))):""
k=typeof g.h(0,d)=="string"?C.c.S(A.a9(g.h(0,d))):""
f=J.i(g.h(0,"correct"),!0)
h.push(new B.xK(l,k,f,typeof g.h(0,a5)=="string"?C.c.S(A.a9(g.h(0,a5))):""))}else b1.push(q)}if(h.length<2)b1.push(a8+": hacen falta al menos 2 opciones.")
if(new A.aC(h,new B.baI(),y.d).gu(0)!==1)b1.push(a8+": debe haber exactamente una opci\xf3n correcta.")
if(B.xL(a7,a4).length===0)b1.push(a8+": falta \xabexplanation\xbb.")
if(u.length===0)b1.push(a8+a2)
if(o!=null)a6=o<15||o>600
else a6=!1
if(a6)b1.push(a8+": \xabseconds\xbb debe estar entre 15 y 600.")
a6=B.cXx(a7.h(0,a3))
t=s?C.xN:i
return new B.EK(x,w,v,a6,j,t,o,h,D.bPv,B.xL(a7,a4),u)},
anZ:function anZ(d,e){this.a=d
this.b=e},
xK:function xK(d,e,f,g){var _=this
_.a=d
_.b=e
_.c=f
_.d=g},
xM:function xM(d,e,f,g){var _=this
_.a=d
_.b=e
_.c=f
_.d=g},
ao_:function ao_(d,e){this.a=d
this.b=e},
EK:function EK(d,e,f,g,h,i,j,k,l,m,n){var _=this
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
B8:function B8(d,e,f,g,h,i,j,k,l){var _=this
_.a=d
_.b=e
_.c=f
_.d=g
_.e=h
_.f=i
_.r=j
_.w=k
_.x=l},
baE:function baE(){},
oL:function oL(d,e){this.c=d
this.d=e},
baG:function baG(){},
baH:function baH(){},
baI:function baI(){}},D
J=c[1]
A=c[0]
C=c[2]
E=c[67]
F=c[170]
B=a.updateHolder(c[34],B)
D=c[57]
B.aGa.prototype={
B(d){var x=null
return A.c4(x,D.cGi,C.u,x,x,new A.bm(C.cx.R(0.14),x,A.dB(C.cx.R(0.6),C.t,1),A.bj(10),x,x,x,C.a1),x,x,x,F.Ws,x,x,1/0)}}
B.Qq.prototype={
B(d){var x,w,v,u,t,s,r,q,p,o,n=null,m=A.aV(d),l=this.c.w,k=this.d
if(k==null){x=A.a([],y.t)
for(w=1;w<=l.length;++w)x.push(w)
k=x}x=y.p
v=A.a([],x)
for(u=k.length,t=m.d,s=0;s<k.length;k.length===u||(0,A.x)(k),++s){r=k[s]
if(r>=1&&r<=l.length){q=A.m(""+r+". ",n,n,n,n,n,D.cRO,n,n,n)
p=r-1
o=A.MX(l[p].a,E.mM,n)
p=l[p]
v.push(new A.W(C.f6,new A.e4(C.ac,C.i,C.j,C.z,n,C.aO,n,0,A.a([q,new A.ej(1,C.bg,A.a2(A.a([o,new A.e4(C.ac,C.i,C.j,C.n,n,C.aO,n,0,A.a([new A.ej(1,C.bg,A.MX(p.b,new A.V(!0,t,n,n,n,n,12,n,n,n,n,n,n,n,n,n,n,n,n,n,n,n,n,n,n,n),n),n),A.cc(n,n,n,D.bys,n,n,n,new B.b9V(l,r,d),n,n,n,"Copiar enlace",C.dN)],x),n)],x),C.z,n,C.i,C.j),n)],x),n),n))}}return A.a2(v,C.z,n,C.i,C.j)}}
B.anZ.prototype={}
B.xK.prototype={}
B.xM.prototype={}
B.ao_.prototype={
J(){return"ClinicalStepKind."+this.b}}
B.EK.prototype={}
B.B8.prototype={
gbUf(){var x=this.r
return new A.aC(x,new B.baE(),A.a4(x).i("aC<1>"))}}
B.oL.prototype={
eH(d){var x,w,v,u
for(x=this.c,w=x.length,v=0;v<w;++v){u=x[v]
if(u.a===d)return u}return null}}
var z=a.updateTypes(["D(EK)","D(xM)","D(xK)"])
B.cGn.prototype={
$1(d){return this.aSU(d)},
aSU(d){var x=0,w=A.r(y.v),v,u
var $async$$1=A.n(function(e,f){if(e===1)return A.o(f,w)
for(;;)switch(x){case 0:u=B
x=3
return A.d($.alJ().bQ5("assets/clinical/casos_base.json"),$async$$1)
case 3:v=u.dis(f)
x=1
break
case 1:return A.p(v,w)}})
return A.q($async$$1,w)},
$S:1591}
B.b9V.prototype={
$0(){var x=0,w=A.r(y.H),v=this,u
var $async$$0=A.n(function(d,e){if(d===1)return A.o(e,w)
for(;;)switch(x){case 0:x=2
return A.d(A.xN(new A.tu(v.a[v.b-1].b)),$async$$0)
case 2:u=v.c
if(u.e!=null)A.bS(u,"Enlace copiado",null)
return A.p(null,w)}})
return A.q($async$$0,w)},
$S:5}
B.baE.prototype={
$1(d){return d.b===D.pk},
$S:z+0}
B.baG.prototype={
$1(d){return d.b===D.pk},
$S:z+0}
B.baH.prototype={
$1(d){return d.d},
$S:z+1}
B.baI.prototype={
$1(d){return d.c},
$S:z+2};(function inheritance(){var x=a.inheritMany,w=a.inherit
x(A.e1,[B.cGn,B.baE,B.baG,B.baH,B.baI])
x(A.a1,[B.aGa,B.Qq])
w(B.b9V,A.fc)
x(A.F,[B.anZ,B.xK,B.xM,B.EK,B.B8,B.oL])
w(B.ao_,A.rS)})()
A.fr(b.typeUniverse,JSON.parse('{"aGa":{"a1":[],"h":[]},"Qq":{"a1":[],"h":[]}}'))
var y=(function rtii(){var x=A.N
return{v:x("oL"),Y:x("da"),h:x("w<B8>"),Q:x("w<xK>"),R:x("w<anZ>"),q:x("w<EK>"),F:x("w<xM>"),s:x("w<f>"),p:x("w<h>"),t:x("w<e>"),j:x("B<@>"),f:x("C<@,@>"),N:x("f"),d:x("aC<xK>"),z:x("@"),H:x("~")}})();(function constants(){var x=a.makeConstList
D.a4g=x([],y.h)
D.bVj=x(["El paquete debe ser un objeto JSON."],y.s)
D.b8W=new B.oL(D.a4g,D.bVj)
D.pk=new B.ao_(0,"question")
D.tv=new B.ao_(1,"orders")
D.bvP=new A.a6(63084,"MaterialIcons",null,!1)
D.bys=new A.aF(D.bvP,16,null,null,null)
D.a4f=x([],y.Q)
D.bPv=x([],y.F)
D.bvo=new A.a6(62269,"MaterialIcons",null,!1)
D.byY=new A.aF(D.bvo,18,null,null,null)
D.cYt=new A.K("SIMULACI\xd3N: caso ficticio con fines educativos. No describe a ning\xfan paciente real y no sustituye el juicio cl\xednico, las gu\xedas vigentes ni la supervisi\xf3n docente.",null,E.mM,null,null,null,null,null,null,null,null)
D.bqO=new A.ej(1,C.bg,D.cYt,null)
D.bSJ=x([D.byY,C.aG,D.bqO],y.p)
D.cGi=new A.e4(C.ac,C.i,C.j,C.z,null,C.aO,null,0,D.bSJ,null)
D.Db=new B.aGa(null)
D.cRO=new A.V(!0,null,null,null,null,null,12.5,C.a6,null,null,null,null,null,null,null,null,null,null,null,null,null,null,null,null,null,null)})();(function lazyInitializers(){var x=a.lazyFinal
x($,"dVH","cLZ",()=>A.lR(new B.cGn(),null,!1,null,null,y.v))})()};
(a=>{a["j6I7gQELK4+HlAVnE1/A6jyzGmc="]=a.current})($__dart_deferred_initializers__);