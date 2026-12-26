((a,b)=>{a[b]=a[b]||{}})(self,"$__dart_deferred_initializers__")
$__dart_deferred_initializers__.current=function(a,b,c,$){var J,A,D,B={cTh:function cTh(){},cPy:function cPy(){},Wx:function Wx(d){this.a=d},
dE4(d){var w,v
for(w=0;w<3;++w){v=C.bU7[w]
if(v.c===d)return v}return C.P5},
dE5(d){var w,v
for(w=0;w<4;++w){v=C.KW[w]
if(v.c===d)return v}return C.mP},
drJ(d){var w,v,u,t,s,r,q,p,o,n,m=null,l="official_case_id",k=d.h(0,"id"),j=d.h(0,"title")
if(typeof k!="string"||typeof j!="string")return m
w=d.h(0,"case_content")
if(typeof w=="string")try{w=D.a5.fq(w,m)}catch(v){if(x.Y.b(A.af(v)))w=null
else throw v}u=new B.bdh()
t=new B.bdi()
s=B.dE4(d.h(0,"kind"))
r=t.$1(d.h(0,"body"))
if(typeof d.h(0,l)=="string"){q=d.h(0,l)
q.toString
A.ab(q)}else q=m
p=x.f.b(w)?w.iQ(0,x.N,x.X):m
o=B.dE5(d.h(0,"status"))
t=t.$1(d.h(0,"admin_reply"))
if(typeof d.h(0,"user_id")=="string"){n=d.h(0,"user_id")
n.toString
A.ab(n)}n=u.$1(d.h(0,"created_at"))
u.$1(d.h(0,"updated_at"))
return new B.tZ(k,s,j,r,q,p,o,t,n)},
dA_(d){var w,v,u,t,s,r,q="top_wrong_key",p=d.h(0,"official_question_id")
if(typeof p!="string")return null
w=new B.bD9()
v=J.i(d.h(0,"enough"),!0)
u=w.$1(d.h(0,"people"))
t=w.$1(d.h(0,"answers"))
s=w.$1(d.h(0,"correct"))
if(typeof d.h(0,q)=="string"){r=d.h(0,q)
r.toString
A.ab(r)}else r=null
return new B.Hh(p,v,u,t,s,r,w.$1(d.h(0,"top_wrong_count")))},
Wv:function Wv(d,e,f,g){var _=this
_.c=d
_.d=e
_.a=f
_.b=g},
DT:function DT(d,e,f,g){var _=this
_.c=d
_.d=e
_.a=f
_.b=g},
tZ:function tZ(d,e,f,g,h,i,j,k,l){var _=this
_.a=d
_.b=e
_.c=f
_.d=g
_.e=h
_.f=i
_.r=j
_.w=k
_.y=l},
bdh:function bdh(){},
bdi:function bdi(){},
Hh:function Hh(d,e,f,g,h,i,j){var _=this
_.a=d
_.b=e
_.c=f
_.d=g
_.e=h
_.f=i
_.r=j},
bD9:function bD9(){},
b7v(d,e){var w=A.a([],x.s),v=D.c.T(d.x)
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
C=c[145]
B.Wx.prototype={
aE8(d){var w,v,u,t,s=A.a([],x.q)
for(w=J.a4(d),v=x.N,u=x.X;w.p();){t=B.drJ(w.gD().iQ(0,v,u))
if(t instanceof B.tZ)s.push(t)}return s},
rV(d){return this.b0D(d)},
b0D(d){var w=0,v=A.n(x.H),u=this,t,s,r,q
var $async$rV=A.j(function(e,f){if(e===1)return A.k(f,v)
for(;;)switch(w){case 0:t=u.a.ng("case_suggestions")
s=x.N
r=A.a6(["id",d.a,"kind",d.b.c,"official_case_id",d.e,"title",D.c.T(d.c),"body",D.c.T(d.d),"case_content",d.f],s,x.X)
q=t.a
s=A.dk(q.b,s,s)
s.L(0,"Prefer")
w=2
return A.d(A.Nl(t.Pf(r,s,D.Aj,q.a),A.x(t).i("zO.T")),$async$rV)
case 2:return A.l(null,v)}})
return A.m($async$rV,v)},
a5Z(){var w=0,v=A.n(x.R),u,t=this,s,r,q
var $async$a5Z=A.j(function(d,e){if(d===1)return A.k(e,v)
for(;;)switch(w){case 0:r=t.a
q=r.gkM().e.a
q=q==null?null:q.r
s=q==null?null:q.a
if(s==null){u=C.L5
w=1
break}w=3
return A.d(r.ng("case_suggestions").ev(y.c).Cg("user_id",s).aoX("created_at",!1),$async$a5Z)
case 3:u=t.aE8(e)
w=1
break
case 1:return A.l(u,v)}})
return A.m($async$a5Z,v)},
a8k(d){return this.c3X(d)},
c3X(d){var w=0,v=A.n(x.H),u=this
var $async$a8k=A.j(function(e,f){if(e===1)return A.k(f,v)
for(;;)switch(w){case 0:w=2
return A.d(u.a.ng("case_suggestions").al_().Cg("id",d),$async$a8k)
case 2:return A.l(null,v)}})
return A.m($async$a8k,v)},
jN(){var w=0,v=A.n(x.R),u,t=this
var $async$jN=A.j(function(d,e){if(d===1)return A.k(e,v)
for(;;)switch(w){case 0:w=3
return A.d(t.a.ng("case_suggestions").ev(y.c).aoX("created_at",!1),$async$jN)
case 3:u=t.aE8(e)
w=1
break
case 1:return A.l(u,v)}})
return A.m($async$jN,v)},
a7G(d,e,f){return this.c1X(d,e,f)},
c1X(d,e,f){var w=0,v=A.n(x.H),u=this,t,s,r
var $async$a7G=A.j(function(g,h){if(g===1)return A.k(h,v)
for(;;)switch(w){case 0:s=u.a.ng("case_suggestions")
r=x.z
r=A.a6(["status",e.c,"admin_reply",D.c.T(f)],r,r)
t=x.N
t=A.dk(s.a.b,t,t)
t.L(0,"Prefer")
w=2
return A.d(A.Nl(s.bdi(r,t,D.ZL),A.x(s).i("zO.T")).Cg("id",d),$async$a7G)
case 2:return A.l(null,v)}})
return A.m($async$a7G,v)},
XK(){var w=0,v=A.n(x.l),u,t=this,s,r,q,p,o,n,m,l
var $async$XK=A.j(function(d,e){if(d===1)return A.k(e,v)
for(;;)switch(w){case 0:w=3
return A.d(t.a.aUf("repasa_official_stats",x.j),$async$XK)
case 3:m=e
l=A.a([],x.h)
for(s=J.cUC(m,x.f),r=J.a4(s.a),s=s.$ti,q=new A.p0(r,s.i("p0<1>")),s=s.c,p=x.N,o=x.X;q.p();){n=B.dA_(s.a(r.gD()).iQ(0,p,o))
if(n instanceof B.Hh)l.push(n)}u=l
w=1
break
case 1:return A.l(u,v)}})
return A.m($async$XK,v)},
$ibdg:1}
B.Wv.prototype={
K(){return"SuggestionKind."+this.b}}
B.DT.prototype={
K(){return"SuggestionStatus."+this.b}}
B.tZ.prototype={
asU(d){var w,v,u,t,s,r,q=this.f
if(q==null)return null
w=A.cXd(A.a6(["id",d.$0(),"title",this.c,"specialty",q.h(0,"specialty"),"topic",q.h(0,"topic"),"content",q,"status","draft"],x.N,x.X))
if(w==null)return null
v=w.a
u=A.a([],x.O)
for(t=w.b,s=t.length,r=0;r<t.length;t.length===s||(0,A.y)(t),++r)u.push(t[r].bN4(d.$0()))
return new A.nA(v,u,w.c,D.w5,1,null,0,0)}}
B.Hh.prototype={
gbZE(){var w=this.d,v=this.e
if(!this.b||w==null||v==null||w===0)return null
return v*100/w}}
var z=a.updateTypes(["Wx?(b5)"])
B.cTh.prototype={
$1(d){var w=$.jV().b
w===$&&A.b()
return new B.Wx(w)},
$S:z+0}
B.cPy.prototype={
$1(d){return this.aWK(d)},
aWK(d){var w=0,v=A.n(x.y),u,t=2,s=[],r,q,p,o,n
var $async$$1=A.j(function(e,f){if(e===1){s.push(f)
w=t}for(;;)switch(w){case 0:p=d.U($.Bm(),x.v)
o=d.U($.JY(),x.D).$0()
if(p==null||o==null){u=!1
w=1
break}t=4
w=7
return A.d(p.a5q(),$async$$1)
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
$S:244}
B.bdh.prototype={
$1(d){return typeof d=="string"?A.d65(d):null},
$S:1752}
B.bdi.prototype={
$1(d){return typeof d=="string"?d:""},
$S:106}
B.bD9.prototype={
$1(d){A.dM(d)
return d==null?null:D.e.a7(d)},
$S:1753};(function inheritance(){var w=a.inheritMany
w(A.ec,[B.cTh,B.cPy,B.bdh,B.bdi,B.bD9])
w(A.F,[B.Wx,B.tZ,B.Hh])
w(A.tt,[B.Wv,B.DT])})()
A.fv(b.typeUniverse,JSON.parse('{"Wx":{"bdg":[]}}'))
var y={c:"id, user_id, kind, official_case_id, title, body, case_content, status, admin_reply, created_at, updated_at"}
var x=(function rtii(){var w=A.N
return{Y:w("dh"),O:w("w<j9>"),q:w("w<tZ>"),h:w("w<Hh>"),s:w("w<h>"),R:w("B<tZ>"),l:w("B<Hh>"),j:w("B<@>"),f:w("D<@,@>"),N:w("h"),y:w("C"),z:w("@"),X:w("F?"),v:w("aEI?"),D:w("h?()"),H:w("~")}})();(function constants(){var w=a.makeConstList
C.a_e=new A.a5(61734,"MaterialIcons",null,!1)
C.As=new A.a5(63054,"MaterialIcons",null,!1)
C.bAy=new A.a5(983273,"MaterialIcons",null,!1)
C.AF=new A.aF(C.bAy,null,null,null,null)
C.mP=new B.DT("sent","Enviada",0,"sent")
C.aqd=new B.DT("reviewing","En revisi\xf3n",1,"reviewing")
C.P7=new B.DT("accepted","Aceptada",2,"accepted")
C.cU9=new B.DT("rejected","Rechazada",3,"rejected")
C.KW=w([C.mP,C.aqd,C.P7,C.cU9],A.N("w<DT>"))
C.P6=new B.Wv("improve","Mejora de un caso",0,"improve")
C.P5=new B.Wv("request","Pedido de un caso nuevo",1,"request")
C.Ew=new B.Wv("full_case","Caso completo enviado",2,"fullCase")
C.bU7=w([C.P6,C.P5,C.Ew],A.N("w<Wv>"))
C.L5=w([],x.q)
C.aJ1=new A.L("Mis sugerencias",null,null,null,null,null,null,null,null,null,null)})();(function lazyInitializers(){var w=a.lazyFinal
w($,"e7Q","a_W",()=>A.mi(new B.cTh(),A.N("bdg?")))
w($,"e6G","b89",()=>A.ly(new B.cPy(),null,!1,null,null,x.y))})()};
(a=>{a["NProbAy4za93ZJBI1zz1bkWUsdc="]=a.current})($__dart_deferred_initializers__);