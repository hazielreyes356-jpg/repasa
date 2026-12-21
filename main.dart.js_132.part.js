((a,b)=>{a[b]=a[b]||{}})(self,"$__dart_deferred_initializers__")
$__dart_deferred_initializers__.current=function(a,b,c,$){var J,A,C,G,E,B={
dn5(){return new B.Fp(null)},
cDB:function cDB(){},
Fp:function Fp(d){this.a=d},
aQT:function aQT(d,e){var _=this
_.w=d
_.x=""
_.y=null
_.z=e
_.d=$
_.c=_.a=null},
c7u:function c7u(d,e,f){this.a=d
this.b=e
this.c=f},
c7t:function c7t(){},
c7v:function c7v(d){this.a=d},
c7s:function c7s(d){this.a=d},
c7w:function c7w(d){this.a=d},
c7r:function c7r(d,e){this.a=d
this.b=e},
c7x:function c7x(d){this.a=d},
c7q:function c7q(d,e){this.a=d
this.b=e},
c7y:function c7y(d){this.a=d},
c7p:function c7p(d,e){this.a=d
this.b=e},
c7z:function c7z(d,e){this.a=d
this.b=e},
c7n:function c7n(d,e){this.a=d
this.b=e},
c7o:function c7o(d,e){this.a=d
this.b=e},
ahW:function ahW(d,e,f){this.c=d
this.d=e
this.a=f},
ctA:function ctA(d,e){this.a=d
this.b=e},
ctz:function ctz(d,e,f){this.a=d
this.b=e
this.c=f},
cty:function cty(){},
dmX(d){var x,w,v,u,t,s,r,q,p,o,n,m,l=new B.bjS(),k=y.s,j=A.a([A.a(["nombre","modo","estado","inicio_utc","fin_utc","total","correctas","incorrectas","en_blanco","calificacion","tiempo_total_s"],k)],y.E)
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
j.push(A.a([v,u.a.d,t.d,s,r,""+q,""+p,""+o,""+n,m,""+C.d.aL(w.at,1000)],k))}return A.cZ5(j)},
bjS:function bjS(){}},D,F,H,I,K,L,M
J=c[1]
A=c[0]
C=c[2]
G=c[54]
E=c[101]
B=a.updateHolder(c[17],B)
D=c[102]
F=c[103]
H=c[104]
I=c[50]
K=c[56]
L=c[57]
M=c[93]
B.Fp.prototype={
a0(){return new B.aQT(new A.cz(C.co,$.an()),C.Yc)}}
B.aQT.prototype={
m(){var x=this.w
x.ah$=$.an()
x.af$=0
this.au()},
Xs(d){return this.bcG(d)},
bcG(d){var x=0,w=A.r(y.n),v=this,u,t
var $async$Xs=A.n(function(e,f){if(e===1)return A.o(f,w)
for(;;)switch(x){case 0:x=2
return A.d(A.xp("repasa_examenes.csv",new Uint8Array(A.dy(C.b_.bS(B.dmX(d)))),"text/csv"),$async$Xs)
case 2:u=f
t=v.c
if(t!=null&&u)A.bS(t,"Historial exportado (CSV)",null)
return A.p(null,w)}})
return A.q($async$Xs,w)},
Oo(d){return this.bcH(d)},
bcH(d){var x=0,w=A.r(y.n),v=this,u,t,s,r,q,p,o,n,m
var $async$Oo=A.n(function(e,f){if(e===1)return A.o(f,w)
for(;;)switch(x){case 0:s=v.gaN().am($.aI(),y.H).gf2()
r=A.a([],y.s)
for(u=J.a3(d);u.p();)r.push(u.gD().a)
q=A
p="repasa_examenes.json"
o=Uint8Array
n=A
m=C.b_
x=3
return A.d(s.K8(r),$async$Oo)
case 3:x=2
return A.d(q.xp(p,new o(n.dy(m.bS(f))),"application/json"),$async$Oo)
case 2:t=f
s=v.c
if(s!=null&&t)A.bS(s,"Historial exportado (JSON)",null)
return A.p(null,w)}})
return A.q($async$Oo,w)},
HL(d){return this.bau(d)},
bau(d){var x=0,w=A.r(y.n),v,u=this,t
var $async$HL=A.n(function(e,f){if(e===1)return A.o(f,w)
for(;;)switch(x){case 0:t=u.c
t.toString
x=3
return A.d(A.fX(t,"Borrar",!0,"Se borrar\xe1 \xab"+d.b+"\xbb con todas sus respuestas, en todos tus dispositivos. Tus preguntas y tus tarjetas no cambian.","Borrar del historial","BORRAR"),$async$HL)
case 3:if(!f){x=1
break}x=4
return A.d(u.gaN().am($.aI(),y.H).gf2().a1I(A.a([d.a],y.s)),$async$HL)
case 4:t=u.c
if(t!=null)A.bS(t,"Examen borrado del historial",null)
case 1:return A.p(v,w)}})
return A.q($async$HL,w)},
B(d){var x,w,v,u,t,s=this,r=null,q=A.aU(d),p=s.gaN().W($.df5().$1(new A.cT(s.x,s.y,s.z)),y.Z),o=A.b2(d,C.aP,y.w).w.a.a<600?12:24,n=y.p,m=A.dZ(A.a([A.hQ(r,!0,E.ZD,r,new B.c7t(),new B.c7u(s,p,d),C.bf,"Exportar",y.N)],n),r,r,!0,!0,r,r,1,r,r,r,!1,r,!1,r,r,r,r,!0,r,r,r,r,r,D.cWx,r,r,r,1,r,!0),l=A.dJ(r,C.A,!1,r,!0,C.I,r,A.dO(),s.w,r,r,r,r,r,2,A.ll(r,r,r,r,r,r,r,r,!0,r,r,r,r,r,r,r,r,r,r,r,r,r,r,r,r,r,r,r,r,r,r,"Buscar por nombre",r,r,r,r,r,r,r,r,r,r,!0,!0,!1,r,C.Jm,r,r,r,r,r,r,s.x.length===0?r:A.cb(r,r,r,F.ZT,r,r,r,new B.c7v(s),r,r,r,"Limpiar",r),r,r,r,r,r,r),C.O,!0,r,r,!0,r,!1,r,C.aB,r,r,r,r,r,r,r,r,r,1,r,r,!1,"\u2022",r,new B.c7w(s),r,r,r,!1,r,r,!1,r,!0,r,C.aF,r,r,r,r,r,r,r,r,r,r,r,r,!0,C.Z,r,C.aJ,r,r,r,r),k=s.y,j=A.a([D.bnv],y.Y)
for(x=y.A,w=0;w<8;++w){v=C.B6[w]
j.push(new A.b9(v,A.m(v.d,r,r,r,r,r,r,r,r,r),C.ai,r,x))}k=A.aQ(new A.cQ("Modo",k,j,new B.c7x(s),r,y.t),1)
j=s.z
x=A.a([],y.g)
for(u=y.Q,w=0;w<4;++w){t=D.bLe[w]
x.push(new A.b9(t,A.m(t.c,r,r,r,r,r,r,r,r,r),C.ai,r,u))}return A.dx(m,r,A.ev(A.a([new L.j8(A.a_(A.a([l,C.at,A.ap(A.a([k,C.bi,A.aQ(new A.cQ("Orden",j,x,new B.c7y(s),r,y.F),1)],n),C.n,r,C.i,C.j,0,r,r),C.bq,new A.ef(p,new B.c7z(s,q),r,y.R)],n),C.G,r,C.i,C.j),900,r)],n),new A.aa(o,12,o,40),r,!1),r,r,r)}}
B.ahW.prototype={
B(d){var x,w,v,u=null,t=A.aU(d),s=this.c,r=s.d===C.zj,q=s.c.a,p=I.alq(q)
p=A.aO(p,r?t.w:t.d,u,u)
x=A.m(s.b,u,1,C.U,u,u,u,u,u,u)
w=G.b4t(s.e)
v=r?"Abandonado":""+s.y+" correctas, "+s.z+" incorrectas, "+s.Q+" en blanco de "+s.x
v=A.m(q.d+" \xb7 "+w+"\n"+v,u,u,u,u,u,u,u,u,u)
w=A.a([],y.p)
if(!r)w.push(A.m(K.Z2(s.as),u,u,u,u,u,A.ab(u,u,t.r,u,u,u,u,u,u,u,u,u,u,u,C.bz,u,u,!0,u,u,u,u,u,u,u,u),u,u,u))
w.push(A.hQ(u,!0,u,u,new B.cty(),new B.ctz(this,d,s),C.bf,"M\xe1s",y.N))
return new A.X(C.cS,new A.dK(A.h5(!1,u,u,u,!0,u,u,u,!0,!0,u,p,u,u,u,u,u,new B.ctA(d,s),!1,u,u,u,u,u,v,u,x,u,u,A.ap(w,C.n,u,C.i,C.v,0,u,u),u),C.T,18,u,!1,u,u),u)}}
var z=a.updateTypes([])
B.cDB.prototype={
$2(d,e){d.W(A.dV(C.hb),y.S)
return d.W($.aI(),y.H).gf2().a3c(e.b,e.a,e.c)},
$S:1639}
B.c7u.prototype={
$1(d){var x,w=this.b.gq()
if(w==null)w=M.a4o
if(J.eC(w))A.bS(this.c,"No hay ex\xe1menes que exportar.",null)
else{x=this.a
if(d==="csv")x.Xs(w)
else x.Oo(w)}},
$S:8}
B.c7t.prototype={
$1(d){return D.bHD},
$S:32}
B.c7v.prototype={
$0(){var x=this.a
x.w.jZ(C.mR)
x.E(new B.c7s(x))},
$S:0}
B.c7s.prototype={
$0(){return this.a.x=""},
$S:0}
B.c7w.prototype={
$1(d){var x=this.a
return x.E(new B.c7r(x,d))},
$S:8}
B.c7r.prototype={
$0(){return this.a.x=this.b},
$S:0}
B.c7x.prototype={
$1(d){var x=this.a
return x.E(new B.c7q(x,d))},
$S:531}
B.c7q.prototype={
$0(){return this.a.y=this.b},
$S:0}
B.c7y.prototype={
$1(d){var x
if(d!=null){x=this.a
x.E(new B.c7p(x,d))}},
$S:1640}
B.c7p.prototype={
$0(){return this.a.z=this.b},
$S:0}
B.c7z.prototype={
$1(d){var x,w,v,u,t,s,r=null,q=y.L,p=A.a([],q)
for(x=J.cj(d),w=x.ga9(d);w.p();){v=w.gD()
if(v.d===C.X5)p.push(v)}q=A.a([],q)
for(w=x.ga9(d);w.p();){v=w.gD()
if(v.d===C.zj)q.push(v)}if(x.ga4(d))return D.bqh
x=y.p
w=A.a([],x)
for(v=p.length,u=this.a,t=0;t<p.length;p.length===v||(0,A.x)(p),++t){s=p[t]
w.push(new B.ahW(s,new B.c7n(u,s),r))}if(q.length!==0){p=A.a([C.hd,A.m("Abandonados (no cuentan en las estad\xedsticas)",r,r,r,r,r,A.ab(r,r,this.b.d,r,r,r,r,r,r,r,r,r,r,r,C.a6,r,r,!0,r,r,r,r,r,r,r,r),r,r,r),C.Q],x)
for(x=q.length,t=0;t<q.length;q.length===x||(0,A.x)(q),++t){s=q[t]
p.push(new B.ahW(s,new B.c7o(u,s),r))}C.b.t(w,p)}return A.a_(w,C.G,r,C.i,C.j)},
$S:1641}
B.c7n.prototype={
$0(){return this.a.HL(this.b)},
$S:0}
B.c7o.prototype={
$0(){return this.a.HL(this.b)},
$S:0}
B.ctA.prototype={
$0(){return A.aG(this.a).bo("/evaluacion/resultado/"+this.b.a,null,y.X)},
$S:0}
B.ctz.prototype={
$1(d){var x,w,v=this
switch(d){case"open":A.aG(v.b).bo("/evaluacion/resultado/"+v.c.a,null,y.X)
break
case"config":x=v.c
w=x.c
A.aG(v.b).bo("/evaluacion/nuevo?modo="+w.a.c,new A.ri(w,x.b),y.X)
break
case"delete":v.a.d.$0()
break}},
$S:8}
B.cty.prototype={
$1(d){return D.bVb},
$S:32}
B.bjS.prototype={
$1(d){return d==null?"":new A.av(A.dQ(d,0),0,!0).LK()},
$S:1642};(function inheritance(){var x=a.inherit,w=a.inheritMany
x(B.cDB,A.ir)
x(B.Fp,A.hK)
x(B.aQT,A.hw)
w(A.e3,[B.c7u,B.c7t,B.c7w,B.c7x,B.c7y,B.c7z,B.ctz,B.cty,B.bjS])
w(A.fe,[B.c7v,B.c7s,B.c7r,B.c7q,B.c7p,B.c7n,B.c7o,B.ctA])
x(B.ahW,A.a1)})()
A.fk(b.typeUniverse,JSON.parse('{"Fp":{"I":[],"f":[]},"aQT":{"a8":["Fp"]},"ahW":{"a1":[],"f":[]}}'))
var y=(function rtii(){var x=A.N
return{Z:x("bd<B<kJ>>"),R:x("ef<B<kJ>>"),Q:x("b9<p3>"),A:x("b9<kh?>"),g:x("w<b9<p3>>"),Y:x("w<b9<kh?>>"),L:x("w<kJ>"),E:x("w<B<h>>"),O:x("w<hi<h>>"),s:x("w<h>"),p:x("w<f>"),F:x("cQ<p3>"),t:x("cQ<kh?>"),w:x("hA"),_:x("c3<h>"),H:x("eO"),N:x("h"),S:x("e"),X:x("F?"),n:x("~")}})();(function constants(){var x=a.makeConstList
D.bnv=new A.b9(null,F.aHi,C.ai,null,y.A)
D.bqh=new A.fo(H.Z7,"Sin ex\xe1menes","Cuando termines un examen aparecer\xe1 aqu\xed.",null,null)
D.cVR=new A.K("Exportar lo mostrado (CSV)",null,null,null,null,null,null,null,null,null,null)
D.czd=new A.c3("csv",null,!0,48,null,null,null,D.cVR,null,y._)
D.cVW=new A.K("Exportar lo mostrado con respuestas (JSON)",null,null,null,null,null,null,null,null,null,null)
D.czD=new A.c3("json",null,!0,48,null,null,null,D.cVW,null,y._)
D.bHD=x([D.czd,D.czD],y.O)
D.bLe=x([C.Yc,C.btL,C.btJ,C.btK],A.N("w<p3>"))
D.cUa=new A.K("Abrir y revisar",null,null,null,null,null,null,null,null,null,null)
D.cz9=new A.c3("open",null,!0,48,null,null,null,D.cUa,null,y._)
D.cyK=new A.c3("config",null,!0,48,null,null,null,E.aHB,null,y._)
D.cY_=new A.K("Borrar del historial\u2026",null,null,null,null,null,null,null,null,null,null)
D.czK=new A.c3("delete",null,!0,48,null,null,null,D.cY_,null,y._)
D.bVb=x([D.cz9,D.cyK,D.czK],y.O)
D.cWx=new A.K("Historial de ex\xe1menes",null,null,null,null,null,null,null,null,null,null)})();(function lazyInitializers(){var x=a.lazyFinal
x($,"dUV","df5",()=>C.bF.wA(new B.cDB(),A.N("B<kJ>"),A.N("+(h,kh?,p3)")))})()};
(a=>{a["E1mBdbShc11Wj2fbaKELYHvINOM="]=a.current})($__dart_deferred_initializers__);