import json,math
def roundup(x,d=0):
    f=10**d; v=x*f
    r=math.ceil(v-1e-9) if v>=0 else -math.ceil(-v-1e-9)
    return r/f
class Modelo:
    def __init__(s,path):
        s.m=json.load(open(path)); s.p={x['nombre']:x for x in s.m['precios']}
        s.cat={c['clave']:c for c in s.m['catalogo']}
        s.lin={l['nombre']:l for l in s.m['lineas']}
    def precio(s,nombre): x=s.p.get(nombre); return x['min'] if x else None
    def ref(s,k): return s.precio(s.m['refs'][k]) or 0.0
    def item(s,k): return s.p[s.m['refs'][k]]
def calcular(M,proy):
    m=M.m; op=m['operacion']; out={'items':[]}
    tot=dict(estructura=0,frentes=0,insumos=0,herrajes=0,consumibles=0,merma=0,horas=0)
    for it in proy['gabinetes']:
        g=M.cat[it['clave']]; q=it.get('cant',1)
        ln=it['acabado']; L=M.lin[ln['linea']]
        colorKey=L['tipoPrecio']+' '+ln['color']; colorP=M.p.get(colorKey)
        cprice=colorP['min'] if colorP else 0; cft=colorP['pie2'] if colorP else 0
        chapKey=m['chapacintas'].get(ln['color']); chapP=M.precio(chapKey) if chapKey else 0
        cierre=it.get('cierre','Estándar'); intColor=it.get('interiorColor',False); frente=it.get('frente','Estándar'); avento=it.get('aventos',False)
        sistema=proy.get('sistemaBisagras','Estándar')
        # C estructura
        if not intColor:
            C=(roundup(g['hBlanca58'],2)*M.ref('blanca58')+roundup(g['hBlanca12'],2)*M.ref('blanca12')+roundup(g['hMdf14'],2)*M.ref('mdf14')+roundup(g['hTriplay'],2)*M.ref('triplay'))*q
        else:
            C=(roundup(g['blancaPie2'],2)/cft*cprice+roundup(g['hBlanca12'],2)*M.ref('blanca12')+roundup(g['hMdf14'],2)*M.ref('mdf14')+roundup(g['hTriplay'],2)*M.ref('triplay'))*q
        # D frentes
        if frente=='Ninguna': D=0
        else:
            extra=(g['B']/144)/cft if frente=='Sobrada' and cft else 0
            D=roundup(g['hColor']+extra,4)*cprice*q
        # E insumos
        fc=op['factorCubrecanto']
        E=((g['ccCajon'] if intColor else g['ccBlanco'])*fc*M.ref('cubrecantoBlanco')
           +g['hFormaica']*M.ref('formaicaBlanca')+g['hAluminio']*M.ref('formaicaAluminio')
           +sum(g[k]*M.ref(k) for k in ['clavos','chilillo2','chilillo15','chilillo1','taquete','pija','tapas','topes','soportes'])
           +g['chilillo58']*M.ref('chilillo58')/M.item('chilillo58')['cant']
           +((g['ccGab']+g['ccEntre']) if intColor else 0)*fc*chapP + g['ccColor']*fc*chapP)*q
        # cantidades herraje (COT P..Y)
        if sistema=='Ninguna': P=Q=R=S=0
        else:
            P=0 if cierre in('Lento','Ninguno') or frente=='Ninguna' else g['bisagras']*q
            Q=0 if cierre in('Estándar','Ninguno') or frente=='Ninguna' else g['bisagras']*q
            R=g['bisEasy']*q
            S=0 if cierre=='Ninguno' or frente=='Ninguna' else g['bisDiag']*q
        if cierre in('Estándar',''): T=g['rielesSimples']*q+g['rieles']*q
        else: T=g['rielesSimples']*q
        U=g['rieles']*q if cierre in('Lento','') else 0
        V=g['piston']*q
        jt=ln.get('jaladera','Ninguna'); jm=ln.get('modeloJaladera','')
        pref=g['codigo'][:2]
        if frente in('Sobrada','Si'): W=X=Y=0
        else:
            W=(R/2+P/2+Q/2+S+(1 if pref in('ES','CE') else T)+U) if jt in('HandyHome','IGRA') else 0
            X=((g['B']/12)/10)*(P/2+Q/2+R/2+S/2+((T+U)/2 if pref=='ES' else (T+U))) if jt=='Integrada' else 0
            Y=(R/2+P/2+Q/2+S+T+U) if jt=='Ninguna' else 0
        jp=M.precio('Jaladera '+jt+' '+jm) or 0
        F=jp*(X if jt=='Integrada' else W)
        if sistema=='BLUM': F+=(P+Q)*M.ref('bisagraBlum')+M.ref('bisagraEasy')*R+M.ref('bisagraDiagonal')*S
        if sistema=='Estándar':
            F+=M.ref('bisagraSencilla')*P+M.ref('bisagraLenta')*Q+M.ref('bisagraEasy')*R+M.ref('bisagraDiagonal')*S
        if True:
            p24=g['P']==24
            F+=(M.ref('rielLento20') if p24 else M.ref('rielLento16'))*(0 if avento else U)
            F+=(M.ref('rielSencillo20') if p24 else M.ref('rielSencillo16'))*(0 if avento else T)
            F+=M.ref('piston')*V+M.ref('push')*Y
        # G consumibles
        G=0
        for k in ['estopa','unirapid','thinner','siliconB','siliconT','plaster','resanador','lacaN','lacaB','lacaA','lacaR']:
            G+=g[k]*M.ref(k)/1000/M.item(k)['cant']
        for k in ['spray','discoSierra','discoPanel','pegCantos']:
            G+=g[k]*M.ref(k)/M.item(k)['cant']
        G*=q
        H=(C+D+E+G)*op['merma']
        J=g['horas']*(op['factorJaladeraIntegrada'] if jt=='Integrada' else 1)*q
        r=dict(clave=g['clave'],codigo=g['codigo'],cant=q,estructura=C,frentes=D,insumos=E,herrajes=F,consumibles=G,merma=H,horas=J)
        out['items'].append(r)
        for k in tot: tot[k]+=r[k]
    # paneles
    for it in proy.get('paneles',[]):
        g=M.cat[it['clave']]; q=it.get('cant',1); ln=it['acabado']; L=M.lin[ln['linea']]
        colorP=M.p.get(L['tipoPrecio']+' '+ln['color']); cprice=colorP['min'] if colorP else 0; cft=colorP['pie2'] if colorP else 1
        chapP=M.precio(m['chapacintas'].get(ln['color'],'')) or 0
        B,Hh,Gp=it['B'],it['H'],it.get('G',0)
        C=(roundup(g['hBlanca58'],4)*M.ref('blanca58')+roundup(g['hBlanca12'],4)*M.ref('blanca12')+roundup(g['hMdf14'],4)*M.ref('mdf14')+roundup(g['hTriplay'],4)*M.ref('triplay'))*q
        area=((B*Hh)*2/144+(Gp*Hh)*2/144+(B*Gp)/144) if g['codigo']=='ME' else B*Hh/144
        D=area*(cprice/cft)*q
        per=(B*2+Hh*2)/12
        E=(per/48 if ln['linea']=='Form. Text.' else per)*op['factorCubrecanto']*chapP*q
        Gc=(M.item('pegCantos')['max']*M.cat[308]['pegCantos']*q)+(0.3*q/M.item('thinner')['cant'])*M.ref('thinner')
        Hm=(C+D+E+Gc)*op['merma']; J=(2.5 if g['codigo']=='ME' else 0.5)*q
        r=dict(clave=g['clave'],codigo=g['codigo'],cant=q,estructura=C,frentes=D,insumos=E,herrajes=0,consumibles=Gc,merma=Hm,horas=J)
        out['items'].append(r)
        for k in tot: tot[k]+=r[k]
    # resumen (RDC)
    sue=m['sueldos']
    def avg(dep):
        v=[s['semanal']/48 for s in sue if s['departamento']==dep]; return sum(v)/len(v) if v else 0
    def sm(dep): return sum(s['semanal']/48 for s in sue if s['departamento']==dep)
    nprod=len([s for s in sue if s['departamento']=='Producción']); ninst=len([s for s in sue if s['departamento']=='Instalación'])
    horas=tot['horas']; E9=roundup(horas,0)*op['factorHorasProduccion']
    hInst=proy.get('horasInstalacion') or roundup(ninst*horas,0)
    dias=proy.get('diasInstalacion') or hInst/(op['horasDia']*nprod)
    ciudad=next(c for c in m['ciudades'] if c['nombre']==proy['ciudad'])
    unidad=next(u for u in m['unidades'] if u['nombre']==proy['unidad'])
    km=proy.get('km') or dias*ciudad['km']
    viat=proy.get('gastosViaje')
    if viat is None: viat=(ciudad['viaticos']+ciudad['hospedaje'])*dias+ciudad['casetas']
    maq=op['maquinariaInversion']/op['maquinariaHorasVida']
    R=dict(
     manoObraDirecta=avg('Producción')*E9,
     manoObraIndirecta=avg('Ventas')*op['horasVentas']+avg('Diseño')*proy.get('horasDiseno',op['horasDiseno']),
     materiaPrima=tot['estructura']+tot['frentes'],insumos=tot['insumos'],herrajes=tot['herrajes'],consumibles=tot['consumibles'],
     accesorios=0.0,merma=tot['merma'],combustible=km/unidad['rendimiento']*op['precioCombustible'],
     instalacion=avg('Instalación')*hInst,maquinaria=maq*E9/nprod,renta=op['rentaMensual']/op['horasMes']*E9,
     servicios=op['serviciosMensuales']/op['horasMes']*E9/nprod,gastosViaje=viat)
    R['gastosAdmin']=sum(R[k] for k in ['manoObraDirecta','manoObraIndirecta','materiaPrima','insumos','herrajes','consumibles','accesorios','merma','combustible','instalacion','maquinaria','renta','servicios'])*op['gastosAdmin']
    R['totalCostos']=sum(R.values())
    out['resumen']=R; out['totales']=tot; out['horasProduccion']=E9; out['horasInstalacion']=hInst; out['diasInstalacion']=dias
    return out
