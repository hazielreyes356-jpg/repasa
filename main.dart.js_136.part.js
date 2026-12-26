((a,b)=>{a[b]=a[b]||{}})(self,"$__dart_deferred_initializers__")
$__dart_deferred_initializers__.current=function(a,b,c,$){var J,A,C,G,E,B={
dvp(){return new B.G8(null)},
cK8:function cK8(){},
G8:function G8(d){this.a=d},
aTk:function aTk(d,e){var _=this
_.w=d
_.x=""
_.y=null
_.z=e
_.d=$
_.c=_.a=null},
ccn:function ccn(d,e,f){this.a=d
this.b=e
this.c=f},
ccm:function ccm(){},
cco:function cco(d){this.a=d},
ccl:function ccl(d){this.a=d},
ccp:function ccp(d){this.a=d},
cck:function cck(d,e){this.a=d
this.b=e},
ccq:function ccq(d){this.a=d},
ccj:function ccj(d,e){this.a=d
this.b=e},
ccr:function ccr(d){this.a=d},
cci:function cci(d,e){this.a=d
this.b=e},
ccs:function ccs(d,e){this.a=d
this.b=e},
ccg:function ccg(d,e){this.a=d
this.b=e},
cch:function cch(d,e){this.a=d
this.b=e},
ajO:function ajO(d,e,f){this.c=d
this.d=e
this.a=f},
cz5:function cz5(d,e){this.a=d
this.b=e},
cz4:function cz4(d,e,f){this.a=d
this.b=e
this.c=f},
cz3:function cz3(){},
dvg(d){var x,w,v,u,t,s,r,q,p,o,n,m,l=new B.bmG(),k=y.s,j=A.a([A.a(["nombre","modo","estado","inicio_utc","fin_utc","total","correctas","incorrectas","en_blanco","calificacion","tiempo_total_s"],k)],y.E)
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
j.push(A.a([v,u.a.d,t.d,s,r,""+q,""+p,""+o,""+n,m,""+C.d.aF(w.at,1000)],k))}return A.d5D(j)},
bmG:function bmG(){}},D,F,H,I,K,L,M
J=c[1]
A=c[0]
C=c[2]
G=c[54]
E=c[100]
B=a.updateHolder(c[17],B)
D=c[101]
F=c[102]
H=c[103]
I=c[50]
K=c[56]
L=c[57]
M=c[92]
B.G8.prototype={
a0(){return new B.aTk(new A.cG(C.cp,$.al()),C.ZI)}}
B.aTk.prototype={
m(){var x=this.w
x.ai$=$.al()
x.ah$=0
this.ap()},
Ze(d){return this.bgM(d)},
bgM(d){var x=0,w=A.n(y.n),v=this,u,t
var $async$Ze=A.j(function(e,f){if(e===1)return A.k(f,w)
for(;;)switch(x){case 0:x=2
return A.d(A.xX("repasa_examenes.csv",new Uint8Array(A.dy(C.b0.bO(B.dvg(d)))),"text/csv"),$async$Ze)
case 2:u=f
t=v.c
if(t!=null&&u)A.bP(t,"Historial exportado (CSV)",null)
return A.l(null,w)}})
return A.m($async$Ze,w)},
PH(d){return this.bgN(d)},
bgN(d){var x=0,w=A.n(y.n),v=this,u,t,s,r,q,p,o,n,m
var $async$PH=A.j(function(e,f){if(e===1)return A.k(f,w)
for(;;)switch(x){case 0:s=v.gaE().a4($.aH(),y.H).gfg()
r=A.a([],y.s)
for(u=J.a4(d);u.p();)r.push(u.gD().a)
q=A
p="repasa_examenes.json"
o=Uint8Array
n=A
m=C.b0
x=3
return A.d(s.Lj(r),$async$PH)
case 3:x=2
return A.d(q.xX(p,new o(n.dy(m.bO(f))),"application/json"),$async$PH)
case 2:t=f
s=v.c
if(s!=null&&t)A.bP(s,"Historial exportado (JSON)",null)
return A.l(null,w)}})
return A.m($async$PH,w)},
IO(d){return this.beu(d)},
beu(d){var x=0,w=A.n(y.n),v,u=this,t
var $async$IO=A.j(function(e,f){if(e===1)return A.k(f,w)
for(;;)switch(x){case 0:t=u.c
t.toString
x=3
return A.d(A.fW(t,"Borrar",!0,"Se borrar\xe1 \xab"+d.b+"\xbb con todas sus respuestas, en todos tus dispositivos. Tus preguntas y tus tarjetas no cambian.","Borrar del historial","BORRAR"),$async$IO)
case 3:if(!f){x=1
break}x=4
return A.d(u.gaE().a4($.aH(),y.H).gfg().a3F(A.a([d.a],y.s)),$async$IO)
case 4:t=u.c
if(t!=null)A.bP(t,"Examen borrado del historial",null)
case 1:return A.l(v,w)}})
return A.m($async$IO,w)},
B(d){var x,w,v,u,t,s=this,r=null,q=A.aS(d),p=s.gaE().U($.dni().$1(new A.cA(s.x,s.y,s.z)),y.Z),o=A.aC(d,C.aW,y.w).w.a.a<600?12:24,n=y.p,m=A.e_(A.a([A.hX(r,!0,E.a0c,r,new B.ccm(),new B.ccn(s,p,d),C.bl,"Exportar",y.N)],n),r,r,!0,!0,r,r,1,r,r,r,!1,r,!1,r,r,r,r,!0,r,r,r,r,r,D.d31,r,r,r,1,r,!0),l=A.dS(r,C.C,!1,r,!0,C.K,r,A.dZ(),s.w,r,r,r,r,r,2,A.kZ(r,r,r,r,r,r,r,r,!0,r,r,r,r,r,r,r,r,r,r,r,r,r,r,r,r,r,r,r,r,r,r,"Buscar por nombre",r,r,r,r,r,r,r,r,r,r,!0,!0,!1,r,C.Kl,r,r,r,r,r,r,s.x.length===0?r:A.ca(r,r,r,F.a0s,r,r,r,new B.cco(s),r,r,r,"Limpiar",r),r,r,r,r,r,r),C.Q,!0,r,r,!0,r,!1,r,C.aH,r,r,r,r,r,r,r,r,r,1,r,r,!1,"\u2022",r,new B.ccp(s),r,r,r,!1,r,r,!1,r,!0,r,C.aO,r,r,r,r,r,r,r,r,r,r,r,r,!0,C.Z,r,C.aS,r,r,r,r),k=s.y,j=A.a([D.bqU],y.Y)
for(x=y.A,w=0;w<8;++w){v=C.BN[w]
j.push(new A.ba(v,A.o(v.d,r,r,r,r,r,r,r,r,r),C.ai,r,x))}k=A.aL(new A.cV("Modo",k,j,new B.ccq(s),r,y.t),1)
j=s.z
x=A.a([],y.g)
for(u=y.Q,w=0;w<4;++w){t=D.bPt[w]
x.push(new A.ba(t,A.o(t.c,r,r,r,r,r,r,r,r,r),C.ai,r,u))}return A.dx(m,r,A.eG(A.a([new L.jl(A.W(A.a([l,C.an,A.an(A.a([k,C.bj,A.aL(new A.cV("Orden",j,x,new B.ccr(s),r,y.F),1)],n),C.m,r,C.i,C.j,0,r,r),C.bq,new A.es(p,new B.ccs(s,q),r,y.R)],n),C.F,r,C.i,C.j,0,C.k),900,r)],n),new A.aa(o,12,o,40),r,!1),r,!1,r,r)}}
B.ajO.prototype={
B(d){var x,w,v,u=null,t=A.aS(d),s=this.c,r=s.d===C.zV,q=s.c.a,p=I.any(q)
p=A.aQ(p,r?t.w:t.d,u,u)
x=A.o(s.b,u,1,C.V,u,u,u,u,u,u)
w=G.b7h(s.e)
v=r?"Abandonado":""+s.y+" correctas, "+s.z+" incorrectas, "+s.Q+" en blanco de "+s.x
v=A.o(q.d+" \xb7 "+w+"\n"+v,u,u,u,u,u,u,u,u,u)
w=A.a([],y.p)
if(!r)w.push(A.o(K.a_j(s.as),u,u,u,u,u,A.ac(u,u,t.r,u,u,u,u,u,u,u,u,u,u,u,C.bx,u,u,!0,u,u,u,u,u,u,u,u),u,u,u))
w.push(A.hX(u,!0,u,u,new B.cz3(),new B.cz4(this,d,s),C.bl,"M\xe1s",y.N))
return new A.V(C.cS,new A.dU(A.h0(!1,u,u,u,!0,u,u,u,!0,!0,u,p,u,u,u,u,u,new B.cz5(d,s),!1,u,u,u,u,u,v,u,x,u,u,A.an(w,C.m,u,C.i,C.w,0,u,u),u),C.U,18,u,!1,u,u),u)}}
var z=a.updateTypes([])
B.cK8.prototype={
$2(d,e){d.U(A.dQ(C.ht),y.S)
return d.U($.aH(),y.H).gfg().a59(e.b,e.a,e.c)},
$S:1712}
B.ccn.prototype={
$1(d){var x,w=this.b.gq()
if(w==null)w=M.a60
if(J.ev(w))A.bP(this.c,"No hay ex\xe1menes que exportar.",null)
else{x=this.a
if(d==="csv")x.Ze(w)
else x.PH(w)}},
$S:8}
B.ccm.prototype={
$1(d){return D.bLM},
$S:34}
B.cco.prototype={
$0(){var x=this.a
x.w.k7(C.ng)
x.E(new B.ccl(x))},
$S:0}
B.ccl.prototype={
$0(){return this.a.x=""},
$S:0}
B.ccp.prototype={
$1(d){var x=this.a
return x.E(new B.cck(x,d))},
$S:8}
B.cck.prototype={
$0(){return this.a.x=this.b},
$S:0}
B.ccq.prototype={
$1(d){var x=this.a
return x.E(new B.ccj(x,d))},
$S:546}
B.ccj.prototype={
$0(){return this.a.y=this.b},
$S:0}
B.ccr.prototype={
$1(d){var x
if(d!=null){x=this.a
x.E(new B.cci(x,d))}},
$S:1713}
B.cci.prototype={
$0(){return this.a.z=this.b},
$S:0}
B.ccs.prototype={
$1(d){var x,w,v,u,t,s,r=null,q=y.L,p=A.a([],q)
for(x=J.cq(d),w=x.gaa(d);w.p();){v=w.gD()
if(v.d===C.Yv)p.push(v)}q=A.a([],q)
for(w=x.gaa(d);w.p();){v=w.gD()
if(v.d===C.zV)q.push(v)}if(x.ga6(d))return D.btN
x=y.p
w=A.a([],x)
for(v=p.length,u=this.a,t=0;t<p.length;p.length===v||(0,A.y)(p),++t){s=p[t]
w.push(new B.ajO(s,new B.ccg(u,s),r))}if(q.length!==0){p=A.a([C.fo,A.o("Abandonados (no cuentan en las estad\xedsticas)",r,r,r,r,r,A.ac(r,r,this.b.d,r,r,r,r,r,r,r,r,r,r,r,C.a6,r,r,!0,r,r,r,r,r,r,r,r),r,r,r),C.S],x)
for(x=q.length,t=0;t<q.length;q.length===x||(0,A.y)(q),++t){s=q[t]
p.push(new B.ajO(s,new B.cch(u,s),r))}C.b.t(w,p)}return A.W(w,C.F,r,C.i,C.j,0,C.k)},
$S:1714}
B.ccg.prototype={
$0(){return this.a.IO(this.b)},
$S:0}
B.cch.prototype={
$0(){return this.a.IO(this.b)},
$S:0}
B.cz5.prototype={
$0(){return A.aI(this.a).bs("/evaluacion/resultado/"+this.b.a,null,y.X)},
$S:0}
B.cz4.prototype={
$1(d){var x,w,v=this
switch(d){case"open":A.aI(v.b).bs("/evaluacion/resultado/"+v.c.a,null,y.X)
break
case"config":x=v.c
w=x.c
A.aI(v.b).bs("/evaluacion/nuevo?modo="+w.a.c,new A.rM(w,x.b),y.X)
break
case"delete":v.a.d.$0()
break}},
$S:8}
B.cz3.prototype={
$1(d){return D.bZF},
$S:34}
B.bmG.prototype={
$1(d){return d==null?"":new A.aq(A.dE(d,0),0,!0).MY()},
$S:1715};(function inheritance(){var x=a.inherit,w=a.inheritMany
x(B.cK8,A.ij)
x(B.G8,A.hH)
x(B.aTk,A.hx)
w(A.ec,[B.ccn,B.ccm,B.ccp,B.ccq,B.ccr,B.ccs,B.cz4,B.cz3,B.bmG])
w(A.fo,[B.cco,B.ccl,B.cck,B.ccj,B.cci,B.ccg,B.cch,B.cz5])
x(B.ajO,A.a0)})()
A.fv(b.typeUniverse,JSON.parse('{"G8":{"J":[],"f":[]},"aTk":{"a7":["G8"]},"ajO":{"a0":[],"f":[]}}'))
var y=(function rtii(){var x=A.N
return{Z:x("be<B<kW>>"),R:x("es<B<kW>>"),Q:x("ba<pu>"),A:x("ba<kB?>"),g:x("w<ba<pu>>"),Y:x("w<ba<kB?>>"),L:x("w<kW>"),E:x("w<B<h>>"),O:x("w<hr<h>>"),s:x("w<h>"),p:x("w<f>"),F:x("cV<pu>"),t:x("cV<kB?>"),w:x("hf"),_:x("c4<h>"),H:x("eR"),N:x("h"),S:x("e"),X:x("F?"),n:x("~")}})();(function constants(){var x=a.makeConstList
D.bqU=new A.ba(null,F.aJ8,C.ai,null,y.A)
D.btN=new A.f8(H.a_I,"Sin ex\xe1menes","Cuando termines un examen aparecer\xe1 aqu\xed.",null,null)
D.d2j=new A.L("Exportar lo mostrado (CSV)",null,null,null,null,null,null,null,null,null,null)
D.cEr=new A.c4("csv",null,!0,48,null,null,null,D.d2j,null,y._)
D.d2o=new A.L("Exportar lo mostrado con respuestas (JSON)",null,null,null,null,null,null,null,null,null,null)
D.cER=new A.c4("json",null,!0,48,null,null,null,D.d2o,null,y._)
D.bLM=x([D.cEr,D.cER],y.O)
D.bPt=x([C.ZI,C.bxl,C.bxj,C.bxk],A.N("w<pu>"))
D.d0y=new A.L("Abrir y revisar",null,null,null,null,null,null,null,null,null,null)
D.cEn=new A.c4("open",null,!0,48,null,null,null,D.d0y,null,y._)
D.cDX=new A.c4("config",null,!0,48,null,null,null,E.aJr,null,y._)
D.d4u=new A.L("Borrar del historial\u2026",null,null,null,null,null,null,null,null,null,null)
D.cEY=new A.c4("delete",null,!0,48,null,null,null,D.d4u,null,y._)
D.bZF=x([D.cEn,D.cDX,D.cEY],y.O)
D.d31=new A.L("Historial de ex\xe1menes",null,null,null,null,null,null,null,null,null,null)})();(function lazyInitializers(){var x=a.lazyFinal
x($,"e3b","dni",()=>C.bv.xd(new B.cK8(),A.N("B<kW>"),A.N("+(h,kB?,pu)")))})()};
(a=>{a["m7qtwuaBSnzbzTI3SYiaXZvbmrE="]=a.current})($__dart_deferred_initializers__);