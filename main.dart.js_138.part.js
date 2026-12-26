((a,b)=>{a[b]=a[b]||{}})(self,"$__dart_deferred_initializers__")
$__dart_deferred_initializers__.current=function(a,b,c,$){var J,A,C,G,E,B={
dqS(){return new B.FN(null)},
cGp:function cGp(){},
FN:function FN(d){this.a=d},
aRX:function aRX(d,e){var _=this
_.w=d
_.x=""
_.y=null
_.z=e
_.d=$
_.c=_.a=null},
c9J:function c9J(d,e,f){this.a=d
this.b=e
this.c=f},
c9I:function c9I(){},
c9K:function c9K(d){this.a=d},
c9H:function c9H(d){this.a=d},
c9L:function c9L(d){this.a=d},
c9G:function c9G(d,e){this.a=d
this.b=e},
c9M:function c9M(d){this.a=d},
c9F:function c9F(d,e){this.a=d
this.b=e},
c9N:function c9N(d){this.a=d},
c9E:function c9E(d,e){this.a=d
this.b=e},
c9O:function c9O(d,e){this.a=d
this.b=e},
c9C:function c9C(d,e){this.a=d
this.b=e},
c9D:function c9D(d,e){this.a=d
this.b=e},
aiP:function aiP(d,e,f){this.c=d
this.d=e
this.a=f},
cwc:function cwc(d,e){this.a=d
this.b=e},
cwb:function cwb(d,e,f){this.a=d
this.b=e
this.c=f},
cwa:function cwa(){},
dqJ(d){var x,w,v,u,t,s,r,q,p,o,n,m,l=new B.bl8(),k=y.s,j=A.a([A.a(["nombre","modo","estado","inicio_utc","fin_utc","total","correctas","incorrectas","en_blanco","calificacion","tiempo_total_s"],k)],y.E)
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
m=m==null?"":C.e.b9(m,1)
j.push(A.a([v,u.a.d,t.d,s,r,""+q,""+p,""+o,""+n,m,""+C.d.aG(w.at,1000)],k))}return A.d1q(j)},
bl8:function bl8(){}},D,F,H,I,K,L,M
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
B.FN.prototype={
a0(){return new B.aRX(new A.cC(C.cq,$.ap()),C.YL)}}
B.aRX.prototype={
m(){var x=this.w
x.ai$=$.ap()
x.ah$=0
this.av()},
Y4(d){return this.be2(d)},
be2(d){var x=0,w=A.p(y.n),v=this,u,t
var $async$Y4=A.l(function(e,f){if(e===1)return A.m(f,w)
for(;;)switch(x){case 0:x=2
return A.d(A.xH("repasa_examenes.csv",new Uint8Array(A.du(C.aZ.bQ(B.dqJ(d)))),"text/csv"),$async$Y4)
case 2:u=f
t=v.c
if(t!=null&&u)A.bT(t,"Historial exportado (CSV)",null)
return A.n(null,w)}})
return A.o($async$Y4,w)},
OS(d){return this.be3(d)},
be3(d){var x=0,w=A.p(y.n),v=this,u,t,s,r,q,p,o,n,m
var $async$OS=A.l(function(e,f){if(e===1)return A.m(f,w)
for(;;)switch(x){case 0:s=v.gaL().ab($.aF(),y.H).gf4()
r=A.a([],y.s)
for(u=J.a4(d);u.p();)r.push(u.gD().a)
q=A
p="repasa_examenes.json"
o=Uint8Array
n=A
m=C.aZ
x=3
return A.d(s.Kz(r),$async$OS)
case 3:x=2
return A.d(q.xH(p,new o(n.du(m.bQ(f))),"application/json"),$async$OS)
case 2:t=f
s=v.c
if(s!=null&&t)A.bT(s,"Historial exportado (JSON)",null)
return A.n(null,w)}})
return A.o($async$OS,w)},
I5(d){return this.bbR(d)},
bbR(d){var x=0,w=A.p(y.n),v,u=this,t
var $async$I5=A.l(function(e,f){if(e===1)return A.m(f,w)
for(;;)switch(x){case 0:t=u.c
t.toString
x=3
return A.d(A.fS(t,"Borrar",!0,"Se borrar\xe1 \xab"+d.b+"\xbb con todas sus respuestas, en todos tus dispositivos. Tus preguntas y tus tarjetas no cambian.","Borrar del historial","BORRAR"),$async$I5)
case 3:if(!f){x=1
break}x=4
return A.d(u.gaL().ab($.aF(),y.H).gf4().a2n(A.a([d.a],y.s)),$async$I5)
case 4:t=u.c
if(t!=null)A.bT(t,"Examen borrado del historial",null)
case 1:return A.n(v,w)}})
return A.o($async$I5,w)},
B(d){var x,w,v,u,t,s=this,r=null,q=A.aT(d),p=s.gaL().U($.diN().$1(new A.cx(s.x,s.y,s.z)),y.Z),o=A.b4(d,C.aV,y.w).w.a.a<600?12:24,n=y.p,m=A.e0(A.a([A.hU(r,!0,E.a_a,r,new B.c9I(),new B.c9J(s,p,d),C.bh,"Exportar",y.N)],n),r,r,!0,!0,r,r,1,r,r,r,!1,r,!1,r,r,r,r,!0,r,r,r,r,r,D.d0u,r,r,r,1,r,!0),l=A.dO(r,C.B,!1,r,!0,C.J,r,A.dV(),s.w,r,r,r,r,r,2,A.lr(r,r,r,r,r,r,r,r,!0,r,r,r,r,r,r,r,r,r,r,r,r,r,r,r,r,r,r,r,r,r,r,"Buscar por nombre",r,r,r,r,r,r,r,r,r,r,!0,!0,!1,r,C.JG,r,r,r,r,r,r,s.x.length===0?r:A.ca(r,r,r,F.a_q,r,r,r,new B.c9K(s),r,r,r,"Limpiar",r),r,r,r,r,r,r),C.P,!0,r,r,!0,r,!1,r,C.aF,r,r,r,r,r,r,r,r,r,1,r,r,!1,"\u2022",r,new B.c9L(s),r,r,r,!1,r,r,!1,r,!0,r,C.aL,r,r,r,r,r,r,r,r,r,r,r,r,!0,C.Z,r,C.aP,r,r,r,r),k=s.y,j=A.a([D.bph],y.Y)
for(x=y.A,w=0;w<8;++w){v=C.Bg[w]
j.push(new A.bc(v,A.k(v.d,r,r,r,r,r,r,r,r,r),C.aj,r,x))}k=A.aO(new A.cW("Modo",k,j,new B.c9M(s),r,y.t),1)
j=s.z
x=A.a([],y.g)
for(u=y.Q,w=0;w<4;++w){t=D.bNs[w]
x.push(new A.bc(t,A.k(t.c,r,r,r,r,r,r,r,r,r),C.aj,r,u))}return A.dz(m,r,A.ey(A.a([new L.jd(A.a_(A.a([l,C.am,A.aq(A.a([k,C.bf,A.aO(new A.cW("Orden",j,x,new B.c9N(s),r,y.F),1)],n),C.m,r,C.i,C.j,0,r,r),C.bo,new A.en(p,new B.c9O(s,q),r,y.R)],n),C.G,r,C.i,C.j),900,r)],n),new A.ac(o,12,o,40),r,!1),r,!1,r,r)}}
B.aiP.prototype={
B(d){var x,w,v,u=null,t=A.aT(d),s=this.c,r=s.d===C.zr,q=s.c.a,p=I.aml(q)
p=A.aP(p,r?t.w:t.d,u,u)
x=A.k(s.b,u,1,C.V,u,u,u,u,u,u)
w=G.b5M(s.e)
v=r?"Abandonado":""+s.y+" correctas, "+s.z+" incorrectas, "+s.Q+" en blanco de "+s.x
v=A.k(q.d+" \xb7 "+w+"\n"+v,u,u,u,u,u,u,u,u,u)
w=A.a([],y.p)
if(!r)w.push(A.k(K.ZH(s.as),u,u,u,u,u,A.ab(u,u,t.r,u,u,u,u,u,u,u,u,u,u,u,C.bA,u,u,!0,u,u,u,u,u,u,u,u),u,u,u))
w.push(A.hU(u,!0,u,u,new B.cwa(),new B.cwb(this,d,s),C.bh,"M\xe1s",y.N))
return new A.Z(C.cV,new A.dR(A.hb(!1,u,u,u,!0,u,u,u,!0,!0,u,p,u,u,u,u,u,new B.cwc(d,s),!1,u,u,u,u,u,v,u,x,u,u,A.aq(w,C.m,u,C.i,C.v,0,u,u),u),C.T,18,u,!1,u,u),u)}}
var z=a.updateTypes([])
B.cGp.prototype={
$2(d,e){d.U(A.dP(C.he),y.S)
return d.U($.aF(),y.H).gf4().a3S(e.b,e.a,e.c)},
$S:1680}
B.c9J.prototype={
$1(d){var x,w=this.b.gq()
if(w==null)w=M.a4V
if(J.eE(w))A.bT(this.c,"No hay ex\xe1menes que exportar.",null)
else{x=this.a
if(d==="csv")x.Y4(w)
else x.OS(w)}},
$S:8}
B.c9I.prototype={
$1(d){return D.bJM},
$S:32}
B.c9K.prototype={
$0(){var x=this.a
x.w.k8(C.mV)
x.E(new B.c9H(x))},
$S:0}
B.c9H.prototype={
$0(){return this.a.x=""},
$S:0}
B.c9L.prototype={
$1(d){var x=this.a
return x.E(new B.c9G(x,d))},
$S:8}
B.c9G.prototype={
$0(){return this.a.x=this.b},
$S:0}
B.c9M.prototype={
$1(d){var x=this.a
return x.E(new B.c9F(x,d))},
$S:550}
B.c9F.prototype={
$0(){return this.a.y=this.b},
$S:0}
B.c9N.prototype={
$1(d){var x
if(d!=null){x=this.a
x.E(new B.c9E(x,d))}},
$S:1681}
B.c9E.prototype={
$0(){return this.a.z=this.b},
$S:0}
B.c9O.prototype={
$1(d){var x,w,v,u,t,s,r=null,q=y.L,p=A.a([],q)
for(x=J.ck(d),w=x.ga9(d);w.p();){v=w.gD()
if(v.d===C.XA)p.push(v)}q=A.a([],q)
for(w=x.ga9(d);w.p();){v=w.gD()
if(v.d===C.zr)q.push(v)}if(x.ga4(d))return D.bs4
x=y.p
w=A.a([],x)
for(v=p.length,u=this.a,t=0;t<p.length;p.length===v||(0,A.x)(p),++t){s=p[t]
w.push(new B.aiP(s,new B.c9C(u,s),r))}if(q.length!==0){p=A.a([C.fe,A.k("Abandonados (no cuentan en las estad\xedsticas)",r,r,r,r,r,A.ab(r,r,this.b.d,r,r,r,r,r,r,r,r,r,r,r,C.a5,r,r,!0,r,r,r,r,r,r,r,r),r,r,r),C.R],x)
for(x=q.length,t=0;t<q.length;q.length===x||(0,A.x)(q),++t){s=q[t]
p.push(new B.aiP(s,new B.c9D(u,s),r))}C.b.t(w,p)}return A.a_(w,C.G,r,C.i,C.j)},
$S:1682}
B.c9C.prototype={
$0(){return this.a.I5(this.b)},
$S:0}
B.c9D.prototype={
$0(){return this.a.I5(this.b)},
$S:0}
B.cwc.prototype={
$0(){return A.aG(this.a).br("/evaluacion/resultado/"+this.b.a,null,y.X)},
$S:0}
B.cwb.prototype={
$1(d){var x,w,v=this
switch(d){case"open":A.aG(v.b).br("/evaluacion/resultado/"+v.c.a,null,y.X)
break
case"config":x=v.c
w=x.c
A.aG(v.b).br("/evaluacion/nuevo?modo="+w.a.c,new A.rA(w,x.b),y.X)
break
case"delete":v.a.d.$0()
break}},
$S:8}
B.cwa.prototype={
$1(d){return D.bXD},
$S:32}
B.bl8.prototype={
$1(d){return d==null?"":new A.ao(A.dE(d,0),0,!0).Mb()},
$S:1683};(function inheritance(){var x=a.inherit,w=a.inheritMany
x(B.cGp,A.id)
x(B.FN,A.hD)
x(B.aRX,A.hv)
w(A.e6,[B.c9J,B.c9I,B.c9L,B.c9M,B.c9N,B.c9O,B.cwb,B.cwa,B.bl8])
w(A.f7,[B.c9K,B.c9H,B.c9G,B.c9F,B.c9E,B.c9C,B.c9D,B.cwc])
x(B.aiP,A.a1)})()
A.fn(b.typeUniverse,JSON.parse('{"FN":{"J":[],"f":[]},"aRX":{"a9":["FN"]},"aiP":{"a1":[],"f":[]}}'))
var y=(function rtii(){var x=A.N
return{Z:x("be<B<kQ>>"),R:x("en<B<kQ>>"),Q:x("bc<pg>"),A:x("bc<ks?>"),g:x("w<bc<pg>>"),Y:x("w<bc<ks?>>"),L:x("w<kQ>"),E:x("w<B<h>>"),O:x("w<ho<h>>"),s:x("w<h>"),p:x("w<f>"),F:x("cW<pg>"),t:x("cW<ks?>"),w:x("hc"),_:x("c5<h>"),H:x("eK"),N:x("h"),S:x("e"),X:x("F?"),n:x("~")}})();(function constants(){var x=a.makeConstList
D.bph=new A.bc(null,F.aHR,C.aj,null,y.A)
D.bs4=new A.fp(H.ZG,"Sin ex\xe1menes","Cuando termines un examen aparecer\xe1 aqu\xed.",null,null)
D.d_M=new A.L("Exportar lo mostrado (CSV)",null,null,null,null,null,null,null,null,null,null)
D.cCi=new A.c5("csv",null,!0,48,null,null,null,D.d_M,null,y._)
D.d_R=new A.L("Exportar lo mostrado con respuestas (JSON)",null,null,null,null,null,null,null,null,null,null)
D.cCI=new A.c5("json",null,!0,48,null,null,null,D.d_R,null,y._)
D.bJM=x([D.cCi,D.cCI],y.O)
D.bNs=x([C.YL,C.bvD,C.bvB,C.bvC],A.N("w<pg>"))
D.cZ2=new A.L("Abrir y revisar",null,null,null,null,null,null,null,null,null,null)
D.cCe=new A.c5("open",null,!0,48,null,null,null,D.cZ2,null,y._)
D.cBP=new A.c5("config",null,!0,48,null,null,null,E.aI9,null,y._)
D.d1X=new A.L("Borrar del historial\u2026",null,null,null,null,null,null,null,null,null,null)
D.cCP=new A.c5("delete",null,!0,48,null,null,null,D.d1X,null,y._)
D.bXD=x([D.cCe,D.cBP,D.cCP],y.O)
D.d0u=new A.L("Historial de ex\xe1menes",null,null,null,null,null,null,null,null,null,null)})();(function lazyInitializers(){var x=a.lazyFinal
x($,"dZ8","diN",()=>C.bz.wQ(new B.cGp(),A.N("B<kQ>"),A.N("+(h,ks?,pg)")))})()};
(a=>{a["w4lj7VGz44Aw+xDmBohZYsmH8gE="]=a.current})($__dart_deferred_initializers__);