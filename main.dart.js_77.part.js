((a,b)=>{a[b]=a[b]||{}})(self,"$__dart_deferred_initializers__")
$__dart_deferred_initializers__.current=function(a,b,c,$){var J,A,C,E,B={cO1:function cO1(){},aIT:function aIT(d){this.a=d},RD:function RD(d,e,f){this.c=d
this.d=e
this.a=f},bdc:function bdc(d,e,f){this.a=d
this.b=e
this.c=f},
ds9(d){var x,w,v,u,t,s,r,q,p,o,n=y.s,m=A.a([],n),l=null
try{l=C.a5.fq(d,null)}catch(w){v=A.af(w)
if(y.Y.b(v)){x=v
return new B.pl(D.a63,A.a(["JSON inv\xe1lido: "+x.goJ()],n))}else throw w}if(!y.f.b(l))return D.bbO
u=A.a([],y.h)
t=A.ai(y.N)
s=l.h(0,"cases")
n=y.j.b(s)
if(!n)m.push("Falta la lista \xabcases\xbb.")
v=A.pw(J.pg(n?s:C.fk,200),0,y.z)
r=J.a4(v.a)
q=v.b
v=new A.h_(r,q,A.x(v).i("h_<1>"))
while(v.p()){n=v.c
n=n>=0?new A.I(q+n,r.gD()):A.a_(A.dd())
p="Caso "+(n.a+1)
o=B.ds7(n.b,p,m)
if(o==null)continue
n=o.a
if(!t.C(0,n)){m.push(p+": id repetido \xab"+n+"\xbb.")
continue}u.push(o)}if(typeof l.h(0,"pack")=="string")A.ab(l.h(0,"pack"))
if(typeof l.h(0,"title")=="string")A.ab(l.h(0,"title"))
return new B.pl(u,m)},
yp(d,e){return typeof d.h(0,e)=="string"?C.c.T(A.ab(d.h(0,e))):""},
ds7(a0,a1,a2){var x,w,v,u,t,s,r,q,p,o,n,m,l,k,j,i,h,g="references",f="vancouver",e="url",d=y.f
if(!d.b(a0)){a2.push(a1+": no es un objeto.")
return null}x=a2.length
w=B.yp(a0,"id")
v=B.yp(a0,"title")
u=A.cVc(a0.h(0,"mode"))
t=A.eU(a0.h(0,"version"))?A.cv(a0.h(0,"version")):0
s=w.length===0
r=s?a1:a1+" (\xab"+w+"\xbb)"
if(s)a2.push(r+": falta \xabid\xbb.")
if(v.length===0)a2.push(r+": falta \xabtitle\xbb.")
s=u==null
if(s)a2.push(r+": \xabmode\xbb debe ser guardia o investigacion.")
if(t<1)a2.push(r+": \xabversion\xbb debe ser un entero \u2265 1.")
q=A.a([],y.R)
p=y.j
o=J.a4(p.b(a0.h(0,g))?p.a(a0.h(0,g)):C.fk)
n=r+": referencia sin \xabvancouver\xbb o sin enlace https."
while(o.p()){m=o.gD()
l=!1
if(d.b(m))if((typeof m.h(0,f)=="string"?C.c.T(A.ab(m.h(0,f))):"").length!==0)l=C.c.bc(typeof m.h(0,e)=="string"?C.c.T(A.ab(m.h(0,e))):"","https://")
if(l){l=typeof m.h(0,f)=="string"?C.c.T(A.ab(m.h(0,f))):""
q.push(new B.aqu(l,typeof m.h(0,e)=="string"?C.c.T(A.ab(m.h(0,e))):""))}else a2.push(n)}if(q.length===0)a2.push(r+": necesita al menos una referencia verificable.")
k=A.a([],y.q)
j=A.ai(y.N)
d=p.b(a0.h(0,"steps"))?p.a(a0.h(0,"steps")):C.fk
d=A.pw(d,0,y.z)
p=J.a4(d.a)
o=d.b
d=new A.h_(p,o,A.x(d).i("h_<1>"))
n=r+", paso "
l=r+": paso repetido \xab"
while(d.p()){i=d.c
i=i>=0?new A.I(o+i,p.gD()):A.a_(A.dd())
h=B.ds8(i.b,n+(i.a+1),q.length,u,a2)
if(h==null)continue
i=h.a
if(!j.C(0,i))a2.push(l+i+"\xbb.")
k.push(h)}if(!C.b.cn(k,new B.be_()))a2.push(r+": necesita al menos una pregunta.")
if(a2.length!==x||s)return null
return new B.BT(w,t,u,v,B.yp(a0,"specialty"),B.yp(a0,"summary"),k,q,B.yp(a0,"updated"))},
d5k(d){var x,w,v=A.a([],y.s)
if(y.j.b(d))for(x=J.a4(d);x.p();){w=x.gD()
if(typeof w=="string"&&C.c.T(w).length!==0)v.push(C.c.T(w))}return v},
ds8(a7,a8,a9,b0,b1){var x,w,v,u,t,s,r,q,p,o,n,m,l,k,j,i,h,g,f,e="id",d="text",a0="name",a1="result",a2=": la explicaci\xf3n necesita referencias.",a3="findings",a4="explanation",a5="feedback",a6=y.f
if(!a6.b(a7)){b1.push(a8+": no es un objeto.")
return null}x=B.yp(a7,e)
w=J.i(a7.h(0,"type"),"orders")?D.ud:D.pV
if(x.length===0)b1.push(a8+": falta \xabid\xbb.")
v=B.yp(a7,d)
if(v.length===0)b1.push(a8+": falta \xabtext\xbb.")
u=A.a([],y.t)
t=y.j
if(t.b(a7.h(0,"refs")))for(s=J.a4(t.a(a7.h(0,"refs")));s.p();){r=s.gD()
if(A.eU(r))u.push(r)}for(s=u.length,q=a8+": cita la referencia ",p=0;p<u.length;u.length===s||(0,A.y)(u),++p){r=u[p]
if(r<1||r>a9)b1.push(q+r+", que no existe.")}o=A.eU(a7.h(0,"seconds"))?A.cv(a7.h(0,"seconds")):null
if(w===D.ud){if(b0!==C.VQ)b1.push(a8+": solo Investigaci\xf3n puede pedir estudios.")
n=A.a([],y.F)
t=J.a4(t.b(a7.h(0,"studies"))?t.a(a7.h(0,"studies")):C.fk)
s=a8+": estudio incompleto (id, name, result)."
while(t.p()){m=t.gD()
q=!1
if(a6.b(m))if((typeof m.h(0,e)=="string"?C.c.T(A.ab(m.h(0,e))):"").length!==0)if((typeof m.h(0,a0)=="string"?C.c.T(A.ab(m.h(0,a0))):"").length!==0)q=(typeof m.h(0,a1)=="string"?C.c.T(A.ab(m.h(0,a1))):"").length!==0
if(q){q=typeof m.h(0,e)=="string"?C.c.T(A.ab(m.h(0,e))):""
l=typeof m.h(0,a0)=="string"?C.c.T(A.ab(m.h(0,a0))):""
k=typeof m.h(0,a1)=="string"?C.c.T(A.ab(m.h(0,a1))):""
n.push(new B.yq(q,l,k,J.i(m.h(0,"useful"),!0)))}else b1.push(s)}if(n.length<2)b1.push(a8+": hacen falta al menos 2 estudios para elegir.")
if(!C.b.cn(n,new B.be0()))b1.push(a8+": ning\xfan estudio est\xe1 marcado como \xfatil.")
if(u.length===0)b1.push(a8+a2)
return new B.FF(x,w,v,B.d5k(a7.h(0,a3)),"",C.yu,null,D.a62,n,B.yp(a7,a4),u)}j=B.yp(a7,"question")
if(j.length===0)b1.push(a8+": falta \xabquestion\xbb.")
i=A.d5m(a7.h(0,"skill"))
s=i==null
if(s)b1.push(a8+": \xabskill\xbb no v\xe1lida.")
h=A.a([],y.Q)
t=J.a4(t.b(a7.h(0,"options"))?t.a(a7.h(0,"options")):C.fk)
q=a8+": opci\xf3n incompleta (id, text, feedback)."
while(t.p()){g=t.gD()
l=!1
if(a6.b(g))if((typeof g.h(0,e)=="string"?C.c.T(A.ab(g.h(0,e))):"").length!==0)if((typeof g.h(0,d)=="string"?C.c.T(A.ab(g.h(0,d))):"").length!==0)l=(typeof g.h(0,a5)=="string"?C.c.T(A.ab(g.h(0,a5))):"").length!==0
if(l){l=typeof g.h(0,e)=="string"?C.c.T(A.ab(g.h(0,e))):""
k=typeof g.h(0,d)=="string"?C.c.T(A.ab(g.h(0,d))):""
f=J.i(g.h(0,"correct"),!0)
h.push(new B.yo(l,k,f,typeof g.h(0,a5)=="string"?C.c.T(A.ab(g.h(0,a5))):""))}else b1.push(q)}if(h.length<2)b1.push(a8+": hacen falta al menos 2 opciones.")
if(new A.ax(h,new B.be1(),y.d).gu(0)!==1)b1.push(a8+": debe haber exactamente una opci\xf3n correcta.")
if(B.yp(a7,a4).length===0)b1.push(a8+": falta \xabexplanation\xbb.")
if(u.length===0)b1.push(a8+a2)
if(o!=null)a6=o<15||o>600
else a6=!1
if(a6)b1.push(a8+": \xabseconds\xbb debe estar entre 15 y 600.")
a6=B.d5k(a7.h(0,a3))
t=s?C.yu:i
return new B.FF(x,w,v,a6,j,t,o,h,D.bUn,B.yp(a7,a4),u)},
aqu:function aqu(d,e){this.a=d
this.b=e},
yo:function yo(d,e,f,g){var _=this
_.a=d
_.b=e
_.c=f
_.d=g},
yq:function yq(d,e,f,g){var _=this
_.a=d
_.b=e
_.c=f
_.d=g},
aqv:function aqv(d,e){this.a=d
this.b=e},
FF:function FF(d,e,f,g,h,i,j,k,l,m,n){var _=this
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
BT:function BT(d,e,f,g,h,i,j,k,l){var _=this
_.a=d
_.b=e
_.c=f
_.d=g
_.e=h
_.f=i
_.r=j
_.w=k
_.x=l},
bdY:function bdY(){},
pl:function pl(d,e){this.c=d
this.d=e},
be_:function be_(){},
be0:function be0(){},
be1:function be1(){}},D
J=c[1]
A=c[0]
C=c[2]
E=c[68]
B=a.updateHolder(c[35],B)
D=c[58]
B.aIT.prototype={
B(d){var x=null
return A.c5(x,D.cNL,C.v,x,x,new A.bo(C.ca.O(0.14),x,A.dN(C.ca.O(0.6),C.u,1),A.b9(10),x,x,x,C.a1),x,x,x,C.IB,x,x,1/0)}}
B.RD.prototype={
B(d){var x,w,v,u,t,s,r,q,p,o,n=null,m=A.aS(d),l=this.c.w,k=this.d
if(k==null){x=A.a([],y.t)
for(w=1;w<=l.length;++w)x.push(w)
k=x}x=y.p
v=A.a([],x)
for(u=k.length,t=m.d,s=0;s<k.length;k.length===u||(0,A.y)(k),++s){r=k[s]
if(r>=1&&r<=l.length){q=A.o(""+r+". ",n,n,n,n,n,D.cZF,n,n,n)
p=r-1
o=A.DC(l[p].a,E.ni,n)
p=l[p]
v.push(new A.V(C.fg,new A.ei(C.ad,C.i,C.j,C.y,n,C.k,n,0,A.a([q,new A.e6(1,C.bb,A.W(A.a([o,new A.ei(C.ad,C.i,C.j,C.m,n,C.k,n,0,A.a([new A.e6(1,C.bb,A.DC(p.b,new A.Z(!0,t,n,n,n,n,12,n,n,n,n,n,n,n,n,n,n,n,n,n,n,n,n,n,n,n),n),n),A.ca(n,n,n,D.bCM,n,n,n,new B.bdc(l,r,d),n,n,n,"Copiar enlace",C.el)],x),n)],x),C.y,n,C.i,C.j,0,C.k),n)],x),n),n))}}return A.W(v,C.y,n,C.i,C.j,0,C.k)}}
B.aqu.prototype={}
B.yo.prototype={}
B.yq.prototype={}
B.aqv.prototype={
K(){return"ClinicalStepKind."+this.b}}
B.FF.prototype={}
B.BT.prototype={
gc_I(){var x=this.r
return new A.ax(x,new B.bdY(),A.a3(x).i("ax<1>"))}}
B.pl.prototype={
eU(d){var x,w,v,u
for(x=this.c,w=x.length,v=0;v<w;++v){u=x[v]
if(u.a===d)return u}return null}}
var z=a.updateTypes(["C(FF)","C(yq)","C(yo)"])
B.cO1.prototype={
$1(d){return this.aWz(d)},
aWz(d){var x=0,w=A.n(y.v),v,u
var $async$$1=A.j(function(e,f){if(e===1)return A.k(f,w)
for(;;)switch(x){case 0:u=B
x=3
return A.d($.a_V().bWB("assets/clinical/casos_base.json"),$async$$1)
case 3:v=u.ds9(f)
x=1
break
case 1:return A.l(v,w)}})
return A.m($async$$1,w)},
$S:1682}
B.bdc.prototype={
$0(){var x=0,w=A.n(y.H),v=this,u
var $async$$0=A.j(function(d,e){if(d===1)return A.k(e,w)
for(;;)switch(x){case 0:x=2
return A.d(A.yr(new A.u3(v.a[v.b-1].b)),$async$$0)
case 2:u=v.c
if(u.e!=null)A.bP(u,"Enlace copiado",null)
return A.l(null,w)}})
return A.m($async$$0,w)},
$S:5}
B.bdY.prototype={
$1(d){return d.b===D.pV},
$S:z+0}
B.be_.prototype={
$1(d){return d.b===D.pV},
$S:z+0}
B.be0.prototype={
$1(d){return d.d},
$S:z+1}
B.be1.prototype={
$1(d){return d.c},
$S:z+2};(function inheritance(){var x=a.inheritMany,w=a.inherit
x(A.ec,[B.cO1,B.bdY,B.be_,B.be0,B.be1])
x(A.a0,[B.aIT,B.RD])
w(B.bdc,A.fo)
x(A.F,[B.aqu,B.yo,B.yq,B.FF,B.BT,B.pl])
w(B.aqv,A.tt)})()
A.fv(b.typeUniverse,JSON.parse('{"aIT":{"a0":[],"f":[]},"RD":{"a0":[],"f":[]}}'))
var y=(function rtii(){var x=A.N
return{v:x("pl"),Y:x("dh"),h:x("w<BT>"),Q:x("w<yo>"),R:x("w<aqu>"),q:x("w<FF>"),F:x("w<yq>"),s:x("w<h>"),p:x("w<f>"),t:x("w<e>"),j:x("B<@>"),f:x("D<@,@>"),N:x("h"),d:x("ax<yo>"),z:x("@"),H:x("~")}})();(function constants(){var x=a.makeConstList
D.a63=x([],y.h)
D.c_f=x(["El paquete debe ser un objeto JSON."],y.s)
D.bbO=new B.pl(D.a63,D.c_f)
D.pV=new B.aqv(0,"question")
D.ud=new B.aqv(1,"orders")
D.bCM=new A.aF(C.a_z,16,null,null,null)
D.a62=x([],y.Q)
D.bUn=x([],y.F)
D.bzx=new A.a5(62269,"MaterialIcons",null,!1)
D.bDh=new A.aF(D.bzx,18,null,null,null)
D.d5w=new A.L("SIMULACI\xd3N: caso ficticio con fines educativos. No describe a ning\xfan paciente real y no sustituye el juicio cl\xednico, las gu\xedas vigentes ni la supervisi\xf3n docente.",null,E.ni,null,null,null,null,null,null,null,null)
D.buQ=new A.e6(1,C.bb,D.d5w,null)
D.bXD=x([D.bDh,C.aJ,D.buQ],y.p)
D.cNL=new A.ei(C.ad,C.i,C.j,C.y,null,C.k,null,0,D.bXD,null)
D.E0=new B.aIT(null)
D.cZF=new A.Z(!0,null,null,null,null,null,12.5,C.a6,null,null,null,null,null,null,null,null,null,null,null,null,null,null,null,null,null,null)})();(function lazyInitializers(){var x=a.lazyFinal
x($,"e5K","cUe",()=>A.ly(new B.cO1(),null,!1,null,null,y.v))})()};
(a=>{a["jeNeQnKGt/xNC9JlmhhStIdlljk="]=a.current})($__dart_deferred_initializers__);