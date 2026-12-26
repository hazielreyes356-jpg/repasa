((a,b)=>{a[b]=a[b]||{}})(self,"$__dart_deferred_initializers__")
$__dart_deferred_initializers__.current=function(a,b,c,$){var J,A,C,E,B={cNx:function cNx(){},aIN:function aIN(d){this.a=d},Ry:function Ry(d,e,f){this.c=d
this.d=e
this.a=f},bd7:function bd7(d,e,f){this.a=d
this.b=e
this.c=f},
drE(d){var x,w,v,u,t,s,r,q,p,o,n=y.s,m=A.a([],n),l=null
try{l=C.a5.fq(d,null)}catch(w){v=A.af(w)
if(y.Y.b(v)){x=v
return new B.pl(D.a5X,A.a(["JSON inv\xe1lido: "+x.goI()],n))}else throw w}if(!y.f.b(l))return D.bbH
u=A.a([],y.h)
t=A.ai(y.N)
s=l.h(0,"cases")
n=y.j.b(s)
if(!n)m.push("Falta la lista \xabcases\xbb.")
v=A.pw(J.pg(n?s:C.fg,200),0,y.z)
r=J.a4(v.a)
q=v.b
v=new A.h_(r,q,A.x(v).i("h_<1>"))
while(v.p()){n=v.c
n=n>=0?new A.I(q+n,r.gD()):A.Z(A.dc())
p="Caso "+(n.a+1)
o=B.drC(n.b,p,m)
if(o==null)continue
n=o.a
if(!t.C(0,n)){m.push(p+": id repetido \xab"+n+"\xbb.")
continue}u.push(o)}if(typeof l.h(0,"pack")=="string")A.ab(l.h(0,"pack"))
if(typeof l.h(0,"title")=="string")A.ab(l.h(0,"title"))
return new B.pl(u,m)},
yo(d,e){return typeof d.h(0,e)=="string"?C.c.T(A.ab(d.h(0,e))):""},
drC(a0,a1,a2){var x,w,v,u,t,s,r,q,p,o,n,m,l,k,j,i,h,g="references",f="vancouver",e="url",d=y.f
if(!d.b(a0)){a2.push(a1+": no es un objeto.")
return null}x=a2.length
w=B.yo(a0,"id")
v=B.yo(a0,"title")
u=A.cUG(a0.h(0,"mode"))
t=A.eS(a0.h(0,"version"))?A.cv(a0.h(0,"version")):0
s=w.length===0
r=s?a1:a1+" (\xab"+w+"\xbb)"
if(s)a2.push(r+": falta \xabid\xbb.")
if(v.length===0)a2.push(r+": falta \xabtitle\xbb.")
s=u==null
if(s)a2.push(r+": \xabmode\xbb debe ser guardia o investigacion.")
if(t<1)a2.push(r+": \xabversion\xbb debe ser un entero \u2265 1.")
q=A.a([],y.R)
p=y.j
o=J.a4(p.b(a0.h(0,g))?p.a(a0.h(0,g)):C.fg)
n=r+": referencia sin \xabvancouver\xbb o sin enlace https."
while(o.p()){m=o.gD()
l=!1
if(d.b(m))if((typeof m.h(0,f)=="string"?C.c.T(A.ab(m.h(0,f))):"").length!==0)l=C.c.bc(typeof m.h(0,e)=="string"?C.c.T(A.ab(m.h(0,e))):"","https://")
if(l){l=typeof m.h(0,f)=="string"?C.c.T(A.ab(m.h(0,f))):""
q.push(new B.aqp(l,typeof m.h(0,e)=="string"?C.c.T(A.ab(m.h(0,e))):""))}else a2.push(n)}if(q.length===0)a2.push(r+": necesita al menos una referencia verificable.")
k=A.a([],y.q)
j=A.ai(y.N)
d=p.b(a0.h(0,"steps"))?p.a(a0.h(0,"steps")):C.fg
d=A.pw(d,0,y.z)
p=J.a4(d.a)
o=d.b
d=new A.h_(p,o,A.x(d).i("h_<1>"))
n=r+", paso "
l=r+": paso repetido \xab"
while(d.p()){i=d.c
i=i>=0?new A.I(o+i,p.gD()):A.Z(A.dc())
h=B.drD(i.b,n+(i.a+1),q.length,u,a2)
if(h==null)continue
i=h.a
if(!j.C(0,i))a2.push(l+i+"\xbb.")
k.push(h)}if(!C.b.cn(k,new B.bdV()))a2.push(r+": necesita al menos una pregunta.")
if(a2.length!==x||s)return null
return new B.BT(w,t,u,v,B.yo(a0,"specialty"),B.yo(a0,"summary"),k,q,B.yo(a0,"updated"))},
d4Q(d){var x,w,v=A.a([],y.s)
if(y.j.b(d))for(x=J.a4(d);x.p();){w=x.gD()
if(typeof w=="string"&&C.c.T(w).length!==0)v.push(C.c.T(w))}return v},
drD(a7,a8,a9,b0,b1){var x,w,v,u,t,s,r,q,p,o,n,m,l,k,j,i,h,g,f,e="id",d="text",a0="name",a1="result",a2=": la explicaci\xf3n necesita referencias.",a3="findings",a4="explanation",a5="feedback",a6=y.f
if(!a6.b(a7)){b1.push(a8+": no es un objeto.")
return null}x=B.yo(a7,e)
w=J.i(a7.h(0,"type"),"orders")?D.u8:D.pS
if(x.length===0)b1.push(a8+": falta \xabid\xbb.")
v=B.yo(a7,d)
if(v.length===0)b1.push(a8+": falta \xabtext\xbb.")
u=A.a([],y.t)
t=y.j
if(t.b(a7.h(0,"refs")))for(s=J.a4(t.a(a7.h(0,"refs")));s.p();){r=s.gD()
if(A.eS(r))u.push(r)}for(s=u.length,q=a8+": cita la referencia ",p=0;p<u.length;u.length===s||(0,A.y)(u),++p){r=u[p]
if(r<1||r>a9)b1.push(q+r+", que no existe.")}o=A.eS(a7.h(0,"seconds"))?A.cv(a7.h(0,"seconds")):null
if(w===D.u8){if(b0!==C.VL)b1.push(a8+": solo Investigaci\xf3n puede pedir estudios.")
n=A.a([],y.F)
t=J.a4(t.b(a7.h(0,"studies"))?t.a(a7.h(0,"studies")):C.fg)
s=a8+": estudio incompleto (id, name, result)."
while(t.p()){m=t.gD()
q=!1
if(a6.b(m))if((typeof m.h(0,e)=="string"?C.c.T(A.ab(m.h(0,e))):"").length!==0)if((typeof m.h(0,a0)=="string"?C.c.T(A.ab(m.h(0,a0))):"").length!==0)q=(typeof m.h(0,a1)=="string"?C.c.T(A.ab(m.h(0,a1))):"").length!==0
if(q){q=typeof m.h(0,e)=="string"?C.c.T(A.ab(m.h(0,e))):""
l=typeof m.h(0,a0)=="string"?C.c.T(A.ab(m.h(0,a0))):""
k=typeof m.h(0,a1)=="string"?C.c.T(A.ab(m.h(0,a1))):""
n.push(new B.yp(q,l,k,J.i(m.h(0,"useful"),!0)))}else b1.push(s)}if(n.length<2)b1.push(a8+": hacen falta al menos 2 estudios para elegir.")
if(!C.b.cn(n,new B.bdW()))b1.push(a8+": ning\xfan estudio est\xe1 marcado como \xfatil.")
if(u.length===0)b1.push(a8+a2)
return new B.FC(x,w,v,B.d4Q(a7.h(0,a3)),"",C.yp,null,D.a5W,n,B.yo(a7,a4),u)}j=B.yo(a7,"question")
if(j.length===0)b1.push(a8+": falta \xabquestion\xbb.")
i=A.d4S(a7.h(0,"skill"))
s=i==null
if(s)b1.push(a8+": \xabskill\xbb no v\xe1lida.")
h=A.a([],y.Q)
t=J.a4(t.b(a7.h(0,"options"))?t.a(a7.h(0,"options")):C.fg)
q=a8+": opci\xf3n incompleta (id, text, feedback)."
while(t.p()){g=t.gD()
l=!1
if(a6.b(g))if((typeof g.h(0,e)=="string"?C.c.T(A.ab(g.h(0,e))):"").length!==0)if((typeof g.h(0,d)=="string"?C.c.T(A.ab(g.h(0,d))):"").length!==0)l=(typeof g.h(0,a5)=="string"?C.c.T(A.ab(g.h(0,a5))):"").length!==0
if(l){l=typeof g.h(0,e)=="string"?C.c.T(A.ab(g.h(0,e))):""
k=typeof g.h(0,d)=="string"?C.c.T(A.ab(g.h(0,d))):""
f=J.i(g.h(0,"correct"),!0)
h.push(new B.yn(l,k,f,typeof g.h(0,a5)=="string"?C.c.T(A.ab(g.h(0,a5))):""))}else b1.push(q)}if(h.length<2)b1.push(a8+": hacen falta al menos 2 opciones.")
if(new A.ax(h,new B.bdX(),y.d).gu(0)!==1)b1.push(a8+": debe haber exactamente una opci\xf3n correcta.")
if(B.yo(a7,a4).length===0)b1.push(a8+": falta \xabexplanation\xbb.")
if(u.length===0)b1.push(a8+a2)
if(o!=null)a6=o<15||o>600
else a6=!1
if(a6)b1.push(a8+": \xabseconds\xbb debe estar entre 15 y 600.")
a6=B.d4Q(a7.h(0,a3))
t=s?C.yp:i
return new B.FC(x,w,v,a6,j,t,o,h,D.bU9,B.yo(a7,a4),u)},
aqp:function aqp(d,e){this.a=d
this.b=e},
yn:function yn(d,e,f,g){var _=this
_.a=d
_.b=e
_.c=f
_.d=g},
yp:function yp(d,e,f,g){var _=this
_.a=d
_.b=e
_.c=f
_.d=g},
aqq:function aqq(d,e){this.a=d
this.b=e},
FC:function FC(d,e,f,g,h,i,j,k,l,m,n){var _=this
_.a=d
_.b=e
_.c=f
_.d=g
_.e=h
_.f=i
_.r=j
_.w=k
_.x=l
_.y=m
_.z=n},
BT:function BT(d,e,f,g,h,i,j,k,l){var _=this
_.a=d
_.b=e
_.c=f
_.d=g
_.e=h
_.f=i
_.r=j
_.w=k
_.x=l},
bdT:function bdT(){},
pl:function pl(d,e){this.c=d
this.d=e},
bdV:function bdV(){},
bdW:function bdW(){},
bdX:function bdX(){}},D
J=c[1]
A=c[0]
C=c[2]
E=c[68]
B=a.updateHolder(c[35],B)
D=c[58]
B.aIN.prototype={
B(d){var x=null
return A.c5(x,D.cNv,C.v,x,x,new A.bp(C.cD.P(0.14),x,A.dM(C.cD.P(0.6),C.u,1),A.bf(10),x,x,x,C.a1),x,x,x,C.It,x,x,1/0)}}
B.Ry.prototype={
B(d){var x,w,v,u,t,s,r,q,p,o,n=null,m=A.aU(d),l=this.c.w,k=this.d
if(k==null){x=A.a([],y.t)
for(w=1;w<=l.length;++w)x.push(w)
k=x}x=y.p
v=A.a([],x)
for(u=k.length,t=m.d,s=0;s<k.length;k.length===u||(0,A.y)(k),++s){r=k[s]
if(r>=1&&r<=l.length){q=A.o(""+r+". ",n,n,n,n,n,D.cZo,n,n,n)
p=r-1
o=A.DB(l[p].a,E.nf,n)
p=l[p]
v.push(new A.V(C.fc,new A.ei(C.ad,C.i,C.j,C.y,n,C.k,n,0,A.a([q,new A.e5(1,C.bb,A.Y(A.a([o,new A.ei(C.ad,C.i,C.j,C.m,n,C.k,n,0,A.a([new A.e5(1,C.bb,A.DB(p.b,new A.a_(!0,t,n,n,n,n,12,n,n,n,n,n,n,n,n,n,n,n,n,n,n,n,n,n,n,n),n),n),A.cb(n,n,n,D.bCA,n,n,n,new B.bd7(l,r,d),n,n,n,"Copiar enlace",C.ej)],x),n)],x),C.y,n,C.i,C.j,0,C.k),n)],x),n),n))}}return A.Y(v,C.y,n,C.i,C.j,0,C.k)}}
B.aqp.prototype={}
B.yn.prototype={}
B.yp.prototype={}
B.aqq.prototype={
K(){return"ClinicalStepKind."+this.b}}
B.FC.prototype={}
B.BT.prototype={
gc_1(){var x=this.r
return new A.ax(x,new B.bdT(),A.a3(x).i("ax<1>"))}}
B.pl.prototype={
eT(d){var x,w,v,u
for(x=this.c,w=x.length,v=0;v<w;++v){u=x[v]
if(u.a===d)return u}return null}}
var z=a.updateTypes(["C(FC)","C(yp)","C(yn)"])
B.cNx.prototype={
$1(d){return this.aWi(d)},
aWi(d){var x=0,w=A.n(y.v),v,u
var $async$$1=A.j(function(e,f){if(e===1)return A.k(f,w)
for(;;)switch(x){case 0:u=B
x=3
return A.d($.a_Q().bVV("assets/clinical/casos_base.json"),$async$$1)
case 3:v=u.drE(f)
x=1
break
case 1:return A.l(v,w)}})
return A.m($async$$1,w)},
$S:1676}
B.bd7.prototype={
$0(){var x=0,w=A.n(y.H),v=this,u
var $async$$0=A.j(function(d,e){if(d===1)return A.k(e,w)
for(;;)switch(x){case 0:x=2
return A.d(A.yq(new A.u_(v.a[v.b-1].b)),$async$$0)
case 2:u=v.c
if(u.e!=null)A.bP(u,"Enlace copiado",null)
return A.l(null,w)}})
return A.m($async$$0,w)},
$S:5}
B.bdT.prototype={
$1(d){return d.b===D.pS},
$S:z+0}
B.bdV.prototype={
$1(d){return d.b===D.pS},
$S:z+0}
B.bdW.prototype={
$1(d){return d.d},
$S:z+1}
B.bdX.prototype={
$1(d){return d.c},
$S:z+2};(function inheritance(){var x=a.inheritMany,w=a.inherit
x(A.ec,[B.cNx,B.bdT,B.bdV,B.bdW,B.bdX])
x(A.a0,[B.aIN,B.Ry])
w(B.bd7,A.fm)
x(A.F,[B.aqp,B.yn,B.yp,B.FC,B.BT,B.pl])
w(B.aqq,A.tr)})()
A.ft(b.typeUniverse,JSON.parse('{"aIN":{"a0":[],"f":[]},"Ry":{"a0":[],"f":[]}}'))
var y=(function rtii(){var x=A.N
return{v:x("pl"),Y:x("dg"),h:x("w<BT>"),Q:x("w<yn>"),R:x("w<aqp>"),q:x("w<FC>"),F:x("w<yp>"),s:x("w<h>"),p:x("w<f>"),t:x("w<e>"),j:x("B<@>"),f:x("D<@,@>"),N:x("h"),d:x("ax<yn>"),z:x("@"),H:x("~")}})();(function constants(){var x=a.makeConstList
D.a5X=x([],y.h)
D.c_1=x(["El paquete debe ser un objeto JSON."],y.s)
D.bbH=new B.pl(D.a5X,D.c_1)
D.pS=new B.aqq(0,"question")
D.u8=new B.aqq(1,"orders")
D.bCA=new A.aG(C.a_t,16,null,null,null)
D.a5W=x([],y.Q)
D.bU9=x([],y.F)
D.bzo=new A.a5(62269,"MaterialIcons",null,!1)
D.bD5=new A.aG(D.bzo,18,null,null,null)
D.d5e=new A.M("SIMULACI\xd3N: caso ficticio con fines educativos. No describe a ning\xfan paciente real y no sustituye el juicio cl\xednico, las gu\xedas vigentes ni la supervisi\xf3n docente.",null,E.nf,null,null,null,null,null,null,null,null)
D.buH=new A.e5(1,C.bb,D.d5e,null)
D.bXp=x([D.bD5,C.aJ,D.buH],y.p)
D.cNv=new A.ei(C.ad,C.i,C.j,C.y,null,C.k,null,0,D.bXp,null)
D.DU=new B.aIN(null)
D.cZo=new A.a_(!0,null,null,null,null,null,12.5,C.a7,null,null,null,null,null,null,null,null,null,null,null,null,null,null,null,null,null,null)})();(function lazyInitializers(){var x=a.lazyFinal
x($,"e5e","cTI",()=>A.lv(new B.cNx(),null,!1,null,null,y.v))})()};
(a=>{a["D7YNA/FJpfvjb6iHNr0q/ijbaSw="]=a.current})($__dart_deferred_initializers__);