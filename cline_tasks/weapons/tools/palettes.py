"""Element palettes: materials for icons/minions and ramps for effects."""
import sys
sys.path.insert(0, '/home/claude/pack/art_tools')
from pixr import MATS, Mat
import mats  # noqa
from mats import add
import fx

def emis(name, ramp):
    MATS[name] = Mat(ramp, emissive=True)

# metals
add('ice_blade', '#9ad8f4', 'gem', ramp=['#1c3a5e', '#2e6a96', '#5aa4cc', '#9ad8f4', '#d4f2ff', '#ffffff'])
add('stormsteel', '#7a9ac8', 'metal', ramp=['#141c34', '#26365e', '#3e5a92', '#6a8ac4', '#a8c4ec', '#eef6ff'])
add('bloodsteel', '#b8283c', 'metal', ramp=['#1e0408', '#460a14', '#7a1424', '#b42a3c', '#e8606e', '#ffd0d4'])
add('tidesteel', '#2aa8a0', 'metal', ramp=['#04201e', '#0a4440', '#14706a', '#26a49a', '#6ad8c8', '#d8fff4'])
add('holysteel', '#f0e0a0', 'metal', ramp=['#4a3a1a', '#8a7038', '#c8a85a', '#ecd48a', '#fff4c8', '#ffffff'])
add('bonesteel', '#d8ccb0', 'soft', ramp=['#3a3228', '#6a5e4c', '#9a8c72', '#c8b898', '#ece2c8', '#fffaf0'])
add('vine', '#4a8a2a', 'matte', noise=0.12, ramp=['#0c200a', '#1a3e14', '#2c6020', '#46882e', '#6eb046', '#a8d870'])
# glows
emis('ember_core', ['#7a1a08', '#c43a10', '#f07a1c', '#ffb43a', '#ffe27a', '#fffbe0'])
emis('storm', ['#1a2a5a', '#2a50a8', '#4a8ae8', '#8ac4ff', '#d4f0ff', '#ffffff'])
emis('voidglow', ['#1a0830', '#3c1270', '#6a2ac0', '#a070ff', '#d8c0ff', '#ffffff'])
emis('sporeglow', ['#203a10', '#3a6a1a', '#6aa82a', '#a8e04a', '#e0ff9a', '#fbffe0'])
emis('honeyglow', ['#5a2a04', '#a05a08', '#e0901a', '#ffc03a', '#ffe48a', '#fff8d8'])
emis('frostglow', ['#1c3a6e', '#2e6aaa', '#5aa4dc', '#9ad8f4', '#d4f2ff', '#ffffff'])
emis('leafglow', ['#103a10', '#1e6a1e', '#3a9a2a', '#6ac83a', '#b0f070', '#f0ffd0'])
emis('crystalglow', ['#0f2c48', '#1d5a84', '#2f8fbf', '#5fc4e8', '#a6ecff', '#f2fdff'])
emis('soulglow', ['#0e2a24', '#1a5a46', '#2a9a6e', '#5ad8a0', '#b0ffd8', '#f0fff8'])
emis('holyglow', ['#5a4a18', '#a88a2a', '#e8c84a', '#fff08a', '#fffac8', '#ffffff'])
emis('bloodglow', ['#2a0408', '#5a0a14', '#9a1428', '#d8304a', '#ff7a8a', '#ffd8de'])
emis('tideglow', ['#06283a', '#0c5068', '#1a8a9a', '#3ac8c0', '#9af0e0', '#eafffa'])

fx.RAMPS.update({
    'light': ['#5a4a18', '#a88a2a', '#e8c84a', '#fff08a', '#fffac8', '#ffffff'],
    'blood': ['#2a0408', '#5a0a14', '#9a1428', '#d8304a', '#ff7a8a', '#ffd8de'],
    'tide':  ['#06283a', '#0c5068', '#1a8a9a', '#3ac8c0', '#9af0e0', '#eafffa'],
    'soul':  ['#0e2a24', '#1a5a46', '#2a9a6e', '#5ad8a0', '#b0ffd8', '#f0fff8'],
})

# m blade metal, h handle wood, w grip wrap, t trim metal, g gem, e glow, fx effect ramp, liq soft body (minions)
PAL = {
    'fire':    dict(m='emberite',  h='ashwood',    w='leather',     t='obsidian', g='ruby',       e='ember_core',  fx='fire',    body='lava_l',     body2='basalt'),
    'frost':   dict(m='ice_blade', h='darkwood',   w='cloth_blue',  t='silver',   g='sapphire',   e='frostglow',   fx='frost',   body='ice',        body2='snow'),
    'storm':   dict(m='stormsteel',h='darkwood',   w='cloth_blue',  t='gold',     g='aquamarine', e='storm',       fx='storm',   body='stormsteel', body2='cloth_blue'),
    'void':    dict(m='vortexium', h='obsidian',   w='cloth_purple',t='gold',     g='amethyst',   e='voidglow',    fx='void',    body='vortexium',  body2='onyx'),
    'nature':  dict(m='livingwood',h='wood',       w='leaf',        t='gold',     g='emerald',    e='leafglow',    fx='nature',  body='slime',      body2='leaf'),
    'spore':   dict(m='sporesteel',h='fungalwood', w='moss',        t='silver',   g='jade',       e='sporeglow',   fx='spore',   body='fungus_cap', body2='mush_stem'),
    'crystal': dict(m='crystal',   h='silver',     w='cloth_teal',  t='silver',   g='diamond',    e='crystalglow', fx='crystal', body='crystal',    body2='marble'),
    'honey':   dict(m='gold',      h='wood',       w='cloth_yellow',t='gold',     g='amber',      e='honeyglow',   fx='honey',   body='honey',      body2='cloth_black'),
    'bone':    dict(m='bonesteel', h='darkwood',   w='leather',     t='iron',     g='onyx',       e='soulglow',    fx='soul',    body='bone_m',     body2='cloth_black'),
    'light':   dict(m='holysteel', h='marble',     w='cloth_white', t='gold',     g='topaz',      e='holyglow',    fx='light',   body='holysteel',  body2='cloth_white'),
    'blood':   dict(m='bloodsteel',h='darkwood',   w='cloth_black', t='iron',     g='ruby',       e='bloodglow',   fx='blood',   body='meat_raw',   body2='cloth_black'),
    'tide':    dict(m='tidesteel', h='darkwood',   w='cloth_teal',  t='silver',   g='aquamarine', e='tideglow',    fx='tide',    body='water',      body2='shell'),
}
ELEMENTS = list(PAL)
