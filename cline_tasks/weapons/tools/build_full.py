import os, json, shutil
from PIL import Image
import palettes, fx, parts_full as PF
from catalog_full import build

OUT = 'out/weapons'
shutil.rmtree(OUT, ignore_errors=True); os.makedirs(OUT)
cache = {}


def C(key, fn):
    if key not in cache: cache[key] = fn()
    return cache[key]


def put(w, name, frames, fps=14, loop=False):
    d = f'{OUT}/{w["cls"]}/{w["id"]}'; os.makedirs(d, exist_ok=True)
    if isinstance(frames, Image.Image):
        frames.save(f'{d}/{name}.png')
        w['sprites'][name] = dict(file=f'{w["cls"]}/{w["id"]}/{name}.png', w=frames.width, h=frames.height, frames=1)
        return
    fx.save_sheet(frames, f'{d}/{name}.png')
    w['sprites'][name] = dict(file=f'{w["cls"]}/{w["id"]}/{name}.png', w=frames[0].width, h=frames[0].height, frames=len(frames), fps=fps, loop=loop)


ws = build()
for w in ws:
    el, X, rig = w['element'], w['fx'], w['rig']
    P = dict(palettes.PAL[el]); P['el'] = el
    w['sprites'] = {}
    put(w, 'icon', w['_fn'](P, w['tier']))
    k = rig['kind']
    boom = rig.get('boom')
    if k in ('swing', 'slam'):
        if rig.get('big'):
            put(w, 'swing_fx', C(('slashB', X), lambda: fx.slash(X, extra=fx.ember_slash_extra(X), r_in=12, r_out=31, trail=130)), 16)
        elif rig.get('double'):
            put(w, 'swing_fx', C(('slashK', X), lambda: fx.slash(X, extra=fx.ember_slash_extra(X), r_in=19, r_out=30, trail=150)), 20)
        else:
            put(w, 'swing_fx', C(('slash', X), lambda: fx.slash(X, extra=fx.ember_slash_extra(X))), 18)
        if k == 'slam': put(w, 'slam_fx', C(('shock', X), lambda: fx.shockwave2(X)), 14)
        if rig.get('proj'): put(w, 'projectile', C(('cres', X), lambda: fx.crescent(X)), 12, True)
    elif k == 'thrust':
        put(w, 'thrust_fx', C(('thrust', X, rig.get('short')), lambda: fx.thrust(X, 5, 44 if rig.get('short') else 64, 24)), 20)
    elif k == 'throw':
        put(w, 'trail_fx', C(('spark', X), lambda: fx.sparkle(X)), 14)
    elif k == 'shoot':
        pj = rig['proj']
        put(w, 'projectile', {'arrow': PF.arrow, 'bolt': PF.bolt, 'bullet': PF.bullet, 'pellet': PF.pellet, 'rocket': PF.rocket, 'knife': PF.knife}[pj](P))
        if rig.get('muzzle_fx'): put(w, 'muzzle_fx', C(('muz', X, pj), lambda: PF.muzzle(X, big=1.4 if pj == 'pellet' else 1.0, w=24 if pj == 'pellet' else 20)), 24)
        if rig.get('exhaust'): put(w, 'exhaust_fx', C('exh', PF.exhaust), 18, True)
        if rig.get('trail'): put(w, 'trail_fx', C(('puff', X) if pj == 'rocket' else ('spark', X), (lambda: fx.trail_puff('smoke')) if pj == 'rocket' else (lambda: fx.sparkle(X))), 14)
    elif k in ('cast', 'beam', 'nova', 'meteor', 'rain', 'erupt', 'cloud', 'radial'):
        put(w, 'cast_fx', C(('cast', X), lambda: fx.cast(X)), 16)
        if k == 'cast':
            pj = rig['proj']
            fr = {'comet': lambda: fx.comet(X), 'orb': lambda: fx.orb(X, 4, 12, 3.4, sparkle=False), 'bigorb': lambda: fx.orb(X, 6, 24, 6.5),
                  'shard': lambda: fx.shard(X), 'wave': lambda: fx.wave(X)}[pj]
            put(w, 'projectile', C((pj, X), fr), 12, True)
        elif k == 'beam':
            put(w, 'beam_fx', C(('beam', X), (lambda: fx.lightning()) if X == 'storm' else (lambda: fx.beam(X))), 20, True)
        elif k == 'nova':
            put(w, 'nova_fx', C(('nova', X), lambda: fx.nova(X)), 14, True)
        elif k == 'meteor':
            put(w, 'projectile', C(('meteor', X), lambda: fx.comet(X, 4, 28)), 12, True)
            boom = True
        elif k == 'rain':
            put(w, 'projectile', C(('drop', X), lambda: fx.drop(X)), 12, True)
        elif k == 'erupt':
            put(w, 'erupt_fx', C(('pillar', X), lambda: fx.pillar(X)), 14)
        elif k == 'cloud':
            put(w, 'cloud_fx', C(('cloud', X), lambda: fx.cloud(X)), 8)
        elif k == 'radial':
            put(w, 'projectile', C(('shard', X), lambda: fx.shard(X)), 14, True)
    elif k == 'summon':
        put(w, 'cast_fx', C(('portal', X), lambda: PF.summon_portal(X)), 14)
        mfn, mode = PF.MINIONS[rig['minion']]
        rig['mode'] = mode
        put(w, 'minion', mfn(P), {'hop': 10, 'float': 12, 'fly': 16, 'dash': 12, 'crawl': 12, 'sentry': 8}[mode], True)
        pj = rig.get('proj')
        if pj:
            fr = {'orb': lambda: fx.orb(X, 4, 10, 2.6, sparkle=False), 'comet': lambda: fx.comet(X, 4, 14), 'shard': lambda: fx.shard(X)}.get(pj)
            if pj == 'bullet': put(w, 'projectile', PF.bullet(P))
            else: put(w, 'projectile', C(('s' + pj, X), fr), 12, True)
    elif k == 'whip':
        hnd, seg, tip = PF.whip_parts(P, rig['whip'])
        put(w, 'whip_handle', hnd); put(w, 'whip_segment', seg); put(w, 'whip_tip', tip)
    # hit effect
    if boom:
        put(w, 'hit_fx', C(('exp', X), lambda: fx.explosion(X, 8, 48, 'b')), 16)
    elif k in ('thrust',):
        put(w, 'hit_fx', C(('hits', X), lambda: fx.burst(X, 5, 20, rays=4, ring=False, parts=5, seed='t')), 18)
    else:
        put(w, 'hit_fx', C(('hit', X), lambda: fx.burst(X, 6, 24, seed='h')), 16)
    print(w['id'], flush=True) if len(cache) % 40 == 0 else None

cat = []
for w in ws:
    d = {k: v for k, v in w.items() if k != '_fn'}
    cat.append(d)
json.dump(cat, open('out/weapons/weapons_catalog.json', 'w'), indent=1)
n = sum(len(w['sprites']) for w in ws)
print('weapons', len(ws), 'files', n)
