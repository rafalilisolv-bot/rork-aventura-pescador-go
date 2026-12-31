# Ajuste dos slides do iPad: a captura 1668x2420 não pode sofrer crop no mockup
# (object-fit:cover cortava o rodapé — botão Pescar, textos do login).
# Preenche a tela do mockup sem cortar; o leve esticamento (~8%) é aceitável.
import pathlib
for p in pathlib.Path('screenshots/ipad/pt-BR').glob('*.html'):
    t = p.read_text()
    old = 'object-fit:cover; object-position:top;'
    if old in t:
        p.write_text(t.replace(old, 'object-fit:fill;'))
        print('patched', p.name)
