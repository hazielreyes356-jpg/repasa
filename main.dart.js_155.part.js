((a,b)=>{a[b]=a[b]||{}})(self,"$__dart_deferred_initializers__")
$__dart_deferred_initializers__.current=function(a,b,c,$){var J,A,D,B={cPl:function cPl(){},cMx:function cMx(){},cMw:function cMw(){},cLN:function cLN(){},W0:function W0(d){this.a=d},
dzq(d){var w,v
for(w=0;w<3;++w){v=C.bS5[w]
if(v.c===d)return v}return C.On},
dzr(d){var w,v
for(w=0;w<4;++w){v=C.Kk[w]
if(v.c===d)return v}return C.mt},
dnb(d){var w,v,u,t,s,r,q,p,o,n,m=null,l="official_case_id",k=d.h(0,"id"),j=d.h(0,"title")
if(typeof k!="string"||typeof j!="string")return m
w=d.h(0,"case_content")
if(typeof w=="string")try{w=D.a4.fe(w,m)}catch(v){if(x.Y.b(A.af(v)))w=null
else throw v}u=new B.bbK()
t=new B.bbL()
s=B.dzq(d.h(0,"kind"))
r=t.$1(d.h(0,"body"))
if(typeof d.h(0,l)=="string"){q=d.h(0,l)
q.toString
A.aa(q)}else q=m
p=x.f.b(w)?w.iQ(0,x.N,x.X):m
o=B.dzr(d.h(0,"status"))
t=t.$1(d.h(0,"admin_reply"))
if(typeof d.h(0,"user_id")=="string"){n=d.h(0,"user_id")
n.toString
A.aa(n)}n=u.$1(d.h(0,"created_at"))
u.$1(d.h(0,"updated_at"))
return new B.tN(k,s,j,r,q,p,o,t,n)},
dvt(d){var w,v,u,t,s,r,q="top_wrong_key",p=d.h(0,"official_question_id")
if(typeof p!="string")return null
w=new B.bBp()
v=J.i(d.h(0,"enough"),!0)
u=w.$1(d.h(0,"people"))
t=w.$1(d.h(0,"answers"))
s=w.$1(d.h(0,"correct"))
if(typeof d.h(0,q)=="string"){r=d.h(0,q)
r.toString
A.aa(r)}else r=null
return new B.GW(p,v,u,t,s,r,w.$1(d.h(0,"top_wrong_count")))},
VZ:function VZ(d,e,f,g){var _=this
_.c=d
_.d=e
_.a=f
_.b=g},
Dz:function Dz(d,e,f,g){var _=this
_.c=d
_.d=e
_.a=f
_.b=g},
tN:function tN(d,e,f,g,h,i,j,k,l){var _=this
_.a=d
_.b=e
_.c=f
_.d=g
_.e=h
_.f=i
_.r=j
_.w=k
_.y=l},
bbK:function bbK(){},
bbL:function bbL(){},
GW:function GW(d,e,f,g,h,i,j){var _=this
_.a=d
_.b=e
_.c=f
_.d=g
_.e=h
_.f=i
_.r=j},
bBp:function bBp(){},
b6_(d,e){var w=A.a([],x.s),v=D.c.T(d.x)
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
B.W0.prototype={
aCp(d){var w,v,u,t,s=A.a([],x.q)
for(w=J.a4(d),v=x.N,u=x.X;w.p();){t=B.dnb(w.gD().iQ(0,v,u))
if(t instanceof B.tN)s.push(t)}return s},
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
return A.d(A.MW(t.Or(r,s,D.zS,q.a),A.y(t).i("zx.T")),$async$rv)
case 2:return A.n(null,v)}})
return A.o($async$rv,v)},
a4G(){var w=0,v=A.p(x.R),u,t=this,s,r,q
var $async$a4G=A.l(function(d,e){if(d===1)return A.m(e,v)
for(;;)switch(w){case 0:r=t.a
q=r.gkt().e.a
q=q==null?null:q.r
s=q==null?null:q.a
if(s==null){u=C.Ku
w=1
break}w=3
return A.d(r.oj("case_suggestions").el(y.c).Kv("user_id",s).ann("created_at",!1),$async$a4G)
case 3:u=t.aCp(e)
w=1
break
case 1:return A.n(u,v)}})
return A.o($async$a4G,v)},
a73(d){return this.c_M(d)},
c_M(d){var w=0,v=A.p(x.H),u=this
var $async$a73=A.l(function(e,f){if(e===1)return A.m(f,v)
for(;;)switch(w){case 0:w=2
return A.d(u.a.oj("case_suggestions").aLZ().Kv("id",d),$async$a73)
case 2:return A.n(null,v)}})
return A.o($async$a73,v)},
jR(){var w=0,v=A.p(x.R),u,t=this
var $async$jR=A.l(function(d,e){if(d===1)return A.m(e,v)
for(;;)switch(w){case 0:w=3
return A.d(t.a.oj("case_suggestions").el(y.c).ann("created_at",!1),$async$jR)
case 3:u=t.aCp(e)
w=1
break
case 1:return A.n(u,v)}})
return A.o($async$jR,v)},
a6o(d,e,f){return this.bYN(d,e,f)},
bYN(d,e,f){var w=0,v=A.p(x.H),u=this,t,s,r
var $async$a6o=A.l(function(g,h){if(g===1)return A.m(h,v)
for(;;)switch(w){case 0:s=u.a.oj("case_suggestions")
r=x.z
r=A.a8(["status",e.c,"admin_reply",D.c.T(f)],r,r)
t=x.N
t=A.dx(s.a.b,t,t)
t.L(0,"Prefer")
w=2
return A.d(A.MW(s.baI(r,t,D.YN),A.y(s).i("zx.T")).Kv("id",d),$async$a6o)
case 2:return A.n(null,v)}})
return A.o($async$a6o,v)},
WC(){var w=0,v=A.p(x.l),u,t=this,s,r,q,p,o,n,m,l
var $async$WC=A.l(function(d,e){if(d===1)return A.m(e,v)
for(;;)switch(w){case 0:w=3
return A.d(t.a.aS7("repasa_official_stats",x.j),$async$WC)
case 3:m=e
l=A.a([],x.h)
for(s=J.cQF(m,x.f),r=J.a4(s.a),s=s.$ti,q=new A.oP(r,s.i("oP<1>")),s=s.c,p=x.N,o=x.X;q.p();){n=B.dvt(s.a(r.gD()).iQ(0,p,o))
if(n instanceof B.GW)l.push(n)}u=l
w=1
break
case 1:return A.n(u,v)}})
return A.o($async$WC,v)},
$ibbJ:1}
B.VZ.prototype={
K(){return"SuggestionKind."+this.b}}
B.Dz.prototype={
K(){return"SuggestionStatus."+this.b}}
B.tN.prototype={
arh(d){var w,v,u,t,s,r,q=this.f
if(q==null)return null
w=A.cTg(A.a8(["id",d.$0(),"title",this.c,"specialty",q.h(0,"specialty"),"topic",q.h(0,"topic"),"content",q,"status","draft"],x.N,x.X))
if(w==null)return null
v=w.a
u=A.a([],x.O)
for(t=w.b,s=t.length,r=0;r<t.length;t.length===s||(0,A.x)(t),++r)u.push(t[r].bJ7(d.$0()))
return new A.ns(v,u,w.c,D.vB,1,null,0,0)}}
B.GW.prototype={
gbVw(){var w=this.d,v=this.e
if(!this.b||w==null||v==null||w===0)return null
return v*100/w}}
var z=a.updateTypes(["W0?(b9)"])
B.cPl.prototype={
$1(d){var w=$.kg().b
w===$&&A.b()
return new B.W0(w)},
$S:z+0}
B.cMx.prototype={
$1(d){return new B.cMw()},
$S:1720}
B.cMw.prototype={
$0(){var w=$.kg().b
w===$&&A.b()
w=w.gkt().e.a
w=w==null?null:w.r
w=w==null?null:w.a
return w},
$S:85}
B.cLN.prototype={
$1(d){return this.aUx(d)},
aUx(d){var w=0,v=A.p(x.y),u,t=2,s=[],r,q,p,o,n
var $async$$1=A.l(function(e,f){if(e===1){s.push(f)
w=t}for(;;)switch(w){case 0:p=d.U($.B3(),x.v)
o=d.U($.a_d(),x.D).$0()
if(p==null||o==null){u=!1
w=1
break}t=4
w=7
return A.d(p.a47(),$async$$1)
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
$S:238}
B.bbK.prototype={
$1(d){return typeof d=="string"?A.d1T(d):null},
$S:1721}
B.bbL.prototype={
$1(d){return typeof d=="string"?d:""},
$S:104}
B.bBp.prototype={
$1(d){A.dI(d)
return d==null?null:D.e.a5(d)},
$S:1722};(function inheritance(){var w=a.inheritMany,v=a.inherit
w(A.e6,[B.cPl,B.cMx,B.cLN,B.bbK,B.bbL,B.bBp])
v(B.cMw,A.f7)
w(A.F,[B.W0,B.tN,B.GW])
w(A.tg,[B.VZ,B.Dz])})()
A.fn(b.typeUniverse,JSON.parse('{"W0":{"bbJ":[]}}'))
var y={c:"id, user_id, kind, official_case_id, title, body, case_content, status, admin_reply, created_at, updated_at"}
var x=(function rtii(){var w=A.N
return{Y:w("dd"),O:w("w<j1>"),q:w("w<tN>"),h:w("w<GW>"),s:w("w<h>"),R:w("B<tN>"),l:w("B<GW>"),j:w("B<@>"),f:w("D<@,@>"),N:w("h"),y:w("C"),z:w("@"),X:w("F?"),v:w("aDo?"),D:w("h?()"),H:w("~")}})();(function constants(){var w=a.makeConstList
C.Zg=new A.a7(61734,"MaterialIcons",null,!1)
C.A0=new A.a7(63054,"MaterialIcons",null,!1)
C.byN=new A.a7(983273,"MaterialIcons",null,!1)
C.Ac=new A.aH(C.byN,null,null,null,null)
C.mt=new B.Dz("sent","Enviada",0,"sent")
C.aoW=new B.Dz("reviewing","En revisi\xf3n",1,"reviewing")
C.Op=new B.Dz("accepted","Aceptada",2,"accepted")
C.cRG=new B.Dz("rejected","Rechazada",3,"rejected")
C.Kk=w([C.mt,C.aoW,C.Op,C.cRG],A.N("w<Dz>"))
C.Oo=new B.VZ("improve","Mejora de un caso",0,"improve")
C.On=new B.VZ("request","Pedido de un caso nuevo",1,"request")
C.DY=new B.VZ("full_case","Caso completo enviado",2,"fullCase")
C.bS5=w([C.Oo,C.On,C.DY],A.N("w<VZ>"))
C.Ku=w([],x.q)
C.aHK=new A.L("Mis sugerencias",null,null,null,null,null,null,null,null,null,null)})();(function lazyInitializers(){var w=a.lazyFinal
w($,"e2D","a_g",()=>A.pt(new B.cPl(),A.N("bbJ?")))
w($,"e29","a_d",()=>A.pt(new B.cMx(),x.D))
w($,"e1A","b6D",()=>A.m3(new B.cLN(),null,!1,null,null,x.y))})()};
(a=>{a["Br4BCanh0YB16SmlEBEVkMCYVXo="]=a.current})($__dart_deferred_initializers__);