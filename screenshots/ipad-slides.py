# Reescreve os slides do iPad: moldura na proporção da captura e fundos do iPhone.
import pathlib
S = [('01-ipadexplorar','explorar','Explore lagos<br>reais'),
     ('02-ipadpeixe','peixe','Pesque<br>peixes'),
     ('03-ipadcolecao','colecao','Monte seu<br>aquário'),
     ('04-ipadloja','loja','Equipe sua<br>vara'),
     ('05-ipadmissoes','missoes','Cumpra<br>missões')]
d = pathlib.Path('screenshots/ipad/pt-BR')
bgs = {p.stem.split('iphone-')[1]: p.name for p in pathlib.Path('screenshots/backgrounds').glob('iphone-*')}
for name, key, title in S:
    (d/f'{name}.html').write_text(f'''<!DOCTYPE html>
<html lang="pt-BR"><head><meta charset="UTF-8"><title>{key}</title>
<style>@import url('https://fonts.googleapis.com/css2?family=Nunito:wght@900&display=swap');
html,body{{margin:0;padding:0}}*{{box-sizing:border-box}}</style></head>
<body><div style="position:relative;width:2048px;height:2732px;overflow:hidden;background:#FFF6E6">
<img src="../../backgrounds/{bgs[key]}" alt="" style="position:absolute;inset:0;width:100%;height:100%;object-fit:cover;object-position:top">
<div style="position:absolute;top:0;left:0;width:100%;height:600px;display:flex;align-items:center;justify-content:center;text-align:center">
<h1 style="margin:0;font-family:'Nunito',sans-serif;font-weight:900;font-size:160px;line-height:1.08;color:#1B1B1F;text-shadow:0 3px 0 rgba(255,255,255,.8),0 0 40px rgba(255,246,230,.95)">{title}</h1></div>
<div style="position:absolute;left:326px;top:620px;width:1396px;padding:28px;background:#111114;border:6px solid #C9CACE;border-radius:76px;box-shadow:0 30px 80px rgba(27,27,31,.3)">
<img src="../../.deck-captures/ipad/{name}.png" style="display:block;width:1328px;height:1927px;border-radius:44px"></div>
</div></body></html>''')
