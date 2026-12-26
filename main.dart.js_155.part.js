((a,b)=>{a[b]=a[b]||{}})(self,"$__dart_deferred_initializers__")
$__dart_deferred_initializers__.current=function(a,b,c,$){var J,A,D,B={cSM:function cSM(){},cP3:function cP3(){},Wt:function Wt(d){this.a=d},
dDz(d){var w,v
for(w=0;w<3;++w){v=C.bTU[w]
if(v.c===d)return v}return C.P2},
dDA(d){var w,v
for(w=0;w<4;++w){v=C.KQ[w]
if(v.c===d)return v}return C.mM},
drd(d){var w,v,u,t,s,r,q,p,o,n,m=null,l="official_case_id",k=d.h(0,"id"),j=d.h(0,"title")
if(typeof k!="string"||typeof j!="string")return m
w=d.h(0,"case_content")
if(typeof w=="string")try{w=D.a5.fq(w,m)}catch(v){if(x.Y.b(A.af(v)))w=null
else throw v}u=new B.bdc()
t=new B.bdd()
s=B.dDz(d.h(0,"kind"))
r=t.$1(d.h(0,"body"))
if(typeof d.h(0,l)=="string"){q=d.h(0,l)
q.toString
A.ab(q)}else q=m
p=x.f.b(w)?w.iP(0,x.N,x.X):m
o=B.dDA(d.h(0,"status"))
t=t.$1(d.h(0,"admin_reply"))
if(typeof d.h(0,"user_id")=="string"){n=d.h(0,"user_id")
n.toString
A.ab(n)}n=u.$1(d.h(0,"created_at"))
u.$1(d.h(0,"updated_at"))
return new B.tW(k,s,j,r,q,p,o,t,n)},
dzu(d){var w,v,u,t,s,r,q="top_wrong_key",p=d.h(0,"official_question_id")
if(typeof p!="string")return null
w=new B.bD5()
v=J.i(d.h(0,"enough"),!0)
u=w.$1(d.h(0,"people"))
t=w.$1(d.h(0,"answers"))
s=w.$1(d.h(0,"correct"))
if(typeof d.h(0,q)=="string"){r=d.h(0,q)
r.toString
A.ab(r)}else r=null
return new B.Hd(p,v,u,t,s,r,w.$1(d.h(0,"top_wrong_count")))},
Wr:function Wr(d,e,f,g){var _=this
_.c=d
_.d=e
_.a=f
_.b=g},
DS:function DS(d,e,f,g){var _=this
_.c=d
_.d=e
_.a=f
_.b=g},
tW:function tW(d,e,f,g,h,i,j,k,l){var _=this
_.a=d
_.b=e
_.c=f
_.d=g
_.e=h
_.f=i
_.r=j
_.w=k
_.y=l},
bdc:function bdc(){},
bdd:function bdd(){},
Hd:function Hd(d,e,f,g,h,i,j){var _=this
_.a=d
_.b=e
_.c=f
_.d=g
_.e=h
_.f=i
_.r=j},
bD5:function bD5(){},
b7q(d,e){var w=A.a([],x.s),v=D.c.T(d.x)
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
B.Wt.prototype={
aDV(d){var w,v,u,t,s=A.a([],x.q)
for(w=J.a4(d),v=x.N,u=x.X;w.p();){t=B.drd(w.gD().iP(0,v,u))
if(t instanceof B.tW)s.push(t)}return s},
rV(d){return this.b0m(d)},
b0m(d){var w=0,v=A.n(x.H),u=this,t,s,r,q
var $async$rV=A.j(function(e,f){if(e===1)return A.k(f,v)
for(;;)switch(w){case 0:t=u.a.nf("case_suggestions")
s=x.N
r=A.a6(["id",d.a,"kind",d.b.c,"official_case_id",d.e,"title",D.c.T(d.c),"body",D.c.T(d.d),"case_content",d.f],s,x.X)
q=t.a
s=A.dj(q.b,s,s)
s.L(0,"Prefer")
w=2
return A.d(A.Ni(t.P9(r,s,D.Ae,q.a),A.x(t).i("zN.T")),$async$rV)
case 2:return A.l(null,v)}})
return A.m($async$rV,v)},
a5P(){var w=0,v=A.n(x.R),u,t=this,s,r,q
var $async$a5P=A.j(function(d,e){if(d===1)return A.k(e,v)
for(;;)switch(w){case 0:r=t.a
q=r.gkL().e.a
q=q==null?null:q.r
s=q==null?null:q.a
if(s==null){u=C.L_
w=1
break}w=3
return A.d(r.nf("case_suggestions").ev(y.c).Ce("user_id",s).aoK("created_at",!1),$async$a5P)
case 3:u=t.aDV(e)
w=1
break
case 1:return A.l(u,v)}})
return A.m($async$a5P,v)},
a8a(d){return this.c3g(d)},
c3g(d){var w=0,v=A.n(x.H),u=this
var $async$a8a=A.j(function(e,f){if(e===1)return A.k(f,v)
for(;;)switch(w){case 0:w=2
return A.d(u.a.nf("case_suggestions").akN().Ce("id",d),$async$a8a)
case 2:return A.l(null,v)}})
return A.m($async$a8a,v)},
jN(){var w=0,v=A.n(x.R),u,t=this
var $async$jN=A.j(function(d,e){if(d===1)return A.k(e,v)
for(;;)switch(w){case 0:w=3
return A.d(t.a.nf("case_suggestions").ev(y.c).aoK("created_at",!1),$async$jN)
case 3:u=t.aDV(e)
w=1
break
case 1:return A.l(u,v)}})
return A.m($async$jN,v)},
a7w(d,e,f){return this.c1g(d,e,f)},
c1g(d,e,f){var w=0,v=A.n(x.H),u=this,t,s,r
var $async$a7w=A.j(function(g,h){if(g===1)return A.k(h,v)
for(;;)switch(w){case 0:s=u.a.nf("case_suggestions")
r=x.z
r=A.a6(["status",e.c,"admin_reply",D.c.T(f)],r,r)
t=x.N
t=A.dj(s.a.b,t,t)
t.L(0,"Prefer")
w=2
return A.d(A.Ni(s.bcY(r,t,D.ZG),A.x(s).i("zN.T")).Ce("id",d),$async$a7w)
case 2:return A.l(null,v)}})
return A.m($async$a7w,v)},
XC(){var w=0,v=A.n(x.l),u,t=this,s,r,q,p,o,n,m,l
var $async$XC=A.j(function(d,e){if(d===1)return A.k(e,v)
for(;;)switch(w){case 0:w=3
return A.d(t.a.aTZ("repasa_official_stats",x.j),$async$XC)
case 3:m=e
l=A.a([],x.h)
for(s=J.cU5(m,x.f),r=J.a4(s.a),s=s.$ti,q=new A.p0(r,s.i("p0<1>")),s=s.c,p=x.N,o=x.X;q.p();){n=B.dzu(s.a(r.gD()).iP(0,p,o))
if(n instanceof B.Hd)l.push(n)}u=l
w=1
break
case 1:return A.l(u,v)}})
return A.m($async$XC,v)},
$ibdb:1}
B.Wr.prototype={
K(){return"SuggestionKind."+this.b}}
B.DS.prototype={
K(){return"SuggestionStatus."+this.b}}
B.tW.prototype={
asH(d){var w,v,u,t,s,r,q=this.f
if(q==null)return null
w=A.cWH(A.a6(["id",d.$0(),"title",this.c,"specialty",q.h(0,"specialty"),"topic",q.h(0,"topic"),"content",q,"status","draft"],x.N,x.X))
if(w==null)return null
v=w.a
u=A.a([],x.O)
for(t=w.b,s=t.length,r=0;r<t.length;t.length===s||(0,A.y)(t),++r)u.push(t[r].bMo(d.$0()))
return new A.nA(v,u,w.c,D.w0,1,null,0,0)}}
B.Hd.prototype={
gbYY(){var w=this.d,v=this.e
if(!this.b||w==null||v==null||w===0)return null
return v*100/w}}
var z=a.updateTypes(["Wt?(b5)"])
B.cSM.prototype={
$1(d){var w=$.jU().b
w===$&&A.b()
return new B.Wt(w)},
$S:z+0}
B.cP3.prototype={
$1(d){return this.aWt(d)},
aWt(d){var w=0,v=A.n(x.y),u,t=2,s=[],r,q,p,o,n
var $async$$1=A.j(function(e,f){if(e===1){s.push(f)
w=t}for(;;)switch(w){case 0:p=d.U($.Bm(),x.v)
o=d.U($.JV(),x.D).$0()
if(p==null||o==null){u=!1
w=1
break}t=4
w=7
return A.d(p.a5g(),$async$$1)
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
case 6:case 1:return A.l(u,v)
case 2:return A.k(s.at(-1),v)}})
return A.m($async$$1,v)},
$S:277}
B.bdc.prototype={
$1(d){return typeof d=="string"?A.d5B(d):null},
$S:1746}
B.bdd.prototype={
$1(d){return typeof d=="string"?d:""},
$S:100}
B.bD5.prototype={
$1(d){A.dL(d)
return d==null?null:D.e.a7(d)},
$S:1747};(function inheritance(){var w=a.inheritMany
w(A.ec,[B.cSM,B.cP3,B.bdc,B.bdd,B.bD5])
w(A.F,[B.Wt,B.tW,B.Hd])
w(A.tr,[B.Wr,B.DS])})()
A.ft(b.typeUniverse,JSON.parse('{"Wt":{"bdb":[]}}'))
var y={c:"id, user_id, kind, official_case_id, title, body, case_content, status, admin_reply, created_at, updated_at"}
var x=(function rtii(){var w=A.N
return{Y:w("dg"),O:w("w<j6>"),q:w("w<tW>"),h:w("w<Hd>"),s:w("w<h>"),R:w("B<tW>"),l:w("B<Hd>"),j:w("B<@>"),f:w("D<@,@>"),N:w("h"),y:w("C"),z:w("@"),X:w("F?"),v:w("aEC?"),D:w("h?()"),H:w("~")}})();(function constants(){var w=a.makeConstList
C.a_9=new A.a5(61734,"MaterialIcons",null,!1)
C.An=new A.a5(63054,"MaterialIcons",null,!1)
C.bAp=new A.a5(983273,"MaterialIcons",null,!1)
C.AA=new A.aG(C.bAp,null,null,null,null)
C.mM=new B.DS("sent","Enviada",0,"sent")
C.aq6=new B.DS("reviewing","En revisi\xf3n",1,"reviewing")
C.P4=new B.DS("accepted","Aceptada",2,"accepted")
C.cTT=new B.DS("rejected","Rechazada",3,"rejected")
C.KQ=w([C.mM,C.aq6,C.P4,C.cTT],A.N("w<DS>"))
C.P3=new B.Wr("improve","Mejora de un caso",0,"improve")
C.P2=new B.Wr("request","Pedido de un caso nuevo",1,"request")
C.Ep=new B.Wr("full_case","Caso completo enviado",2,"fullCase")
C.bTU=w([C.P3,C.P2,C.Ep],A.N("w<Wr>"))
C.L_=w([],x.q)
C.aIV=new A.M("Mis sugerencias",null,null,null,null,null,null,null,null,null,null)})();(function lazyInitializers(){var w=a.lazyFinal
w($,"e7k","a_R",()=>A.mg(new B.cSM(),A.N("bdb?")))
w($,"e6a","b84",()=>A.lv(new B.cP3(),null,!1,null,null,x.y))})()};
(a=>{a["EcIW1at8LWt0zV0m4D5442hapLo="]=a.current})($__dart_deferred_initializers__);