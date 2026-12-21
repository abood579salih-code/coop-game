"""Run with Python 3 from any directory, then run export.gd with Godot 4.8."""
from pathlib import Path
from pings import pings
from portraits import portraits

root = Path(__file__).resolve().parents[3] / 'game/assets/ui'
navy, cream, gold = '#0f1a3a', '#fff5da', '#f5b800'
# Hand-cut single-line key legends in a 6 by 10 grid. No system fonts.
letters = {
 'A':'M0 10L3 0 6 10M1 7H5','B':'M0 0V10H4Q8 8 4 5Q8 2 4 0ZM0 5H4',
 'C':'M6 1Q0 -2 0 5T6 9','D':'M0 0V10Q6 10 6 5T0 0',
 'E':'M6 0H0V10H6M0 5H5','F':'M6 0H0V10M0 5H5','H':'M0 0V10M6 0V10M0 5H6',
 'I':'M1 0H5M3 0V10M1 10H5','L':'M0 0V10H6','P':'M0 10V0H3Q6 0 6 3T3 6H0',
 'Q':'M3 0Q0 0 0 5T3 10T6 5T3 0M4 7L7 11',
 'R':'M0 10V0H3Q6 0 6 3T3 6H0M3 6L6 10',
 'S':'M6 1Q1 -2 0 2Q-1 4 3 5T6 8Q5 12 0 9',
 'T':'M0 0H6M3 0V10','W':'M0 0L1 10 3 5 5 10 6 0',
 '1':'M1 2L4 0V10M1 10H6','2':'M0 2Q1 0 3 0Q7 0 6 4L0 10H6',
 '3':'M0 0H6L2 5Q6 4 6 7Q6 11 0 10','4':'M5 10V0L0 7H6'
}


def cap(key, down):
    color = gold if down else cream
    dy = 7 if down else 0
    if key.startswith('mouse'):
        left = key=='mouse_left'
        wheel = key=='mouse_wheel'
        icon = '<rect x="30" y="10" width="68" height="99" rx="33" fill="'+cream+'" stroke="'+navy+'" stroke-width="8"/>'
        if not wheel:
            flip = '' if left else ' transform="translate(128 0) scale(-1 1)"'
            icon += f'<path{flip} d="M34 54V43Q35 17 61 14V54Z" fill="{color if down else gold}"/>'
        icon += f'<path d="M33 56H95M64 13V55" stroke="{navy}" stroke-width="6"/>'
        icon += f'<rect x="55" y="24" width="18" height="26" rx="8" stroke="{navy}" stroke-width="5" fill="{gold if wheel else cream}"/>'
        if down:
            icon += f'<path d="M48 70L64 85 80 70" fill="none" stroke="{navy}" stroke-width="7"/>'
        return f'<g transform="translate(0 {dy})">{icon}</g>'
    word = '' if key=='blank' else key.upper()
    wide = len(word)>1
    x,w = (5,118) if wide else (16,96)
    y,h = (27,64) if wide else (13,89)
    art = f'<rect x="{x}" y="{y+12}" width="{w}" height="{h}" rx="15" fill="{navy}"/>'
    art += f'<rect x="{x}" y="{y+dy}" width="{w}" height="{h}" rx="15" fill="{color}" stroke="{navy}" stroke-width="7"/>'
    scale = min(3.3 if wide else 5.1,96/max(1,9*len(word)-3))
    for i,ch in enumerate(word):
        px=64+(9*i-(9*len(word)-3)/2)*scale
        py=y+dy+h/2-5*scale
        art+=f'<path transform="translate({px:.2f} {py:.2f}) scale({scale:.3f})" d="{letters[ch]}" fill="none" stroke="{navy}" stroke-width="1.65" stroke-linejoin="round" stroke-linecap="round"/>'
    return art


keys='w a s d shift ctrl space e f q r tab esc 1 2 3 4 mouse_left mouse_right mouse_wheel blank'.split()
caps={k+('_pressed' if state else ''):cap(k,state) for k in keys for state in (False,True)}
symbols={
 'phase':('9d4edd','M37 90V55C37 19 91 19 91 55V91L77 79 64 92 50 79ZM53 53V61M75 53V61'),
 'shrink':('3a86ff','M30 30L55 55M32 55H55V32M98 98L73 73M73 96V73H96'),
 'grow':('e63946','M56 72L29 99M29 74V99H54M72 56L99 29M74 29H99V54'),
 'swap':('fb8500','M29 46H98L81 29M99 82H30L47 99'),
 'stretch':('52b788','M22 64H106M40 44L22 64 40 84M88 44L106 64 88 84M64 44V84'),
 'doodle':('f5b800','M31 96L38 74 83 29 99 45 54 90ZM73 39L89 55M39 73L55 89M67 96Q82 84 98 93')
}
powers={}
for key,(hexcode,path) in symbols.items():
    art=f'<path d="M29 6H99L122 29V99L99 122H29L6 99V29Z" fill="#{hexcode}" stroke="{navy}" stroke-width="9"/>'
    for stroke,width in [(cream,17),(navy,10)]:
        art+=f'<path d="{path}" fill="none" stroke="{stroke}" stroke-width="{width}" stroke-linejoin="round" stroke-linecap="round"/>'
    powers[key]=art
powers['empty_slot']=f'<rect x="9" y="9" width="110" height="110" rx="25" fill="{navy}" fill-opacity=".65" stroke="{cream}" stroke-width="6"/><path d="M42 64H86" stroke="{cream}" stroke-width="9"/>'
powers['cooldown_ring']=f'<circle cx="64" cy="64" r="53" fill="none" stroke="{navy}" stroke-width="16"/><path d="M64 11A53 53 0 1 1 11 64" fill="none" stroke="{cream}" stroke-width="10" stroke-linecap="round"/>'

lines=['# CAPERS HUD art','', 'All pairs are transparent 128 × 128 SVG and PNG. Use one format per control.',
       'Navy #0f1a3a, cream #fff5da, gold #f5b800, red #e63946. Power fills follow game/player/power_gauntlet.gd.',
       'Use unmodified names at rest and _pressed while held. The cooldown arc is a static overlay.',
       'Regenerate with python tools/art/hud_kit/generate.py then godot --headless --path game --script ../tools/art/hud_kit/export.gd.',
       '', '| SVG · 128 × 128 | PNG · 128 × 128 | Display size |','|---|---|---|']
for folder,items,size in [('keycaps',caps,48),('powers',powers,24),('pings',pings,64),('portraits',portraits,56)]:
    (root/folder).mkdir(parents=True,exist_ok=True)
    for key,markup in sorted(items.items()):
        stem=f'{folder}/{key}'
        svg=f'<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128" viewBox="0 0 128 128">{markup}</svg>'
        (root/(stem+'.svg')).write_text(svg+'\n',encoding='utf8')
        lines.append(f'| {stem}.svg | {stem}.png | {size} px |')
(root/'README.md').write_text('\n'.join(lines)+'\n',encoding='utf8')

