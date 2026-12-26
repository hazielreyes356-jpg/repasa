((a,b)=>{a[b]=a[b]||{}})(self,"$__dart_deferred_initializers__")
$__dart_deferred_initializers__.current=function(a,b,c,$){var J,A,D,B={cQs:function cQs(){},cNz:function cNz(){},cNy:function cNy(){},cMP:function cMP(){},Wc:function Wc(d){this.a=d},
dB9(d){var w,v
for(w=0;w<3;++w){v=C.bSF[w]
if(v.c===d)return v}return C.OC},
dBa(d){var w,v
for(w=0;w<4;++w){v=C.Kr[w]
if(v.c===d)return v}return C.mv},
doO(d){var w,v,u,t,s,r,q,p,o,n,m=null,l="official_case_id",k=d.h(0,"id"),j=d.h(0,"title")
if(typeof k!="string"||typeof j!="string")return m
w=d.h(0,"case_content")
if(typeof w=="string")try{w=D.a4.ff(w,m)}catch(v){if(x.Y.b(A.af(v)))w=null
else throw v}u=new B.bcc()
t=new B.bcd()
s=B.dB9(d.h(0,"kind"))
r=t.$1(d.h(0,"body"))
if(typeof d.h(0,l)=="string"){q=d.h(0,l)
q.toString
A.aa(q)}else q=m
p=x.f.b(w)?w.iR(0,x.N,x.X):m
o=B.dBa(d.h(0,"status"))
t=t.$1(d.h(0,"admin_reply"))
if(typeof d.h(0,"user_id")=="string"){n=d.h(0,"user_id")
n.toString
A.aa(n)}n=u.$1(d.h(0,"created_at"))
u.$1(d.h(0,"updated_at"))
return new B.tQ(k,s,j,r,q,p,o,t,n)},
dx5(d){var w,v,u,t,s,r,q="top_wrong_key",p=d.h(0,"official_question_id")
if(typeof p!="string")return null
w=new B.bC1()
v=J.i(d.h(0,"enough"),!0)
u=w.$1(d.h(0,"people"))
t=w.$1(d.h(0,"answers"))
s=w.$1(d.h(0,"correct"))
if(typeof d.h(0,q)=="string"){r=d.h(0,q)
r.toString
A.aa(r)}else r=null
return new B.H4(p,v,u,t,s,r,w.$1(d.h(0,"top_wrong_count")))},
Wa:function Wa(d,e,f,g){var _=this
_.c=d
_.d=e
_.a=f
_.b=g},
DH:function DH(d,e,f,g){var _=this
_.c=d
_.d=e
_.a=f
_.b=g},
tQ:function tQ(d,e,f,g,h,i,j,k,l){var _=this
_.a=d
_.b=e
_.c=f
_.d=g
_.e=h
_.f=i
_.r=j
_.w=k
_.y=l},
bcc:function bcc(){},
bcd:function bcd(){},
H4:function H4(d,e,f,g,h,i,j){var _=this
_.a=d
_.b=e
_.c=f
_.d=g
_.e=h
_.f=i
_.r=j},
bC1:function bC1(){},
b6p(d,e){var w=A.a([],x.s),v=D.c.T(d.x)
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
B.Wc.prototype={
aCK(d){var w,v,u,t,s=A.a([],x.q)
for(w=J.a4(d),v=x.N,u=x.X;w.p();){t=B.doO(w.gC().iR(0,v,u))
if(t instanceof B.tQ)s.push(t)}return s},
rz(d){return this.aZR(d)},
aZR(d){var w=0,v=A.o(x.H),u=this,t,s,r,q
var $async$rz=A.k(function(e,f){if(e===1)return A.l(f,v)
for(;;)switch(w){case 0:t=u.a.ol("case_suggestions")
s=x.N
r=A.a6(["id",d.a,"kind",d.b.c,"official_case_id",d.e,"title",D.c.T(d.c),"body",D.c.T(d.d),"case_content",d.f],s,x.X)
q=t.a
s=A.dt(q.b,s,s)
s.L(0,"Prefer")
w=2
return A.d(A.N5(t.Oy(r,s,D.zW,q.a),A.y(t).i("zD.T")),$async$rz)
case 2:return A.m(null,v)}})
return A.n($async$rz,v)},
a4R(){var w=0,v=A.o(x.R),u,t=this,s,r,q
var $async$a4R=A.k(function(d,e){if(d===1)return A.l(e,v)
for(;;)switch(w){case 0:r=t.a
q=r.gkt().e.a
q=q==null?null:q.r
s=q==null?null:q.a
if(s==null){u=C.KB
w=1
break}w=3
return A.d(r.ol("case_suggestions").el(y.c).KC("user_id",s).anD("created_at",!1),$async$a4R)
case 3:u=t.aCK(e)
w=1
break
case 1:return A.m(u,v)}})
return A.n($async$a4R,v)},
a7e(d){return this.c0A(d)},
c0A(d){var w=0,v=A.o(x.H),u=this
var $async$a7e=A.k(function(e,f){if(e===1)return A.l(f,v)
for(;;)switch(w){case 0:w=2
return A.d(u.a.ol("case_suggestions").aMp().KC("id",d),$async$a7e)
case 2:return A.m(null,v)}})
return A.n($async$a7e,v)},
jS(){var w=0,v=A.o(x.R),u,t=this
var $async$jS=A.k(function(d,e){if(d===1)return A.l(e,v)
for(;;)switch(w){case 0:w=3
return A.d(t.a.ol("case_suggestions").el(y.c).anD("created_at",!1),$async$jS)
case 3:u=t.aCK(e)
w=1
break
case 1:return A.m(u,v)}})
return A.n($async$jS,v)},
a6z(d,e,f){return this.bZB(d,e,f)},
bZB(d,e,f){var w=0,v=A.o(x.H),u=this,t,s,r
var $async$a6z=A.k(function(g,h){if(g===1)return A.l(h,v)
for(;;)switch(w){case 0:s=u.a.ol("case_suggestions")
r=x.z
r=A.a6(["status",e.c,"admin_reply",D.c.T(f)],r,r)
t=x.N
t=A.dt(s.a.b,t,t)
t.L(0,"Prefer")
w=2
return A.d(A.N5(s.bbh(r,t,D.Z5),A.y(s).i("zD.T")).KC("id",d),$async$a6z)
case 2:return A.m(null,v)}})
return A.n($async$a6z,v)},
WK(){var w=0,v=A.o(x.l),u,t=this,s,r,q,p,o,n,m,l
var $async$WK=A.k(function(d,e){if(d===1)return A.l(e,v)
for(;;)switch(w){case 0:w=3
return A.d(t.a.aSx("repasa_official_stats",x.j),$async$WK)
case 3:m=e
l=A.a([],x.h)
for(s=J.cRN(m,x.f),r=J.a4(s.a),s=s.$ti,q=new A.oR(r,s.i("oR<1>")),s=s.c,p=x.N,o=x.X;q.p();){n=B.dx5(s.a(r.gC()).iR(0,p,o))
if(n instanceof B.H4)l.push(n)}u=l
w=1
break
case 1:return A.m(u,v)}})
return A.n($async$WK,v)},
$ibcb:1}
B.Wa.prototype={
K(){return"SuggestionKind."+this.b}}
B.DH.prototype={
K(){return"SuggestionStatus."+this.b}}
B.tQ.prototype={
arA(d){var w,v,u,t,s,r,q=this.f
if(q==null)return null
w=A.cUn(A.a6(["id",d.$0(),"title",this.c,"specialty",q.h(0,"specialty"),"topic",q.h(0,"topic"),"content",q,"status","draft"],x.N,x.X))
if(w==null)return null
v=w.a
u=A.a([],x.O)
for(t=w.b,s=t.length,r=0;r<t.length;t.length===s||(0,A.x)(t),++r)u.push(t[r].bJT(d.$0()))
return new A.nu(v,u,w.c,D.vC,1,null,0,0)}}
B.H4.prototype={
gbWj(){var w=this.d,v=this.e
if(!this.b||w==null||v==null||w===0)return null
return v*100/w}}
var z=a.updateTypes(["Wc?(b7)"])
B.cQs.prototype={
$1(d){var w=$.kg().b
w===$&&A.b()
return new B.Wc(w)},
$S:z+0}
B.cNz.prototype={
$1(d){return new B.cNy()},
$S:1730}
B.cNy.prototype={
$0(){var w=$.kg().b
w===$&&A.b()
w=w.gkt().e.a
w=w==null?null:w.r
w=w==null?null:w.a
return w},
$S:86}
B.cMP.prototype={
$1(d){return this.aUZ(d)},
aUZ(d){var w=0,v=A.o(x.y),u,t=2,s=[],r,q,p,o,n
var $async$$1=A.k(function(e,f){if(e===1){s.push(f)
w=t}for(;;)switch(w){case 0:p=d.U($.B9(),x.v)
o=d.U($.a_s(),x.D).$0()
if(p==null||o==null){u=!1
w=1
break}t=4
w=7
return A.d(p.a4i(),$async$$1)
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
case 6:case 1:return A.m(u,v)
case 2:return A.l(s.at(-1),v)}})
return A.n($async$$1,v)},
$S:277}
B.bcc.prototype={
$1(d){return typeof d=="string"?A.d3c(d):null},
$S:1731}
B.bcd.prototype={
$1(d){return typeof d=="string"?d:""},
$S:99}
B.bC1.prototype={
$1(d){A.dK(d)
return d==null?null:D.e.a5(d)},
$S:1732};(function inheritance(){var w=a.inheritMany,v=a.inherit
w(A.e6,[B.cQs,B.cNz,B.cMP,B.bcc,B.bcd,B.bC1])
v(B.cNy,A.f9)
w(A.F,[B.Wc,B.tQ,B.H4])
w(A.tk,[B.Wa,B.DH])})()
A.fp(b.typeUniverse,JSON.parse('{"Wc":{"bcb":[]}}'))
var y={c:"id, user_id, kind, official_case_id, title, body, case_content, status, admin_reply, created_at, updated_at"}
var x=(function rtii(){var w=A.M
return{Y:w("de"),O:w("w<j2>"),q:w("w<tQ>"),h:w("w<H4>"),s:w("w<f>"),R:w("B<tQ>"),l:w("B<H4>"),j:w("B<@>"),f:w("D<@,@>"),N:w("f"),y:w("C"),z:w("@"),X:w("F?"),v:w("aDK?"),D:w("f?()"),H:w("~")}})();(function constants(){var w=a.makeConstList
C.Zz=new A.a5(61734,"MaterialIcons",null,!1)
C.A4=new A.a5(63054,"MaterialIcons",null,!1)
C.bzh=new A.a5(983273,"MaterialIcons",null,!1)
C.Ah=new A.aG(C.bzh,null,null,null,null)
C.mv=new B.DH("sent","Enviada",0,"sent")
C.apn=new B.DH("reviewing","En revisi\xf3n",1,"reviewing")
C.OE=new B.DH("accepted","Aceptada",2,"accepted")
C.cSx=new B.DH("rejected","Rechazada",3,"rejected")
C.Kr=w([C.mv,C.apn,C.OE,C.cSx],A.M("w<DH>"))
C.OD=new B.Wa("improve","Mejora de un caso",0,"improve")
C.OC=new B.Wa("request","Pedido de un caso nuevo",1,"request")
C.E5=new B.Wa("full_case","Caso completo enviado",2,"fullCase")
C.bSF=w([C.OD,C.OC,C.E5],A.M("w<Wa>"))
C.KB=w([],x.q)
C.aIb=new A.L("Mis sugerencias",null,null,null,null,null,null,null,null,null,null)})();(function lazyInitializers(){var w=a.lazyFinal
w($,"e4N","a_v",()=>A.oy(new B.cQs(),A.M("bcb?")))
w($,"e4g","a_s",()=>A.oy(new B.cNz(),x.D))
w($,"e3H","b72",()=>A.ls(new B.cMP(),null,!1,null,null,x.y))})()};
(a=>{a["1pJ/+3cxaBRGTna4BJ5LusfNCTw="]=a.current})($__dart_deferred_initializers__);