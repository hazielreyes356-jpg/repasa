((a,b)=>{a[b]=a[b]||{}})(self,"$__dart_deferred_initializers__")
$__dart_deferred_initializers__.current=function(a,b,c,$){var J,A,D,B={cMe:function cMe(){},cJA:function cJA(){},cJz:function cJz(){},cIS:function cIS(){},Vr:function Vr(d){this.a=d},
dvx(d){var w,v
for(w=0;w<3;++w){v=C.bPK[w]
if(v.c===d)return v}return C.NY},
dvy(d){var w,v
for(w=0;w<4;++w){v=C.K_[w]
if(v.c===d)return v}return C.mp},
djp(d){var w,v,u,t,s,r,q,p,o,n,m=null,l="official_case_id",k=d.h(0,"id"),j=d.h(0,"title")
if(typeof k!="string"||typeof j!="string")return m
w=d.h(0,"case_content")
if(typeof w=="string")try{w=D.a4.fi(w,m)}catch(v){if(x.Y.b(A.ae(v)))w=null
else throw v}u=new B.bas()
t=new B.bat()
s=B.dvx(d.h(0,"kind"))
r=t.$1(d.h(0,"body"))
if(typeof d.h(0,l)=="string"){q=d.h(0,l)
q.toString
A.a9(q)}else q=m
p=x.f.b(w)?w.j_(0,x.N,x.X):m
o=B.dvy(d.h(0,"status"))
t=t.$1(d.h(0,"admin_reply"))
if(typeof d.h(0,"user_id")=="string"){n=d.h(0,"user_id")
n.toString
A.a9(n)}n=u.$1(d.h(0,"created_at"))
u.$1(d.h(0,"updated_at"))
return new B.tu(k,s,j,r,q,p,o,t,n)},
drC(d){var w,v,u,t,s,r,q="top_wrong_key",p=d.h(0,"official_question_id")
if(typeof p!="string")return null
w=new B.bzD()
v=J.i(d.h(0,"enough"),!0)
u=w.$1(d.h(0,"people"))
t=w.$1(d.h(0,"answers"))
s=w.$1(d.h(0,"correct"))
if(typeof d.h(0,q)=="string"){r=d.h(0,q)
r.toString
A.a9(r)}else r=null
return new B.Gx(p,v,u,t,s,r,w.$1(d.h(0,"top_wrong_count")))},
Vp:function Vp(d,e,f,g){var _=this
_.c=d
_.d=e
_.a=f
_.b=g},
Dc:function Dc(d,e,f,g){var _=this
_.c=d
_.d=e
_.a=f
_.b=g},
tu:function tu(d,e,f,g,h,i,j,k,l){var _=this
_.a=d
_.b=e
_.c=f
_.d=g
_.e=h
_.f=i
_.r=j
_.w=k
_.y=l},
bas:function bas(){},
bat:function bat(){},
Gx:function Gx(d,e,f,g,h,i,j){var _=this
_.a=d
_.b=e
_.c=f
_.d=g
_.e=h
_.f=i
_.r=j},
bzD:function bzD(){},
b4H(d,e){var w=A.a([],x.s),v=D.c.S(d.x)
if(v.length!==0)w.push(v)
v=D.c.S(d.y)
if(v.length!==0)w.push(v)
v=e===1?"pregunta":"preguntas"
w.push(""+e+" "+v)
v=d.ax.length
if(v!==0)w.push(""+(v+1)+" etapas")
return D.b.an(w," \xb7 ")}},C
J=c[1]
A=c[0]
D=c[2]
B=a.updateHolder(c[42],B)
C=c[142]
B.Vr.prototype={
aBw(d){var w,v,u,t,s=A.a([],x.q)
for(w=J.a3(d),v=x.N,u=x.X;w.p();){t=B.djp(w.gD().j_(0,v,u))
if(t instanceof B.tu)s.push(t)}return s},
rm(d){return this.aY5(d)},
aY5(d){var w=0,v=A.r(x.H),u=this,t,s,r,q
var $async$rm=A.n(function(e,f){if(e===1)return A.o(f,v)
for(;;)switch(w){case 0:t=u.a.od("case_suggestions")
s=x.N
r=A.a7(["id",d.a,"kind",d.b.c,"official_case_id",d.e,"title",D.c.S(d.c),"body",D.c.S(d.d),"case_content",d.f],s,x.X)
q=t.a
s=A.dq(q.b,s,s)
s.K(0,"Prefer")
w=2
return A.d(A.Mt(t.NY(r,s,D.zK,q.a),A.y(t).i("zc.T")),$async$rm)
case 2:return A.p(null,v)}})
return A.q($async$rm,v)},
a40(){var w=0,v=A.r(x.R),u,t=this,s,r,q
var $async$a40=A.n(function(d,e){if(d===1)return A.o(e,v)
for(;;)switch(w){case 0:r=t.a
q=r.gkn().e.a
q=q==null?null:q.r
s=q==null?null:q.a
if(s==null){u=C.K8
w=1
break}w=3
return A.d(r.od("case_suggestions").ek(y.c).K4("user_id",s).amB("created_at",!1),$async$a40)
case 3:u=t.aBw(e)
w=1
break
case 1:return A.p(u,v)}})
return A.q($async$a40,v)},
a6l(d){return this.bYJ(d)},
bYJ(d){var w=0,v=A.r(x.H),u=this
var $async$a6l=A.n(function(e,f){if(e===1)return A.o(f,v)
for(;;)switch(w){case 0:w=2
return A.d(u.a.od("case_suggestions").aKR().K4("id",d),$async$a6l)
case 2:return A.p(null,v)}})
return A.q($async$a6l,v)},
jL(){var w=0,v=A.r(x.R),u,t=this
var $async$jL=A.n(function(d,e){if(d===1)return A.o(e,v)
for(;;)switch(w){case 0:w=3
return A.d(t.a.od("case_suggestions").ek(y.c).amB("created_at",!1),$async$jL)
case 3:u=t.aBw(e)
w=1
break
case 1:return A.p(u,v)}})
return A.q($async$jL,v)},
a5H(d,e,f){return this.bWP(d,e,f)},
bWP(d,e,f){var w=0,v=A.r(x.H),u=this,t,s,r
var $async$a5H=A.n(function(g,h){if(g===1)return A.o(h,v)
for(;;)switch(w){case 0:s=u.a.od("case_suggestions")
r=x.z
r=A.a7(["status",e.c,"admin_reply",D.c.S(f)],r,r)
t=x.N
t=A.dq(s.a.b,t,t)
t.K(0,"Prefer")
w=2
return A.d(A.Mt(s.b9l(r,t,D.Ye),A.y(s).i("zc.T")).K4("id",d),$async$a5H)
case 2:return A.p(null,v)}})
return A.q($async$a5H,v)},
W1(){var w=0,v=A.r(x.l),u,t=this,s,r,q,p,o,n,m,l
var $async$W1=A.n(function(d,e){if(d===1)return A.o(e,v)
for(;;)switch(w){case 0:w=3
return A.d(t.a.aQV("repasa_official_stats",x.j),$async$W1)
case 3:m=e
l=A.a([],x.h)
for(s=J.cNv(m,x.f),r=J.a3(s.a),s=s.$ti,q=new A.oC(r,s.i("oC<1>")),s=s.c,p=x.N,o=x.X;q.p();){n=B.drC(s.a(r.gD()).j_(0,p,o))
if(n instanceof B.Gx)l.push(n)}u=l
w=1
break
case 1:return A.p(u,v)}})
return A.q($async$W1,v)},
$ibar:1}
B.Vp.prototype={
J(){return"SuggestionKind."+this.b}}
B.Dc.prototype={
J(){return"SuggestionStatus."+this.b}}
B.tu.prototype={
aqs(d){var w,v,u,t,s,r,q=this.f
if(q==null)return null
w=A.cQ7(A.a7(["id",d.$0(),"title",this.c,"specialty",q.h(0,"specialty"),"topic",q.h(0,"topic"),"content",q,"status","draft"],x.N,x.X))
if(w==null)return null
v=w.a
u=A.a([],x.O)
for(t=w.b,s=t.length,r=0;r<t.length;t.length===s||(0,A.x)(t),++r)u.push(t[r].bHd(d.$0()))
return new A.nj(v,u,w.c,D.vs,1,null,0,0)}}
B.Gx.prototype={
gbTC(){var w=this.d,v=this.e
if(!this.b||w==null||v==null||w===0)return null
return v*100/w}}
var z=a.updateTypes(["Vr?(be)"])
B.cMe.prototype={
$1(d){var w=$.k6().b
w===$&&A.b()
return new B.Vr(w)},
$S:z+0}
B.cJA.prototype={
$1(d){return new B.cJz()},
$S:1679}
B.cJz.prototype={
$0(){var w=$.k6().b
w===$&&A.b()
w=w.gkn().e.a
w=w==null?null:w.r
w=w==null?null:w.a
return w},
$S:94}
B.cIS.prototype={
$1(d){return this.aTi(d)},
aTi(d){var w=0,v=A.r(x.y),u,t=2,s=[],r,q,p,o,n
var $async$$1=A.n(function(e,f){if(e===1){s.push(f)
w=t}for(;;)switch(w){case 0:p=d.W($.AK(),x.v)
o=d.W($.Zy(),x.D).$0()
if(p==null||o==null){u=!1
w=1
break}t=4
w=7
return A.d(p.a3s(),$async$$1)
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
case 6:case 1:return A.p(u,v)
case 2:return A.o(s.at(-1),v)}})
return A.q($async$$1,v)},
$S:270}
B.bas.prototype={
$1(d){return typeof d=="string"?A.cZy(d):null},
$S:1680}
B.bat.prototype={
$1(d){return typeof d=="string"?d:""},
$S:109}
B.bzD.prototype={
$1(d){A.dB(d)
return d==null?null:D.e.a6(d)},
$S:1681};(function inheritance(){var w=a.inheritMany,v=a.inherit
w(A.e3,[B.cMe,B.cJA,B.cIS,B.bas,B.bat,B.bzD])
v(B.cJz,A.fe)
w(A.F,[B.Vr,B.tu,B.Gx])
w(A.rZ,[B.Vp,B.Dc])})()
A.fk(b.typeUniverse,JSON.parse('{"Vr":{"bar":[]}}'))
var y={c:"id, user_id, kind, official_case_id, title, body, case_content, status, admin_reply, created_at, updated_at"}
var x=(function rtii(){var w=A.N
return{Y:w("d9"),O:w("w<iW>"),q:w("w<tu>"),h:w("w<Gx>"),s:w("w<h>"),R:w("B<tu>"),l:w("B<Gx>"),j:w("B<@>"),f:w("C<@,@>"),N:w("h"),y:w("D"),z:w("@"),X:w("F?"),v:w("aCn?"),D:w("h?()"),H:w("~")}})();(function constants(){var w=a.makeConstList
C.YI=new A.a6(61734,"MaterialIcons",null,!1)
C.zT=new A.a6(63054,"MaterialIcons",null,!1)
C.bwT=new A.a6(983273,"MaterialIcons",null,!1)
C.A3=new A.aE(C.bwT,null,null,null,null)
C.mp=new B.Dc("sent","Enviada",0,"sent")
C.aon=new B.Dc("reviewing","En revisi\xf3n",1,"reviewing")
C.O_=new B.Dc("accepted","Aceptada",2,"accepted")
C.cMQ=new B.Dc("rejected","Rechazada",3,"rejected")
C.K_=w([C.mp,C.aon,C.O_,C.cMQ],A.N("w<Dc>"))
C.NZ=new B.Vp("improve","Mejora de un caso",0,"improve")
C.NY=new B.Vp("request","Pedido de un caso nuevo",1,"request")
C.DM=new B.Vp("full_case","Caso completo enviado",2,"fullCase")
C.bPK=w([C.NZ,C.NY,C.DM],A.N("w<Vp>"))
C.K8=w([],x.q)
C.aHb=new A.K("Mis sugerencias",null,null,null,null,null,null,null,null,null,null)})();(function lazyInitializers(){var w=a.lazyFinal
w($,"dZf","ZA",()=>A.qn(new B.cMe(),A.N("bar?")))
w($,"dYM","Zy",()=>A.qn(new B.cJA(),x.D))
w($,"dYc","b5l",()=>A.lV(new B.cIS(),null,!1,null,null,x.y))})()};
(a=>{a["eTWsw+tJkSiAFvZupGVsXUBl1fs="]=a.current})($__dart_deferred_initializers__);