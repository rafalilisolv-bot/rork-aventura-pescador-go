# Cria imagens (PIL) e configura Game Center no App Store Connect.
import json, subprocess, glob, sys
from PIL import Image, ImageDraw, ImageFont
APP="6849672617"
gato=Image.open(glob.glob("ios-gato-pescador/GatoPescador/Assets.xcassets/gato.imageset/*.png")[0]).convert("RGBA")
def asc(*a):
    r=subprocess.run(["rork","apple","asc","--","game-center",*a],capture_output=True,text=True)
    if r.returncode: sys.exit(f"FAIL {a}: {r.stdout[-800:]} {r.stderr[-800:]}")
    return json.loads(r.stdout)
def art(path,color,n):
    s=1024; im=Image.new("RGB",(s,s),color); d=ImageDraw.Draw(im)
    d.ellipse((90,90,934,934),fill="#FFF6E6",outline="#1B1B1F",width=34)
    g=gato.copy(); g.thumbnail((620,620)); im.paste(g,((s-g.width)//2,(s-g.height)//2-30),g)
    d.rounded_rectangle((322,790,702,960),70,fill="#F5C84B",outline="#1B1B1F",width=24)
    f=ImageFont.load_default(size=110); d.text((512,872),str(n),fill="#1B1B1F",font=f,anchor="mm")
    im.save(path)
detail=asc("details","create","--app",APP); print("detail",detail["data"]["id"])
for vid,ref,en,pt,suf_en,suf_pt in [("gp.lb.total","Total Catches","Total Catches","Peixes pescados"," fish"," peixes"),
    ("gp.lb.level","Level","Angler Level","Nível do pescador","",""),("gp.lb.species","Species","Species Found","Espécies descobertas"," species"," espécies")]:
    r=asc("leaderboards","create","--app",APP,"--reference-name",ref,"--vendor-id",vid,"--formatter","INTEGER","--sort","DESC","--submission-type","BEST_SCORE")
    i=r["data"]["id"]
    for loc,name,suf in [("en-US",en,suf_en),("pt-BR",pt,suf_pt)]:
        asc("leaderboards","localizations","create","--leaderboard-id",i,"--locale",loc,"--name",name,*(["--formatter-suffix",suf] if suf else []))
    print(vid,i)
M=[("m_catch5",30,5,"First Steps","Catch 5 fish.","Primeiros passos","Pesque 5 peixes."),
("m_morning5",50,5,"Early Bird","Catch 5 fish in the morning.","Madrugador","Pesque 5 peixes de manhã."),
("m_catch20",60,20,"Dedicated Angler","Catch 20 fish.","Pescador dedicado","Pesque 20 peixes."),
("m_night5",60,5,"Lake Owl","Catch 5 fish at night.","Coruja do lago","Pesque 5 peixes à noite."),
("m_1830",80,1,"Song Hour","Fish at 6:30 PM sharp.","Hora da canção","Pesque às 18:30 em ponto."),
("m_rain",70,1,"Rainy Day","Fish while it is raining.","Dia de chuva","Pesque enquanto chove."),
("m_lakes3",60,3,"Lake Explorer","Fish in 3 different lakes.","Explorador de lagos","Pesque em 3 lagos diferentes."),
("m_rare3",90,3,"Rarity Hunter","Catch 3 rare or better fish.","Caçador de raridades","Pesque 3 peixes raros ou melhores."),
("m_streak3",70,3,"Back to the Lake","Play 3 days in a row.","De volta ao lago","Jogue 3 dias seguidos."),
("m_species10",100,10,"Collector","Discover 10 species.","Colecionador","Descubra 10 espécies."),
("m_catch50",100,50,"Master Angler","Catch 50 fish.","Mestre pescador","Pesque 50 peixes."),
("m_catch100",100,100,"Lake Legend","Catch 100 fish.","Lenda do lago","Pesque 100 peixes.")]
cols=["#13A4F0","#F5C84B","#B445C4"]
for k,(mid,pts,goal,en,den,pt,dpt) in enumerate(M):
    p=f"appstore/gamecenter/{mid}.png"; art(p,cols[k%3],goal)
    i=asc("achievements","create","--app",APP,"--reference-name",en,"--vendor-id",f"gp.ach.{mid}","--points",str(pts))["data"]["id"]
    for loc,name,desc in [("en-US",en,den),("pt-BR",pt,dpt)]:
        l=asc("achievements","localizations","create","--achievement-id",i,"--locale",loc,"--name",name,"--before-earned-description",desc,"--after-earned-description",desc)["data"]["id"]
        asc("achievements","images","upload","--localization-id",l,"--file",p)
    print(mid,i,flush=True)
