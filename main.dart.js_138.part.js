((a,b)=>{a[b]=a[b]||{}})(self,"$__dart_deferred_initializers__")
$__dart_deferred_initializers__.current=function(a,b,c,$){var J,A,C,G,E,B={
duU(){return new B.G4(null)},
cJF:function cJF(){},
G4:function G4(d){this.a=d},
aTf:function aTf(d,e){var _=this
_.w=d
_.x=""
_.y=null
_.z=e
_.d=$
_.c=_.a=null},
cce:function cce(d,e,f){this.a=d
this.b=e
this.c=f},
ccd:function ccd(){},
ccf:function ccf(d){this.a=d},
ccc:function ccc(d){this.a=d},
ccg:function ccg(d){this.a=d},
ccb:function ccb(d,e){this.a=d
this.b=e},
cch:function cch(d){this.a=d},
cca:function cca(d,e){this.a=d
this.b=e},
cci:function cci(d){this.a=d},
cc9:function cc9(d,e){this.a=d
this.b=e},
ccj:function ccj(d,e){this.a=d
this.b=e},
cc7:function cc7(d,e){this.a=d
this.b=e},
cc8:function cc8(d,e){this.a=d
this.b=e},
ajJ:function ajJ(d,e,f){this.c=d
this.d=e
this.a=f},
cyX:function cyX(d,e){this.a=d
this.b=e},
cyW:function cyW(d,e,f){this.a=d
this.b=e
this.c=f},
cyV:function cyV(){},
duL(d){var x,w,v,u,t,s,r,q,p,o,n,m,l=new B.bmB(),k=y.s,j=A.a([A.a(["nombre","modo","estado","inicio_utc","fin_utc","total","correctas","incorrectas","en_blanco","calificacion","tiempo_total_s"],k)],y.E)
for(x=J.a4(d);x.p();){w=x.gD()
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
m=m==null?"":C.e.bb(m,1)
j.push(A.a([v,u.a.d,t.d,s,r,""+q,""+p,""+o,""+n,m,""+C.d.aE(w.at,1000)],k))}return A.d58(j)},
bmB:function bmB(){}},D,F,H,I,K,L,M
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
B.G4.prototype={
a0(){return new B.aTf(new A.cF(C.cl,$.al()),C.ZD)}}
B.aTf.prototype={
m(){var x=this.w
x.ai$=$.al()
x.ah$=0
this.ap()},
Z5(d){return this.bgl(d)},
bgl(d){var x=0,w=A.n(y.n),v=this,u,t
var $async$Z5=A.j(function(e,f){if(e===1)return A.k(f,w)
for(;;)switch(x){case 0:x=2
return A.d(A.xW("repasa_examenes.csv",new Uint8Array(A.dx(C.b0.bO(B.duL(d)))),"text/csv"),$async$Z5)
case 2:u=f
t=v.c
if(t!=null&&u)A.bP(t,"Historial exportado (CSV)",null)
return A.l(null,w)}})
return A.m($async$Z5,w)},
PB(d){return this.bgm(d)},
bgm(d){var x=0,w=A.n(y.n),v=this,u,t,s,r,q,p,o,n,m
var $async$PB=A.j(function(e,f){if(e===1)return A.k(f,w)
for(;;)switch(x){case 0:s=v.gaF().a4($.aH(),y.H).gfe()
r=A.a([],y.s)
for(u=J.a4(d);u.p();)r.push(u.gD().a)
q=A
p="repasa_examenes.json"
o=Uint8Array
n=A
m=C.b0
x=3
return A.d(s.Lf(r),$async$PB)
case 3:x=2
return A.d(q.xW(p,new o(n.dx(m.bO(f))),"application/json"),$async$PB)
case 2:t=f
s=v.c
if(s!=null&&t)A.bP(s,"Historial exportado (JSON)",null)
return A.l(null,w)}})
return A.m($async$PB,w)},
IM(d){return this.be9(d)},
be9(d){var x=0,w=A.n(y.n),v,u=this,t
var $async$IM=A.j(function(e,f){if(e===1)return A.k(f,w)
for(;;)switch(x){case 0:t=u.c
t.toString
x=3
return A.d(A.fW(t,"Borrar",!0,"Se borrar\xe1 \xab"+d.b+"\xbb con todas sus respuestas, en todos tus dispositivos. Tus preguntas y tus tarjetas no cambian.","Borrar del historial","BORRAR"),$async$IM)
case 3:if(!f){x=1
break}x=4
return A.d(u.gaF().a4($.aH(),y.H).gfe().a3v(A.a([d.a],y.s)),$async$IM)
case 4:t=u.c
if(t!=null)A.bP(t,"Examen borrado del historial",null)
case 1:return A.l(v,w)}})
return A.m($async$IM,w)},
B(d){var x,w,v,u,t,s=this,r=null,q=A.aU(d),p=s.gaF().U($.dmN().$1(new A.cA(s.x,s.y,s.z)),y.Z),o=A.aD(d,C.aW,y.w).w.a.a<600?12:24,n=y.p,m=A.e4(A.a([A.hX(r,!0,E.a05,r,new B.ccd(),new B.cce(s,p,d),C.bl,"Exportar",y.N)],n),r,r,!0,!0,r,r,1,r,r,r,!1,r,!1,r,r,r,r,!0,r,r,r,r,r,D.d2K,r,r,r,1,r,!0),l=A.dS(r,C.C,!1,r,!0,C.L,r,A.dZ(),s.w,r,r,r,r,r,2,A.kX(r,r,r,r,r,r,r,r,!0,r,r,r,r,r,r,r,r,r,r,r,r,r,r,r,r,r,r,r,r,r,r,"Buscar por nombre",r,r,r,r,r,r,r,r,r,r,!0,!0,!1,r,C.Kb,r,r,r,r,r,r,s.x.length===0?r:A.cb(r,r,r,F.a0l,r,r,r,new B.ccf(s),r,r,r,"Limpiar",r),r,r,r,r,r,r),C.Q,!0,r,r,!0,r,!1,r,C.aH,r,r,r,r,r,r,r,r,r,1,r,r,!1,"\u2022",r,new B.ccg(s),r,r,r,!1,r,r,!1,r,!0,r,C.aO,r,r,r,r,r,r,r,r,r,r,r,r,!0,C.Z,r,C.aS,r,r,r,r),k=s.y,j=A.a([D.bqN],y.Y)
for(x=y.A,w=0;w<8;++w){v=C.BE[w]
j.push(new A.b9(v,A.o(v.d,r,r,r,r,r,r,r,r,r),C.ai,r,x))}k=A.aL(new A.cV("Modo",k,j,new B.cch(s),r,y.t),1)
j=s.z
x=A.a([],y.g)
for(u=y.Q,w=0;w<4;++w){t=D.bPf[w]
x.push(new A.b9(t,A.o(t.c,r,r,r,r,r,r,r,r,r),C.ai,r,u))}return A.dB(m,r,A.eE(A.a([new L.jj(A.Y(A.a([l,C.an,A.aq(A.a([k,C.bj,A.aL(new A.cV("Orden",j,x,new B.cci(s),r,y.F),1)],n),C.m,r,C.i,C.j,0,r,r),C.bq,new A.es(p,new B.ccj(s,q),r,y.R)],n),C.F,r,C.i,C.j,0,C.k),900,r)],n),new A.aa(o,12,o,40),r,!1),r,!1,r,r)}}
B.ajJ.prototype={
B(d){var x,w,v,u=null,t=A.aU(d),s=this.c,r=s.d===C.zQ,q=s.c.a,p=I.ans(q)
p=A.aQ(p,r?t.w:t.d,u,u)
x=A.o(s.b,u,1,C.V,u,u,u,u,u,u)
w=G.b7c(s.e)
v=r?"Abandonado":""+s.y+" correctas, "+s.z+" incorrectas, "+s.Q+" en blanco de "+s.x
v=A.o(q.d+" \xb7 "+w+"\n"+v,u,u,u,u,u,u,u,u,u)
w=A.a([],y.p)
if(!r)w.push(A.o(K.a_f(s.as),u,u,u,u,u,A.ac(u,u,t.r,u,u,u,u,u,u,u,u,u,u,u,C.bC,u,u,!0,u,u,u,u,u,u,u,u),u,u,u))
w.push(A.hX(u,!0,u,u,new B.cyV(),new B.cyW(this,d,s),C.bl,"M\xe1s",y.N))
return new A.V(C.cR,new A.dU(A.h0(!1,u,u,u,!0,u,u,u,!0,!0,u,p,u,u,u,u,u,new B.cyX(d,s),!1,u,u,u,u,u,v,u,x,u,u,A.aq(w,C.m,u,C.i,C.w,0,u,u),u),C.U,18,u,!1,u,u),u)}}
var z=a.updateTypes([])
B.cJF.prototype={
$2(d,e){d.U(A.dQ(C.ho),y.S)
return d.U($.aH(),y.H).gfe().a5_(e.b,e.a,e.c)},
$S:1706}
B.cce.prototype={
$1(d){var x,w=this.b.gq()
if(w==null)w=M.a5U
if(J.ey(w))A.bP(this.c,"No hay ex\xe1menes que exportar.",null)
else{x=this.a
if(d==="csv")x.Z5(w)
else x.PB(w)}},
$S:8}
B.ccd.prototype={
$1(d){return D.bLy},
$S:33}
B.ccf.prototype={
$0(){var x=this.a
x.w.k7(C.nd)
x.E(new B.ccc(x))},
$S:0}
B.ccc.prototype={
$0(){return this.a.x=""},
$S:0}
B.ccg.prototype={
$1(d){var x=this.a
return x.E(new B.ccb(x,d))},
$S:8}
B.ccb.prototype={
$0(){return this.a.x=this.b},
$S:0}
B.cch.prototype={
$1(d){var x=this.a
return x.E(new B.cca(x,d))},
$S:352}
B.cca.prototype={
$0(){return this.a.y=this.b},
$S:0}
B.cci.prototype={
$1(d){var x
if(d!=null){x=this.a
x.E(new B.cc9(x,d))}},
$S:1707}
B.cc9.prototype={
$0(){return this.a.z=this.b},
$S:0}
B.ccj.prototype={
$1(d){var x,w,v,u,t,s,r=null,q=y.L,p=A.a([],q)
for(x=J.cq(d),w=x.gaa(d);w.p();){v=w.gD()
if(v.d===C.Yq)p.push(v)}q=A.a([],q)
for(w=x.gaa(d);w.p();){v=w.gD()
if(v.d===C.zQ)q.push(v)}if(x.ga6(d))return D.btE
x=y.p
w=A.a([],x)
for(v=p.length,u=this.a,t=0;t<p.length;p.length===v||(0,A.y)(p),++t){s=p[t]
w.push(new B.ajJ(s,new B.cc7(u,s),r))}if(q.length!==0){p=A.a([C.fk,A.o("Abandonados (no cuentan en las estad\xedsticas)",r,r,r,r,r,A.ac(r,r,this.b.d,r,r,r,r,r,r,r,r,r,r,r,C.a7,r,r,!0,r,r,r,r,r,r,r,r),r,r,r),C.S],x)
for(x=q.length,t=0;t<q.length;q.length===x||(0,A.y)(q),++t){s=q[t]
p.push(new B.ajJ(s,new B.cc8(u,s),r))}C.b.t(w,p)}return A.Y(w,C.F,r,C.i,C.j,0,C.k)},
$S:1708}
B.cc7.prototype={
$0(){return this.a.IM(this.b)},
$S:0}
B.cc8.prototype={
$0(){return this.a.IM(this.b)},
$S:0}
B.cyX.prototype={
$0(){return A.aK(this.a).bs("/evaluacion/resultado/"+this.b.a,null,y.X)},
$S:0}
B.cyW.prototype={
$1(d){var x,w,v=this
switch(d){case"open":A.aK(v.b).bs("/evaluacion/resultado/"+v.c.a,null,y.X)
break
case"config":x=v.c
w=x.c
A.aK(v.b).bs("/evaluacion/nuevo?modo="+w.a.c,new A.rM(w,x.b),y.X)
break
case"delete":v.a.d.$0()
break}},
$S:8}
B.cyV.prototype={
$1(d){return D.bZr},
$S:33}
B.bmB.prototype={
$1(d){return d==null?"":new A.ar(A.dE(d,0),0,!0).MT()},
$S:1709};(function inheritance(){var x=a.inherit,w=a.inheritMany
x(B.cJF,A.ii)
x(B.G4,A.hH)
x(B.aTf,A.hx)
w(A.ec,[B.cce,B.ccd,B.ccg,B.cch,B.cci,B.ccj,B.cyW,B.cyV,B.bmB])
w(A.fm,[B.ccf,B.ccc,B.ccb,B.cca,B.cc9,B.cc7,B.cc8,B.cyX])
x(B.ajJ,A.a0)})()
A.ft(b.typeUniverse,JSON.parse('{"G4":{"J":[],"f":[]},"aTf":{"a7":["G4"]},"ajJ":{"a0":[],"f":[]}}'))
var y=(function rtii(){var x=A.N
return{Z:x("bd<B<kU>>"),R:x("es<B<kU>>"),Q:x("b9<pu>"),A:x("b9<ky?>"),g:x("w<b9<pu>>"),Y:x("w<b9<ky?>>"),L:x("w<kU>"),E:x("w<B<h>>"),O:x("w<hq<h>>"),s:x("w<h>"),p:x("w<f>"),F:x("cV<pu>"),t:x("cV<ky?>"),w:x("hd"),_:x("c4<h>"),H:x("eP"),N:x("h"),S:x("e"),X:x("F?"),n:x("~")}})();(function constants(){var x=a.makeConstList
D.bqN=new A.b9(null,F.aJ1,C.ai,null,y.A)
D.btE=new A.fv(H.a_C,"Sin ex\xe1menes","Cuando termines un examen aparecer\xe1 aqu\xed.",null,null)
D.d21=new A.M("Exportar lo mostrado (CSV)",null,null,null,null,null,null,null,null,null,null)
D.cEc=new A.c4("csv",null,!0,48,null,null,null,D.d21,null,y._)
D.d26=new A.M("Exportar lo mostrado con respuestas (JSON)",null,null,null,null,null,null,null,null,null,null)
D.cEC=new A.c4("json",null,!0,48,null,null,null,D.d26,null,y._)
D.bLy=x([D.cEc,D.cEC],y.O)
D.bPf=x([C.ZD,C.bxc,C.bxa,C.bxb],A.N("w<pu>"))
D.d0g=new A.M("Abrir y revisar",null,null,null,null,null,null,null,null,null,null)
D.cE8=new A.c4("open",null,!0,48,null,null,null,D.d0g,null,y._)
D.cDJ=new A.c4("config",null,!0,48,null,null,null,E.aJk,null,y._)
D.d4d=new A.M("Borrar del historial\u2026",null,null,null,null,null,null,null,null,null,null)
D.cEJ=new A.c4("delete",null,!0,48,null,null,null,D.d4d,null,y._)
D.bZr=x([D.cE8,D.cDJ,D.cEJ],y.O)
D.d2K=new A.M("Historial de ex\xe1menes",null,null,null,null,null,null,null,null,null,null)})();(function lazyInitializers(){var x=a.lazyFinal
x($,"e2G","dmN",()=>C.bv.xc(new B.cJF(),A.N("B<kU>"),A.N("+(h,ky?,pu)")))})()};
(a=>{a["ajnLeB98BWuwmyJp+xWKNFZcQUo="]=a.current})($__dart_deferred_initializers__);