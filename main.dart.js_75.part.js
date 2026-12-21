((a,b)=>{a[b]=a[b]||{}})(self,"$__dart_deferred_initializers__")
$__dart_deferred_initializers__.current=function(a,b,c,$){var J,A,C,E,B={cHp:function cHp(){},aGy:function aGy(d){this.a=d},QC:function QC(d,e,f){this.c=d
this.d=e
this.a=f},ban:function ban(d,e,f){this.a=d
this.b=e
this.c=f},
djQ(d){var x,w,v,u,t,s,r,q,p,o,n=y.s,m=A.a([],n),l=null
try{l=C.a4.fi(d,null)}catch(w){v=A.ae(w)
if(y.Y.b(v)){x=v
return new B.oU(D.a4r,A.a(["JSON inv\xe1lido: "+x.glS()],n))}else throw w}if(!y.f.b(l))return D.b9i
u=A.a([],y.h)
t=A.ah(y.N)
s=l.h(0,"cases")
n=y.j.b(s)
if(!n)m.push("Falta la lista \xabcases\xbb.")
v=A.u4(J.oP(n?s:C.f9,200),0,y.z)
r=J.a3(v.a)
q=v.b
v=new A.hM(r,q,A.y(v).i("hM<1>"))
while(v.p()){n=v.c
n=n>=0?new A.U(q+n,r.gD()):A.Y(A.dj())
p="Caso "+(n.a+1)
o=B.djO(n.b,p,m)
if(o==null)continue
n=o.a
if(!t.C(0,n)){m.push(p+": id repetido \xab"+n+"\xbb.")
continue}u.push(o)}if(typeof l.h(0,"pack")=="string")A.a9(l.h(0,"pack"))
if(typeof l.h(0,"title")=="string")A.a9(l.h(0,"title"))
return new B.oU(u,m)},
xP(d,e){return typeof d.h(0,e)=="string"?C.c.S(A.a9(d.h(0,e))):""},
djO(a0,a1,a2){var x,w,v,u,t,s,r,q,p,o,n,m,l,k,j,i,h,g="references",f="vancouver",e="url",d=y.f
if(!d.b(a0)){a2.push(a1+": no es un objeto.")
return null}x=a2.length
w=B.xP(a0,"id")
v=B.xP(a0,"title")
u=A.cO6(a0.h(0,"mode"))
t=A.eR(a0.h(0,"version"))?A.cx(a0.h(0,"version")):0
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
q.push(new B.aol(l,typeof m.h(0,e)=="string"?C.c.S(A.a9(m.h(0,e))):""))}else a2.push(n)}if(q.length===0)a2.push(r+": necesita al menos una referencia verificable.")
k=A.a([],y.q)
j=A.ah(y.N)
d=p.b(a0.h(0,"steps"))?p.a(a0.h(0,"steps")):C.f9
d=A.u4(d,0,y.z)
p=J.a3(d.a)
o=d.b
d=new A.hM(p,o,A.y(d).i("hM<1>"))
n=r+", paso "
l=r+": paso repetido \xab"
while(d.p()){i=d.c
i=i>=0?new A.U(o+i,p.gD()):A.Y(A.dj())
h=B.djP(i.b,n+(i.a+1),q.length,u,a2)
if(h==null)continue
i=h.a
if(!j.C(0,i))a2.push(l+i+"\xbb.")
k.push(h)}if(!C.b.cg(k,new B.bb9()))a2.push(r+": necesita al menos una pregunta.")
if(a2.length!==x||s)return null
return new B.Bg(w,t,u,v,B.xP(a0,"specialty"),B.xP(a0,"summary"),k,q,B.xP(a0,"updated"))},
cYN(d){var x,w,v=A.a([],y.s)
if(y.j.b(d))for(x=J.a3(d);x.p();){w=x.gD()
if(typeof w=="string"&&C.c.S(w).length!==0)v.push(C.c.S(w))}return v},
djP(a7,a8,a9,b0,b1){var x,w,v,u,t,s,r,q,p,o,n,m,l,k,j,i,h,g,f,e="id",d="text",a0="name",a1="result",a2=": la explicaci\xf3n necesita referencias.",a3="findings",a4="explanation",a5="feedback",a6=y.f
if(!a6.b(a7)){b1.push(a8+": no es un objeto.")
return null}x=B.xP(a7,e)
w=J.i(a7.h(0,"type"),"orders")?D.tA:D.pp
if(x.length===0)b1.push(a8+": falta \xabid\xbb.")
v=B.xP(a7,d)
if(v.length===0)b1.push(a8+": falta \xabtext\xbb.")
u=A.a([],y.t)
t=y.j
if(t.b(a7.h(0,"refs")))for(s=J.a3(t.a(a7.h(0,"refs")));s.p();){r=s.gD()
if(A.eR(r))u.push(r)}for(s=u.length,q=a8+": cita la referencia ",p=0;p<u.length;u.length===s||(0,A.x)(u),++p){r=u[p]
if(r<1||r>a9)b1.push(q+r+", que no existe.")}o=A.eR(a7.h(0,"seconds"))?A.cx(a7.h(0,"seconds")):null
if(w===D.tA){if(b0!==C.Uy)b1.push(a8+": solo Investigaci\xf3n puede pedir estudios.")
n=A.a([],y.F)
t=J.a3(t.b(a7.h(0,"studies"))?t.a(a7.h(0,"studies")):C.f9)
s=a8+": estudio incompleto (id, name, result)."
while(t.p()){m=t.gD()
q=!1
if(a6.b(m))if((typeof m.h(0,e)=="string"?C.c.S(A.a9(m.h(0,e))):"").length!==0)if((typeof m.h(0,a0)=="string"?C.c.S(A.a9(m.h(0,a0))):"").length!==0)q=(typeof m.h(0,a1)=="string"?C.c.S(A.a9(m.h(0,a1))):"").length!==0
if(q){q=typeof m.h(0,e)=="string"?C.c.S(A.a9(m.h(0,e))):""
l=typeof m.h(0,a0)=="string"?C.c.S(A.a9(m.h(0,a0))):""
k=typeof m.h(0,a1)=="string"?C.c.S(A.a9(m.h(0,a1))):""
n.push(new B.xQ(q,l,k,J.i(m.h(0,"useful"),!0)))}else b1.push(s)}if(n.length<2)b1.push(a8+": hacen falta al menos 2 estudios para elegir.")
if(!C.b.cg(n,new B.bba()))b1.push(a8+": ning\xfan estudio est\xe1 marcado como \xfatil.")
if(u.length===0)b1.push(a8+a2)
return new B.EY(x,w,v,B.cYN(a7.h(0,a3)),"",C.xT,null,D.a4q,n,B.xP(a7,a4),u)}j=B.xP(a7,"question")
if(j.length===0)b1.push(a8+": falta \xabquestion\xbb.")
i=A.cYP(a7.h(0,"skill"))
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
h.push(new B.xO(l,k,f,typeof g.h(0,a5)=="string"?C.c.S(A.a9(g.h(0,a5))):""))}else b1.push(q)}if(h.length<2)b1.push(a8+": hacen falta al menos 2 opciones.")
if(new A.az(h,new B.bbb(),y.d).gu(0)!==1)b1.push(a8+": debe haber exactamente una opci\xf3n correcta.")
if(B.xP(a7,a4).length===0)b1.push(a8+": falta \xabexplanation\xbb.")
if(u.length===0)b1.push(a8+a2)
if(o!=null)a6=o<15||o>600
else a6=!1
if(a6)b1.push(a8+": \xabseconds\xbb debe estar entre 15 y 600.")
a6=B.cYN(a7.h(0,a3))
t=s?C.xT:i
return new B.EY(x,w,v,a6,j,t,o,h,D.bPZ,B.xP(a7,a4),u)},
aol:function aol(d,e){this.a=d
this.b=e},
xO:function xO(d,e,f,g){var _=this
_.a=d
_.b=e
_.c=f
_.d=g},
xQ:function xQ(d,e,f,g){var _=this
_.a=d
_.b=e
_.c=f
_.d=g},
aom:function aom(d,e){this.a=d
this.b=e},
EY:function EY(d,e,f,g,h,i,j,k,l,m,n){var _=this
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
Bg:function Bg(d,e,f,g,h,i,j,k,l){var _=this
_.a=d
_.b=e
_.c=f
_.d=g
_.e=h
_.f=i
_.r=j
_.w=k
_.x=l},
bb7:function bb7(){},
oU:function oU(d,e){this.c=d
this.d=e},
bb9:function bb9(){},
bba:function bba(){},
bbb:function bbb(){}},D
J=c[1]
A=c[0]
C=c[2]
E=c[68]
B=a.updateHolder(c[34],B)
D=c[58]
B.aGy.prototype={
B(d){var x=null
return A.c5(x,D.cGS,C.u,x,x,new A.bk(C.cx.P(0.14),x,A.dC(C.cx.P(0.6),C.t,1),A.bb(10),x,x,x,C.a0),x,x,x,C.HJ,x,x,1/0)}}
B.QC.prototype={
B(d){var x,w,v,u,t,s,r,q,p,o,n=null,m=A.aU(d),l=this.c.w,k=this.d
if(k==null){x=A.a([],y.t)
for(w=1;w<=l.length;++w)x.push(w)
k=x}x=y.p
v=A.a([],x)
for(u=k.length,t=m.d,s=0;s<k.length;k.length===u||(0,A.x)(k),++s){r=k[s]
if(r>=1&&r<=l.length){q=A.m(""+r+". ",n,n,n,n,n,D.cSj,n,n,n)
p=r-1
o=A.CX(l[p].a,E.mT,n)
p=l[p]
v.push(new A.X(C.f6,new A.e6(C.ad,C.i,C.j,C.y,n,C.aO,n,0,A.a([q,new A.en(1,C.bg,A.a_(A.a([o,new A.e6(C.ad,C.i,C.j,C.n,n,C.aO,n,0,A.a([new A.en(1,C.bg,A.CX(p.b,new A.W(!0,t,n,n,n,n,12,n,n,n,n,n,n,n,n,n,n,n,n,n,n,n,n,n,n,n),n),n),A.cb(n,n,n,D.byW,n,n,n,new B.ban(l,r,d),n,n,n,"Copiar enlace",C.e9)],x),n)],x),C.y,n,C.i,C.j),n)],x),n),n))}}return A.a_(v,C.y,n,C.i,C.j)}}
B.aol.prototype={}
B.xO.prototype={}
B.xQ.prototype={}
B.aom.prototype={
J(){return"ClinicalStepKind."+this.b}}
B.EY.prototype={}
B.Bg.prototype={
gbUE(){var x=this.r
return new A.az(x,new B.bb7(),A.a4(x).i("az<1>"))}}
B.oU.prototype={
eH(d){var x,w,v,u
for(x=this.c,w=x.length,v=0;v<w;++v){u=x[v]
if(u.a===d)return u}return null}}
var z=a.updateTypes(["D(EY)","D(xQ)","D(xO)"])
B.cHp.prototype={
$1(d){return this.aT8(d)},
aT8(d){var x=0,w=A.r(y.v),v,u
var $async$$1=A.n(function(e,f){if(e===1)return A.o(f,w)
for(;;)switch(x){case 0:u=B
x=3
return A.d($.am3().bQv("assets/clinical/casos_base.json"),$async$$1)
case 3:v=u.djQ(f)
x=1
break
case 1:return A.p(v,w)}})
return A.q($async$$1,w)},
$S:1609}
B.ban.prototype={
$0(){var x=0,w=A.r(y.H),v=this,u
var $async$$0=A.n(function(d,e){if(d===1)return A.o(e,w)
for(;;)switch(x){case 0:x=2
return A.d(A.xR(new A.tz(v.a[v.b-1].b)),$async$$0)
case 2:u=v.c
if(u.e!=null)A.bS(u,"Enlace copiado",null)
return A.p(null,w)}})
return A.q($async$$0,w)},
$S:5}
B.bb7.prototype={
$1(d){return d.b===D.pp},
$S:z+0}
B.bb9.prototype={
$1(d){return d.b===D.pp},
$S:z+0}
B.bba.prototype={
$1(d){return d.d},
$S:z+1}
B.bbb.prototype={
$1(d){return d.c},
$S:z+2};(function inheritance(){var x=a.inheritMany,w=a.inherit
x(A.e3,[B.cHp,B.bb7,B.bb9,B.bba,B.bbb])
x(A.a1,[B.aGy,B.QC])
w(B.ban,A.fe)
x(A.F,[B.aol,B.xO,B.xQ,B.EY,B.Bg,B.oU])
w(B.aom,A.rZ)})()
A.fk(b.typeUniverse,JSON.parse('{"aGy":{"a1":[],"f":[]},"QC":{"a1":[],"f":[]}}'))
var y=(function rtii(){var x=A.N
return{v:x("oU"),Y:x("d9"),h:x("w<Bg>"),Q:x("w<xO>"),R:x("w<aol>"),q:x("w<EY>"),F:x("w<xQ>"),s:x("w<h>"),p:x("w<f>"),t:x("w<e>"),j:x("B<@>"),f:x("C<@,@>"),N:x("h"),d:x("az<xO>"),z:x("@"),H:x("~")}})();(function constants(){var x=a.makeConstList
D.a4r=x([],y.h)
D.bVL=x(["El paquete debe ser un objeto JSON."],y.s)
D.b9i=new B.oU(D.a4r,D.bVL)
D.pp=new B.aom(0,"question")
D.tA=new B.aom(1,"orders")
D.byW=new A.aE(C.YZ,16,null,null,null)
D.a4q=x([],y.Q)
D.bPZ=x([],y.F)
D.bvT=new A.a6(62269,"MaterialIcons",null,!1)
D.bzq=new A.aE(D.bvT,18,null,null,null)
D.cYY=new A.K("SIMULACI\xd3N: caso ficticio con fines educativos. No describe a ning\xfan paciente real y no sustituye el juicio cl\xednico, las gu\xedas vigentes ni la supervisi\xf3n docente.",null,E.mT,null,null,null,null,null,null,null,null)
D.bri=new A.en(1,C.bg,D.cYY,null)
D.bTb=x([D.bzq,C.aG,D.bri],y.p)
D.cGS=new A.e6(C.ad,C.i,C.j,C.y,null,C.aO,null,0,D.bTb,null)
D.Dj=new B.aGy(null)
D.cSj=new A.W(!0,null,null,null,null,null,12.5,C.a6,null,null,null,null,null,null,null,null,null,null,null,null,null,null,null,null,null,null)})();(function lazyInitializers(){var x=a.lazyFinal
x($,"dXl","cN8",()=>A.lV(new B.cHp(),null,!1,null,null,y.v))})()};
(a=>{a["bJGkGruz6I4zM20eTT+qDT8t608="]=a.current})($__dart_deferred_initializers__);