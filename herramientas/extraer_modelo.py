import openpyxl,sys,json,warnings,datetime,re,os
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from extras import EXTRAS
warnings.filterwarnings('ignore')
src,out=sys.argv[1],sys.argv[2]
wb=openpyxl.load_workbook(src,data_only=True,keep_vba=True)
from openpyxl.utils import column_index_from_string as ci
def rng(name):
    d=wb.defined_names.get(name)
    if not d: return None
    vals=[]
    for t,r in d.destinations:
        for row in wb[t][r.replace('$','')]:
            for c in row:
                if c.value not in (None,'',0) : vals.append(str(c.value).strip() if isinstance(c.value,str) else c.value)
    return vals
def num(v):
    return float(v) if isinstance(v,(int,float)) else 0.0
# --- precios
ppp=wb['PPP']; precios=[]; seen=set()
for r in range(8,589):
    n=ppp.cell(r,2).value
    if not n or not str(n).strip(): continue
    n=str(n)
    precios.append(dict(fila=r,nombre=n,pie2=num(ppp.cell(r,3).value),um=ppp.cell(r,4).value,cant=num(ppp.cell(r,5).value) or 1,
        min=round(num(ppp.cell(r,19).value),6),max=round(num(ppp.cell(r,20).value),6)))
def pn(r): return ppp.cell(r,2).value
refs={k:pn(r) for k,r in dict(blanca58=8,blanca12=9,mdf14=10,triplay=204,cubrecantoBlanco=205,formaicaBlanca=395,formaicaGris=397,formaicaAluminio=401,
 bisagraSencilla=402,bisagraLenta=403,bisagraEasy=404,bisagraDiagonal=405,rielLento20=406,rielSencillo20=407,rielLento16=410,rielSencillo16=411,
 piston=470,push=473,clavos=474,chilillo2=475,chilillo15=476,chilillo1=477,taquete=478,pija=479,tapas=480,topes=481,soportes=482,
 estopa=483,unirapid=484,thinner=485,siliconB=486,siliconT=487,plaster=488,resanador=489,lacaN=490,lacaB=491,lacaA=492,lacaR=493,
 spray=494,discoSierra=495,discoPanel=496,pegCantos=497,chilillo58=501,bisagraBlum=517).items()}
# --- lineas
lis=wb['LIS']; lineas=[]
for r in range(2,9):
    cod,nom,tipo=lis.cell(r,7).value,lis.cell(r,8).value,lis.cell(r,10).value
    if not nom: continue
    marcas=[]
    for m in (rng(cod) or []):
        cols=rng(cod+str(m)) or []
        marcas.append(dict(nombre=str(m),colores=[str(c) for c in cols]))
    lineas.append(dict(codigo=cod,nombre=nom,tipoPrecio=tipo,marcas=marcas))
chap={}
for r in range(2,400):
    m,n=lis.cell(r,13).value,lis.cell(r,14).value
    if m and n and isinstance(n,str) and m not in chap: chap[str(m)]=n
jal=dict(Integrada=rng('Integrada'),HandyHome=[str(x) for x in rng('HandyHome')])
ciudades=[];unidades=[]
for r in range(2,11):
    if lis.cell(r,29).value: ciudades.append(dict(nombre=lis.cell(r,29).value,km=num(lis.cell(r,30).value),viaticos=num(lis.cell(r,31).value),hospedaje=num(lis.cell(r,32).value),casetas=num(lis.cell(r,33).value)))
for r in range(2,8):
    if lis.cell(r,35).value: unidades.append(dict(nombre=str(lis.cell(r,35).value),rendimiento=num(lis.cell(r,36).value)))
# --- catalogo
bdd=wb['BDD']
campos=dict(clave='B',codigo='C',descripcion='D',cd='E',tipo='F',B='G',H='J',P='L',entrepanos='M',bisEasy='N',bisDiag='O',bisagras='P',rieles='Q',rielesSimples='R',push='S',piston='T',
 blancaPie2='BC',hBlanca58='BL',hColor='BM',hBlanca12='BN',hMdf14='BO',hTriplay='BP',hFormaica='BQ',hAluminio='BR',
 ccGab='BS',ccEntre='BT',ccCajon='BU',ccBlanco='BV',ccColor='BY',
 chilillo2='CA',chilillo15='CB',chilillo1='CC',chilillo58='CD',clavos='CE',taquete='CF',pija='CG',tapas='CH',topes='CI',soportes='CJ',
 estopa='CK',unirapid='CL',thinner='CM',siliconB='CN',siliconT='CO',plaster='CP',resanador='CQ',lacaN='CR',lacaB='CS',lacaA='CT',lacaR='CU',
 spray='CV',discoSierra='CW',discoPanel='CX',pegCantos='CY',horas='CZ',drawer='DD',pantry='DG')
cat=[];bloques=[(4,352,'gabinete'),(412,441,'panel'),(443,472,'complemento'),(474,506,'accesorio')]
for a,b,kind in bloques:
    for r in range(a,b+1):
        cl=bdd.cell(r,2).value
        if not isinstance(cl,(int,float)): continue
        d={'grupo':kind}
        for k,c in campos.items():
            v=bdd.cell(r,ci(c)).value
            if k in('codigo','descripcion','tipo','drawer','pantry','cd'): d[k]=(str(v).strip() if v not in (None,0) else '')
            else: d[k]=num(v)
        d['clave']=int(cl)
        cat.append(d)
# --- sueldos
lds=wb['LDS'];sueldos=[];cuenta={}
for r in range(10,26):
    n=lds.cell(r,2).value; dep=lds.cell(r,3).value
    if n or dep:
        # Sin nombres de empleados: el cálculo solo usa departamento y sueldo.
        cuenta[dep]=cuenta.get(dep,0)+1
        sueldos.append(dict(nombre=f"{dep or 'Sin área'} {cuenta[dep]}",departamento=dep or '',semanal=num(lds.cell(r,4).value)))
pad=wb['PAD'];acc=[]
for cat_,row in [('Campana',7),('Parrilla',12),('Tarja',17),('Llave mezcladora',22)]:
    for c in range(2,26):
        m=pad.cell(row,c).value
        if m: acc.append(dict(tipo=cat_,modelo=str(m),precio=num(pad.cell(row+1,c).value)))
modelo=dict(
 version=sys.argv[3] if len(sys.argv)>3 else '1.1.0',fecha=datetime.date.today().isoformat(),
 fuente=dict(archivo='Cotizador 6.68.xlsm',versionExcel=str(wb['INI']['A28'].value),preciosActualizados=str(ppp['C5'].value)[:10],sueldosActualizados=str(lds['C5'].value)[:10]),
 operacion=dict(horasDia=num(lds['F6'].value),horasMes=206.4,porcIndirecto=0.5,merma=0.03,gastosAdmin=0.03,maquinariaInversion=440000,maquinariaHorasVida=48*4.3*12*10,
   rentaMensual=0,serviciosMensuales=6000,horasDiseno=20,horasVentas=2,precioCombustible=20,factorHorasProduccion=1.5,factorJaladeraIntegrada=1.1,factorCubrecanto=1.05),
 comercial=dict(tiposPrecio=[dict(nombre='Costo (margen 0%)',markup=0),dict(nombre='Normal (MSI)',markup=1.05),dict(nombre='Efectivo',markup=0.9),dict(nombre='Constructora',markup=0.75)],
   comision=0.03,iva=[0,0.08,0.16],ivaDefault=0.08,pagos=[0.6,0.3,0.1],vigenciaDias=15),
 refs=refs,precios=precios,lineas=lineas,chapacintas=chap,jaladeras=jal,ciudades=ciudades,unidades=unidades,sueldos=sueldos,accesoriosVenta=acc,catalogo=cat,extras=EXTRAS)
json.dump(modelo,open(out,'w'),ensure_ascii=False,indent=1)
print(len(precios),len(lineas),[ (l['nombre'],len(l['marcas']),sum(len(m['colores']) for m in l['marcas'])) for l in lineas],len(chap),len(cat),len(sueldos),len(acc),ciudades[:2],unidades)
