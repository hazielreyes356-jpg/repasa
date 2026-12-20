((a,b)=>{a[b]=a[b]||{}})(self,"$__dart_deferred_initializers__")
$__dart_deferred_initializers__.current=function(a,b,c,$){var J,A,C,G,E,B={
dlI(){return new B.Fb(null)},
cCC:function cCC(){},
Fb:function Fb(d){this.a=d},
aQs:function aQs(d,e){var _=this
_.w=d
_.x=""
_.y=null
_.z=e
_.d=$
_.c=_.a=null},
c6R:function c6R(d,e,f){this.a=d
this.b=e
this.c=f},
c6Q:function c6Q(){},
c6S:function c6S(d){this.a=d},
c6P:function c6P(d){this.a=d},
c6T:function c6T(d){this.a=d},
c6O:function c6O(d,e){this.a=d
this.b=e},
c6U:function c6U(d){this.a=d},
c6N:function c6N(d,e){this.a=d
this.b=e},
c6V:function c6V(d){this.a=d},
c6M:function c6M(d,e){this.a=d
this.b=e},
c6W:function c6W(d,e){this.a=d
this.b=e},
c6K:function c6K(d,e){this.a=d
this.b=e},
c6L:function c6L(d,e){this.a=d
this.b=e},
ahA:function ahA(d,e,f){this.c=d
this.d=e
this.a=f},
csH:function csH(d,e){this.a=d
this.b=e},
csG:function csG(d,e,f){this.a=d
this.b=e
this.c=f},
csF:function csF(){},
dlz(d){var x,w,v,u,t,s,r,q,p,o,n,m,l=new B.bjp(),k=y.s,j=A.a([A.a(["nombre","modo","estado","inicio_utc","fin_utc","total","correctas","incorrectas","en_blanco","calificacion","tiempo_total_s"],k)],y.E)
for(x=J.a3(d);x.p();){w=x.gD()
v=w.b
u=w.c
t=w.d
s=l.$1(w.e)
r=l.$1(w.r)
q=w.x
p=w.y
o=w.z
n=w.Q
m=w.as
m=m==null?"":C.e.b6(m,1)
j.push(A.a([v,u.a.d,t.d,s,r,""+q,""+p,""+o,""+n,m,""+C.d.aL(w.at,1000)],k))}return A.cXQ(j)},
bjp:function bjp(){}},D,F,H,I,K,L,M
J=c[1]
A=c[0]
C=c[2]
G=c[53]
E=c[100]
B=a.updateHolder(c[17],B)
D=c[101]
F=c[102]
H=c[103]
I=c[49]
K=c[55]
L=c[56]
M=c[92]
B.Fb.prototype={
a0(){return new B.aQs(new A.cv(C.ck,$.an()),C.Y5)}}
B.aQs.prototype={
m(){var x=this.w
x.ag$=$.an()
x.ae$=0
this.ar()},
Xh(d){return this.bcm(d)},
bcm(d){var x=0,w=A.r(y.n),v=this,u,t
var $async$Xh=A.n(function(e,f){if(e===1)return A.o(f,w)
for(;;)switch(x){case 0:x=2
return A.d(A.xm("repasa_examenes.csv",new Uint8Array(A.dx(C.b_.bS(B.dlz(d)))),"text/csv"),$async$Xh)
case 2:u=f
t=v.c
if(t!=null&&u)A.bS(t,"Historial exportado (CSV)",null)
return A.p(null,w)}})
return A.q($async$Xh,w)},
Ob(d){return this.bcn(d)},
bcn(d){var x=0,w=A.r(y.n),v=this,u,t,s,r,q,p,o,n,m
var $async$Ob=A.n(function(e,f){if(e===1)return A.o(f,w)
for(;;)switch(x){case 0:s=v.gaO().az($.aJ(),y.H).gf1()
r=A.a([],y.s)
for(u=J.a3(d);u.p();)r.push(u.gD().a)
q=A
p="repasa_examenes.json"
o=Uint8Array
n=A
m=C.b_
x=3
return A.d(s.JY(r),$async$Ob)
case 3:x=2
return A.d(q.xm(p,new o(n.dx(m.bS(f))),"application/json"),$async$Ob)
case 2:t=f
s=v.c
if(s!=null&&t)A.bS(s,"Historial exportado (JSON)",null)
return A.p(null,w)}})
return A.q($async$Ob,w)},
HD(d){return this.baa(d)},
baa(d){var x=0,w=A.r(y.n),v,u=this,t
var $async$HD=A.n(function(e,f){if(e===1)return A.o(f,w)
for(;;)switch(x){case 0:t=u.c
t.toString
x=3
return A.d(A.fV(t,"Borrar",!0,"Se borrar\xe1 \xab"+d.b+"\xbb con todas sus respuestas, en todos tus dispositivos. Tus preguntas y tus tarjetas no cambian.","Borrar del historial","BORRAR"),$async$HD)
case 3:if(!f){x=1
break}x=4
return A.d(u.gaO().az($.aJ(),y.H).gf1().a1x(A.a([d.a],y.s)),$async$HD)
case 4:t=u.c
if(t!=null)A.bS(t,"Examen borrado del historial",null)
case 1:return A.p(v,w)}})
return A.q($async$HD,w)},
B(d){var x,w,v,u,t,s=this,r=null,q=A.aV(d),p=s.gaO().W($.ddK().$1(new A.cS(s.x,s.y,s.z)),y.Z),o=A.b2(d,C.aQ,y.w).w.a.a<600?12:24,n=y.p,m=A.dX(A.a([A.hL(r,!0,E.Zs,r,new B.c6Q(),new B.c6R(s,p,d),C.bc,"Exportar",y.N)],n),r,r,!0,!0,r,r,1,r,r,r,!1,r,!1,r,r,r,r,!0,r,r,r,r,r,D.cW1,r,r,r,1,r,!0),l=A.dF(r,C.A,!1,r,!0,C.I,r,A.dJ(),s.w,r,r,r,r,r,2,A.lT(r,r,r,r,r,r,r,r,!0,r,r,r,r,r,r,r,r,r,r,r,r,r,r,r,r,r,r,r,r,r,r,"Buscar por nombre",r,r,r,r,r,r,r,r,r,r,!0,!0,!1,r,C.Jg,r,r,r,r,r,r,s.x.length===0?r:A.cc(r,r,r,F.ZI,r,r,r,new B.c6S(s),r,r,r,"Limpiar",r),r,r,r,r,r,r),C.O,!0,r,r,!0,r,!1,r,C.aB,r,r,r,r,r,r,r,r,r,1,r,r,!1,"\u2022",r,new B.c6T(s),r,r,r,!1,r,r,!1,r,!0,r,C.aF,r,r,r,r,r,r,r,r,r,r,r,r,!0,C.Y,r,C.aJ,r,r,r,r),k=s.y,j=A.a([D.bn4],y.Y)
for(x=y.A,w=0;w<8;++w){v=C.B_[w]
j.push(new A.b9(v,A.m(v.d,r,r,r,r,r,r,r,r,r),C.ai,r,x))}k=A.aS(new A.cP("Modo",k,j,new B.c6U(s),r,y.t),1)
j=s.z
x=A.a([],y.g)
for(u=y.Q,w=0;w<4;++w){t=D.bKM[w]
x.push(new A.b9(t,A.m(t.c,r,r,r,r,r,r,r,r,r),C.ai,r,u))}return A.dw(m,r,A.er(A.a([new L.j3(A.a2(A.a([l,C.at,A.ar(A.a([k,C.bj,A.aS(new A.cP("Orden",j,x,new B.c6V(s),r,y.F),1)],n),C.n,r,C.i,C.j,0,r,r),C.bl,new A.ec(p,new B.c6W(s,q),r,y.R)],n),C.H,r,C.i,C.j),900,r)],n),new A.aa(o,12,o,40),r,!1),r,r,r)}}
B.ahA.prototype={
B(d){var x,w,v,u=null,t=A.aV(d),s=this.c,r=s.d===C.zd,q=s.c.a,p=I.al5(q)
p=A.aR(p,r?t.w:t.d,u,u)
x=A.m(s.b,u,1,C.U,u,u,u,u,u,u)
w=G.b41(s.e)
v=r?"Abandonado":""+s.y+" correctas, "+s.z+" incorrectas, "+s.Q+" en blanco de "+s.x
v=A.m(q.d+" \xb7 "+w+"\n"+v,u,u,u,u,u,u,u,u,u)
w=A.a([],y.p)
if(!r)w.push(A.m(K.YM(s.as),u,u,u,u,u,A.ac(u,u,t.r,u,u,u,u,u,u,u,u,u,u,u,C.bK,u,u,!0,u,u,u,u,u,u,u,u),u,u,u))
w.push(A.hL(u,!0,u,u,new B.csF(),new B.csG(this,d,s),C.bc,"M\xe1s",y.N))
return new A.W(C.cR,A.eY(A.h0(!1,u,u,u,!0,u,u,u,!0,!0,u,p,u,u,u,u,u,new B.csH(d,s),!1,u,u,u,u,u,v,u,x,u,u,A.ar(w,C.n,u,C.i,C.v,0,u,u),u),u,u,!1,C.T,18),u)}}
var z=a.updateTypes([])
B.cCC.prototype={
$2(d,e){d.W(A.dT(C.hb),y.S)
return d.W($.aJ(),y.H).gf1().a31(e.b,e.a,e.c)},
$S:1621}
B.c6R.prototype={
$1(d){var x,w=this.b.gq()
if(w==null)w=M.a4d
if(J.eA(w))A.bS(this.c,"No hay ex\xe1menes que exportar.",null)
else{x=this.a
if(d==="csv")x.Xh(w)
else x.Ob(w)}},
$S:8}
B.c6Q.prototype={
$1(d){return D.bHc},
$S:30}
B.c6S.prototype={
$0(){var x=this.a
x.w.kB(C.rt)
x.E(new B.c6P(x))},
$S:0}
B.c6P.prototype={
$0(){return this.a.x=""},
$S:0}
B.c6T.prototype={
$1(d){var x=this.a
return x.E(new B.c6O(x,d))},
$S:8}
B.c6O.prototype={
$0(){return this.a.x=this.b},
$S:0}
B.c6U.prototype={
$1(d){var x=this.a
return x.E(new B.c6N(x,d))},
$S:525}
B.c6N.prototype={
$0(){return this.a.y=this.b},
$S:0}
B.c6V.prototype={
$1(d){var x
if(d!=null){x=this.a
x.E(new B.c6M(x,d))}},
$S:1622}
B.c6M.prototype={
$0(){return this.a.z=this.b},
$S:0}
B.c6W.prototype={
$1(d){var x,w,v,u,t,s,r=null,q=y.L,p=A.a([],q)
for(x=J.cj(d),w=x.ga8(d);w.p();){v=w.gD()
if(v.d===C.WZ)p.push(v)}q=A.a([],q)
for(w=x.ga8(d);w.p();){v=w.gD()
if(v.d===C.zd)q.push(v)}if(x.ga4(d))return D.bpM
x=y.p
w=A.a([],x)
for(v=p.length,u=this.a,t=0;t<p.length;p.length===v||(0,A.x)(p),++t){s=p[t]
w.push(new B.ahA(s,new B.c6K(u,s),r))}if(q.length!==0){p=A.a([C.hd,A.m("Abandonados (no cuentan en las estad\xedsticas)",r,r,r,r,r,A.ac(r,r,this.b.d,r,r,r,r,r,r,r,r,r,r,r,C.a6,r,r,!0,r,r,r,r,r,r,r,r),r,r,r),C.Q],x)
for(x=q.length,t=0;t<q.length;q.length===x||(0,A.x)(q),++t){s=q[t]
p.push(new B.ahA(s,new B.c6L(u,s),r))}C.b.t(w,p)}return A.a2(w,C.H,r,C.i,C.j)},
$S:1623}
B.c6K.prototype={
$0(){return this.a.HD(this.b)},
$S:0}
B.c6L.prototype={
$0(){return this.a.HD(this.b)},
$S:0}
B.csH.prototype={
$0(){return A.aH(this.a).bp("/evaluacion/resultado/"+this.b.a,null,y.X)},
$S:0}
B.csG.prototype={
$1(d){var x,w,v=this
switch(d){case"open":A.aH(v.b).bp("/evaluacion/resultado/"+v.c.a,null,y.X)
break
case"config":x=v.c
w=x.c
A.aH(v.b).bp("/evaluacion/nuevo?modo="+w.a.c,new A.r9(w,x.b),y.X)
break
case"delete":v.a.d.$0()
break}},
$S:8}
B.csF.prototype={
$1(d){return D.bUK},
$S:30}
B.bjp.prototype={
$1(d){return d==null?"":new A.aw(A.dO(d,0),0,!0).Lz()},
$S:1624};(function inheritance(){var x=a.inherit,w=a.inheritMany
x(B.cCC,A.ip)
x(B.Fb,A.hT)
x(B.aQs,A.hF)
w(A.e1,[B.c6R,B.c6Q,B.c6T,B.c6U,B.c6V,B.c6W,B.csG,B.csF,B.bjp])
w(A.fc,[B.c6S,B.c6P,B.c6O,B.c6N,B.c6M,B.c6K,B.c6L,B.csH])
x(B.ahA,A.a1)})()
A.fr(b.typeUniverse,JSON.parse('{"Fb":{"I":[],"h":[]},"aQs":{"a7":["Fb"]},"ahA":{"a1":[],"h":[]}}'))
var y=(function rtii(){var x=A.N
return{Z:x("bc<B<kH>>"),R:x("ec<B<kH>>"),Q:x("b9<oU>"),A:x("b9<kg?>"),g:x("w<b9<oU>>"),Y:x("w<b9<kg?>>"),L:x("w<kH>"),E:x("w<B<f>>"),O:x("w<hf<f>>"),s:x("w<f>"),p:x("w<h>"),F:x("cP<oU>"),t:x("cP<kg?>"),w:x("hw"),_:x("c5<f>"),H:x("eL"),N:x("f"),S:x("e"),X:x("F?"),n:x("~")}})();(function constants(){var x=a.makeConstList
D.bn4=new A.b9(null,F.aGZ,C.ai,null,y.A)
D.bpM=new A.fl(H.Z_,"Sin ex\xe1menes","Cuando termines un examen aparecer\xe1 aqu\xed.",null,null)
D.cVl=new A.K("Exportar lo mostrado (CSV)",null,null,null,null,null,null,null,null,null,null)
D.cyL=new A.c5("csv",null,!0,48,null,null,null,D.cVl,null,y._)
D.cVq=new A.K("Exportar lo mostrado con respuestas (JSON)",null,null,null,null,null,null,null,null,null,null)
D.cza=new A.c5("json",null,!0,48,null,null,null,D.cVq,null,y._)
D.bHc=x([D.cyL,D.cza],y.O)
D.bKM=x([C.Y5,C.btg,C.bte,C.btf],A.N("w<oU>"))
D.cTF=new A.K("Abrir y revisar",null,null,null,null,null,null,null,null,null,null)
D.cyH=new A.c5("open",null,!0,48,null,null,null,D.cTF,null,y._)
D.cyh=new A.c5("config",null,!0,48,null,null,null,E.aHf,null,y._)
D.cXv=new A.K("Borrar del historial\u2026",null,null,null,null,null,null,null,null,null,null)
D.czh=new A.c5("delete",null,!0,48,null,null,null,D.cXv,null,y._)
D.bUK=x([D.cyH,D.cyh,D.czh],y.O)
D.cW1=new A.K("Historial de ex\xe1menes",null,null,null,null,null,null,null,null,null,null)})();(function lazyInitializers(){var x=a.lazyFinal
x($,"dTh","ddK",()=>C.bE.ws(new B.cCC(),A.N("B<kH>"),A.N("+(f,kg?,oU)")))})()};
(a=>{a["k9jP+72Yp2uYAFqfUamlDlhxU3c="]=a.current})($__dart_deferred_initializers__);