((a,b)=>{a[b]=a[b]||{}})(self,"$__dart_deferred_initializers__")
$__dart_deferred_initializers__.current=function(a,b,c,$){var J,A,D,B={cPi:function cPi(){},cMv:function cMv(){},cMu:function cMu(){},cLL:function cLL(){},VY:function VY(d){this.a=d},
dze(d){var w,v
for(w=0;w<3;++w){v=C.bS5[w]
if(v.c===d)return v}return C.On},
dzf(d){var w,v
for(w=0;w<4;++w){v=C.Kj[w]
if(v.c===d)return v}return C.mt},
dn_(d){var w,v,u,t,s,r,q,p,o,n,m=null,l="official_case_id",k=d.h(0,"id"),j=d.h(0,"title")
if(typeof k!="string"||typeof j!="string")return m
w=d.h(0,"case_content")
if(typeof w=="string")try{w=D.a4.fe(w,m)}catch(v){if(x.Y.b(A.af(v)))w=null
else throw v}u=new B.bbH()
t=new B.bbI()
s=B.dze(d.h(0,"kind"))
r=t.$1(d.h(0,"body"))
if(typeof d.h(0,l)=="string"){q=d.h(0,l)
q.toString
A.aa(q)}else q=m
p=x.f.b(w)?w.iQ(0,x.N,x.X):m
o=B.dzf(d.h(0,"status"))
t=t.$1(d.h(0,"admin_reply"))
if(typeof d.h(0,"user_id")=="string"){n=d.h(0,"user_id")
n.toString
A.aa(n)}n=u.$1(d.h(0,"created_at"))
u.$1(d.h(0,"updated_at"))
return new B.tM(k,s,j,r,q,p,o,t,n)},
dvh(d){var w,v,u,t,s,r,q="top_wrong_key",p=d.h(0,"official_question_id")
if(typeof p!="string")return null
w=new B.bBn()
v=J.i(d.h(0,"enough"),!0)
u=w.$1(d.h(0,"people"))
t=w.$1(d.h(0,"answers"))
s=w.$1(d.h(0,"correct"))
if(typeof d.h(0,q)=="string"){r=d.h(0,q)
r.toString
A.aa(r)}else r=null
return new B.GU(p,v,u,t,s,r,w.$1(d.h(0,"top_wrong_count")))},
VW:function VW(d,e,f,g){var _=this
_.c=d
_.d=e
_.a=f
_.b=g},
Dy:function Dy(d,e,f,g){var _=this
_.c=d
_.d=e
_.a=f
_.b=g},
tM:function tM(d,e,f,g,h,i,j,k,l){var _=this
_.a=d
_.b=e
_.c=f
_.d=g
_.e=h
_.f=i
_.r=j
_.w=k
_.y=l},
bbH:function bbH(){},
bbI:function bbI(){},
GU:function GU(d,e,f,g,h,i,j){var _=this
_.a=d
_.b=e
_.c=f
_.d=g
_.e=h
_.f=i
_.r=j},
bBn:function bBn(){},
b5X(d,e){var w=A.a([],x.s),v=D.c.T(d.x)
if(v.length!==0)w.push(v)
v=D.c.T(d.y)
if(v.length!==0)w.push(v)
v=e===1?"pregunta":"preguntas"
w.push(""+e+" "+v)
v=d.ax.length
if(v!==0)w.push(""+(v+1)+" etapas")
return D.b.ao(w," \xb7 ")}},C
J=c[1]
A=c[0]
D=c[2]
B=a.updateHolder(c[43],B)
C=c[147]
B.VY.prototype={
aCo(d){var w,v,u,t,s=A.a([],x.q)
for(w=J.a4(d),v=x.N,u=x.X;w.p();){t=B.dn_(w.gD().iQ(0,v,u))
if(t instanceof B.tM)s.push(t)}return s},
rv(d){return this.aZm(d)},
aZm(d){var w=0,v=A.p(x.H),u=this,t,s,r,q
var $async$rv=A.l(function(e,f){if(e===1)return A.m(f,v)
for(;;)switch(w){case 0:t=u.a.oj("case_suggestions")
s=x.N
r=A.a8(["id",d.a,"kind",d.b.c,"official_case_id",d.e,"title",D.c.T(d.c),"body",D.c.T(d.d),"case_content",d.f],s,x.X)
q=t.a
s=A.dx(q.b,s,s)
s.L(0,"Prefer")
w=2
return A.d(A.MV(t.Or(r,s,D.zS,q.a),A.y(t).i("zx.T")),$async$rv)
case 2:return A.n(null,v)}})
return A.o($async$rv,v)},
a4F(){var w=0,v=A.p(x.R),u,t=this,s,r,q
var $async$a4F=A.l(function(d,e){if(d===1)return A.m(e,v)
for(;;)switch(w){case 0:r=t.a
q=r.gkt().e.a
q=q==null?null:q.r
s=q==null?null:q.a
if(s==null){u=C.Kt
w=1
break}w=3
return A.d(r.oj("case_suggestions").ek(y.c).Ku("user_id",s).anm("created_at",!1),$async$a4F)
case 3:u=t.aCo(e)
w=1
break
case 1:return A.n(u,v)}})
return A.o($async$a4F,v)},
a72(d){return this.c_J(d)},
c_J(d){var w=0,v=A.p(x.H),u=this
var $async$a72=A.l(function(e,f){if(e===1)return A.m(f,v)
for(;;)switch(w){case 0:w=2
return A.d(u.a.oj("case_suggestions").aLZ().Ku("id",d),$async$a72)
case 2:return A.n(null,v)}})
return A.o($async$a72,v)},
jR(){var w=0,v=A.p(x.R),u,t=this
var $async$jR=A.l(function(d,e){if(d===1)return A.m(e,v)
for(;;)switch(w){case 0:w=3
return A.d(t.a.oj("case_suggestions").ek(y.c).anm("created_at",!1),$async$jR)
case 3:u=t.aCo(e)
w=1
break
case 1:return A.n(u,v)}})
return A.o($async$jR,v)},
a6n(d,e,f){return this.bYK(d,e,f)},
bYK(d,e,f){var w=0,v=A.p(x.H),u=this,t,s,r
var $async$a6n=A.l(function(g,h){if(g===1)return A.m(h,v)
for(;;)switch(w){case 0:s=u.a.oj("case_suggestions")
r=x.z
r=A.a8(["status",e.c,"admin_reply",D.c.T(f)],r,r)
t=x.N
t=A.dx(s.a.b,t,t)
t.L(0,"Prefer")
w=2
return A.d(A.MV(s.baI(r,t,D.YM),A.y(s).i("zx.T")).Ku("id",d),$async$a6n)
case 2:return A.n(null,v)}})
return A.o($async$a6n,v)},
WC(){var w=0,v=A.p(x.l),u,t=this,s,r,q,p,o,n,m,l
var $async$WC=A.l(function(d,e){if(d===1)return A.m(e,v)
for(;;)switch(w){case 0:w=3
return A.d(t.a.aS7("repasa_official_stats",x.j),$async$WC)
case 3:m=e
l=A.a([],x.h)
for(s=J.cQC(m,x.f),r=J.a4(s.a),s=s.$ti,q=new A.oP(r,s.i("oP<1>")),s=s.c,p=x.N,o=x.X;q.p();){n=B.dvh(s.a(r.gD()).iQ(0,p,o))
if(n instanceof B.GU)l.push(n)}u=l
w=1
break
case 1:return A.n(u,v)}})
return A.o($async$WC,v)},
$ibbG:1}
B.VW.prototype={
K(){return"SuggestionKind."+this.b}}
B.Dy.prototype={
K(){return"SuggestionStatus."+this.b}}
B.tM.prototype={
arg(d){var w,v,u,t,s,r,q=this.f
if(q==null)return null
w=A.cTd(A.a8(["id",d.$0(),"title",this.c,"specialty",q.h(0,"specialty"),"topic",q.h(0,"topic"),"content",q,"status","draft"],x.N,x.X))
if(w==null)return null
v=w.a
u=A.a([],x.O)
for(t=w.b,s=t.length,r=0;r<t.length;t.length===s||(0,A.x)(t),++r)u.push(t[r].bJ5(d.$0()))
return new A.ns(v,u,w.c,D.vB,1,null,0,0)}}
B.GU.prototype={
gbVt(){var w=this.d,v=this.e
if(!this.b||w==null||v==null||w===0)return null
return v*100/w}}
var z=a.updateTypes(["VY?(b9)"])
B.cPi.prototype={
$1(d){var w=$.kg().b
w===$&&A.b()
return new B.VY(w)},
$S:z+0}
B.cMv.prototype={
$1(d){return new B.cMu()},
$S:1717}
B.cMu.prototype={
$0(){var w=$.kg().b
w===$&&A.b()
w=w.gkt().e.a
w=w==null?null:w.r
w=w==null?null:w.a
return w},
$S:82}
B.cLL.prototype={
$1(d){return this.aUx(d)},
aUx(d){var w=0,v=A.p(x.y),u,t=2,s=[],r,q,p,o,n
var $async$$1=A.l(function(e,f){if(e===1){s.push(f)
w=t}for(;;)switch(w){case 0:p=d.U($.B3(),x.v)
o=d.U($.a_a(),x.D).$0()
if(p==null||o==null){u=!1
w=1
break}t=4
w=7
return A.d(p.a46(),$async$$1)
case 7:r=f
u=r
w=1
break
t=2
w=6
break
case 4:t=3
n=s.pop()
u=!1
w=1
break
w=6
break
case 3:w=2
break
case 6:case 1:return A.n(u,v)
case 2:return A.m(s.at(-1),v)}})
return A.o($async$$1,v)},
$S:289}
B.bbH.prototype={
$1(d){return typeof d=="string"?A.d1Q(d):null},
$S:1718}
B.bbI.prototype={
$1(d){return typeof d=="string"?d:""},
$S:99}
B.bBn.prototype={
$1(d){A.dI(d)
return d==null?null:D.e.a5(d)},
$S:1719};(function inheritance(){var w=a.inheritMany,v=a.inherit
w(A.e5,[B.cPi,B.cMv,B.cLL,B.bbH,B.bbI,B.bBn])
v(B.cMu,A.f7)
w(A.F,[B.VY,B.tM,B.GU])
w(A.tf,[B.VW,B.Dy])})()
A.fn(b.typeUniverse,JSON.parse('{"VY":{"bbG":[]}}'))
var y={c:"id, user_id, kind, official_case_id, title, body, case_content, status, admin_reply, created_at, updated_at"}
var x=(function rtii(){var w=A.N
return{Y:w("dd"),O:w("w<j0>"),q:w("w<tM>"),h:w("w<GU>"),s:w("w<h>"),R:w("B<tM>"),l:w("B<GU>"),j:w("B<@>"),f:w("D<@,@>"),N:w("h"),y:w("C"),z:w("@"),X:w("F?"),v:w("aDk?"),D:w("h?()"),H:w("~")}})();(function constants(){var w=a.makeConstList
C.Zf=new A.a7(61734,"MaterialIcons",null,!1)
C.A0=new A.a7(63054,"MaterialIcons",null,!1)
C.byN=new A.a7(983273,"MaterialIcons",null,!1)
C.Ac=new A.aH(C.byN,null,null,null,null)
C.mt=new B.Dy("sent","Enviada",0,"sent")
C.aoV=new B.Dy("reviewing","En revisi\xf3n",1,"reviewing")
C.Op=new B.Dy("accepted","Aceptada",2,"accepted")
C.cRG=new B.Dy("rejected","Rechazada",3,"rejected")
C.Kj=w([C.mt,C.aoV,C.Op,C.cRG],A.N("w<Dy>"))
C.Oo=new B.VW("improve","Mejora de un caso",0,"improve")
C.On=new B.VW("request","Pedido de un caso nuevo",1,"request")
C.DX=new B.VW("full_case","Caso completo enviado",2,"fullCase")
C.bS5=w([C.Oo,C.On,C.DX],A.N("w<VW>"))
C.Kt=w([],x.q)
C.aHJ=new A.L("Mis sugerencias",null,null,null,null,null,null,null,null,null,null)})();(function lazyInitializers(){var w=a.lazyFinal
w($,"e2k","a_d",()=>A.pt(new B.cPi(),A.N("bbG?")))
w($,"e1R","a_a",()=>A.pt(new B.cMv(),x.D))
w($,"e1h","b6A",()=>A.m2(new B.cLL(),null,!1,null,null,x.y))})()};
(a=>{a["/ob5rifT5FtV6qfx1esYd6eOZds="]=a.current})($__dart_deferred_initializers__);