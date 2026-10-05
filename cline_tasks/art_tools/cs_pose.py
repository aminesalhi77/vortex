"""cs_pose — the shared skeleton and the 16 animations (task 15b, doc §7.1).

One skeleton per gender x build (all races share it, so all races share
anchors: doc §6.2). Poses are generated, not keyed by hand, so a frame count or
a timing can change in one place. Coordinates are frame pixels: 48 x 72, origin
(24, 72) = feet bottom-centre, facing right (+x is forward).
"""
import math
from dataclasses import dataclass, field

FRAME_W, FRAME_H = 48, 72
CANON_HIP = (24.0, 43.0)

# The animation table (doc §7.1). strips: "lu" = lower + upper, "u" = upper only.
# height: "band" = the height option stretches the thigh-shin band, "none" = not
# (bodies on the ground or rolling are drawn at canonical height).
ANIMS = [
    # name, frames, strips, driver, tier, fps, height, loop
    ("idle", 4, "lu", "time", 1, 4.0, "band", True),
    ("walk", 8, "lu", "distance:15", 1, 10.0, "band", True),
    ("jump", 2, "lu", "phase", 1, 8.0, "band", False),
    ("fall", 2, "lu", "time", 1, 6.0, "band", True),
    ("crawl", 6, "lu", "distance:8", 1, 9.0, "none", True),
    ("swing", 4, "u", "progress", 1, 12.0, "band", False),
    ("run", 8, "lu", "distance:19", 2, 14.0, "band", True),
    ("land", 2, "lu", "time", 2, 20.0, "band", False),
    ("dodge", 6, "lu", "time", 2, 18.75, "none", False),
    ("hurt", 2, "lu", "time", 2, 10.0, "band", False),
    ("die", 6, "lu", "time", 2, 8.0, "none", False),
    ("thrust", 3, "u", "progress", 2, 10.0, "band", False),
    ("aim", 3, "u", "angle", 2, 0.0, "band", False),
    ("cast", 3, "u", "phase", 2, 8.0, "band", False),
    ("climb", 4, "lu", "distance:10", 3, 8.0, "band", True),
    ("swim", 6, "lu", "time", 3, 8.0, "none", True),
]
FALLBACK = {"run": "walk", "land": "idle", "dodge": "crawl", "thrust": "swing", "aim": "swing",
            "cast": "swing", "swim": "fall", "climb": "idle"}
TIER_OF = {a[0]: a[4] for a in ANIMS}


def lower_anims():
    return [a for a in ANIMS if "l" in a[2]]


def upper_anims():
    return ANIMS


def frame_offsets(kind):
    """{anim: first frame index in the strip} for kind 'lower' or 'upper'."""
    out, i = {}, 0
    for a in (lower_anims() if kind == "lower" else upper_anims()):
        out[a[0]] = i
        i += a[1]
    return out, i


# ------------------------------------------------------------------ skeleton
LT, LS = 12.2, 11.6         # thigh, shin
LU, LF = 9.0, 8.5           # upper arm, forearm


@dataclass
class Pose:
    pelvis: tuple = CANON_HIP
    lean: float = 0.0               # torso angle, + = forward
    thigh_f: float = 0.0            # from vertical-down, + = forward
    knee_f: float = 0.0             # + = shin swings back
    foot_f: float = 0.0             # toe pitch, + = toe down
    thigh_b: float = 0.0
    knee_b: float = 0.0
    foot_b: float = 0.0
    arm_f: float = 0.0              # shoulder, + = forward
    elbow_f: float = 0.15           # + = forearm forward
    arm_b: float = 0.0
    elbow_b: float = 0.15
    head_dx: float = 0.0
    head_dy: float = 0.0
    head_tilt: float = 0.0
    head_rot: int = 0               # quarter turns for head-space art (die, dodge)
    chest_rise: float = 0.0         # breath
    rot: float = 0.0                # whole-body rotation (dodge roll, die)
    rot_pivot: object = (24.0, 56.0)
    fist_f: bool = True
    eyes: str = "open"
    mouth: str = "neutral"
    sway: str = "rest"              # hair / neckwear sway variant
    ground_lock: bool = True        # drop the pelvis so the lowest foot touches the ground


def _rot(p, c, a):
    if not a:
        return p
    ca, sa = math.cos(a), math.sin(a)
    x, y = p[0] - c[0], p[1] - c[1]
    return (c[0] + x * ca - y * sa, c[1] + x * sa + y * ca)


def _limb(origin, a, l):
    # angle from straight down, + = forward (+x)
    return (origin[0] + l * math.sin(a), origin[1] + l * math.cos(a))


@dataclass
class Skeleton:
    j: dict = field(default_factory=dict)
    pose: Pose = None


def solve(p, fit=None):
    """Pose -> joint positions (frame px). fit = Fit for proportion tweaks."""
    j = {}
    px, py = p.pelvis
    lean = p.lean
    up = (math.sin(lean), -math.cos(lean))          # spine direction (toward the head)
    fwd = (math.cos(lean), math.sin(lean))
    def along(base, d_up, d_fwd):
        return (base[0] + up[0] * d_up + fwd[0] * d_fwd, base[1] + up[1] * d_up + fwd[1] * d_fwd)
    pel = (px, py)
    j["pelvis"] = pel
    j["waist"] = along(pel, 6.0, 0.1)
    j["chest"] = along(pel, 13.5 + p.chest_rise, 0.4)
    j["neck"] = along(pel, 19.5 + p.chest_rise, 0.9)
    j["head"] = along(pel, 22.3 + p.chest_rise, 1.4)
    j["head"] = (j["head"][0] + p.head_dx, j["head"][1] + p.head_dy)
    j["back"] = along(pel, 15.0 + p.chest_rise, -4.5)
    sh = along(pel, 17.3 + p.chest_rise, 0.2)
    j["shoulder_f"] = (sh[0] + 0.8, sh[1])
    j["shoulder_b"] = (sh[0] - 1.0, sh[1])
    # legs hang from the hips (world vertical), not from the torso
    j["hip_f"] = (px + 1.1, py + 1.0)
    j["hip_b"] = (px - 1.1, py + 1.0)
    for s in ("f", "b"):
        th = getattr(p, "thigh_" + s)
        kn = getattr(p, "knee_" + s)
        knee = _limb(j["hip_" + s], th, LT)
        ankle = _limb(knee, th - kn, LS)
        fa = getattr(p, "foot_" + s)
        # the foot points forward, perpendicular-ish to the shin
        sh_a = th - kn
        toe_dir = (math.cos(sh_a + fa), -math.sin(sh_a + fa)) if False else (math.cos(-sh_a + fa), math.sin(-sh_a + fa))
        j["knee_" + s] = knee
        j["ankle_" + s] = ankle
        j["heel_" + s] = (ankle[0] - 1.0 * toe_dir[0] + 0.9 * math.sin(sh_a), ankle[1] - 1.0 * toe_dir[1] + 2.0 * math.cos(sh_a))
        j["toe_" + s] = (ankle[0] + 4.6 * toe_dir[0] + 0.7 * math.sin(sh_a), ankle[1] + 4.6 * toe_dir[1] + 2.3 * math.cos(sh_a))
    arm_len = 1.0 if fit is None else fit.arm_scale
    for s in ("f", "b"):
        a = getattr(p, "arm_" + s) + lean * 0.6
        e = getattr(p, "elbow_" + s)
        elbow = _limb(j["shoulder_" + s], a, LU * arm_len)
        wrist = _limb(elbow, a + e, LF * arm_len)
        hand = _limb(wrist, a + e, 1.9)
        j["elbow_" + s] = elbow
        j["wrist_" + s] = wrist
        j["hand_" + s] = hand
    if p.rot:
        piv = p.rot_pivot
        if piv is None:     # spin about the middle of the body (dodge roll)
            piv = ((j["pelvis"][0] + j["neck"][0]) / 2, (j["pelvis"][1] + j["neck"][1]) / 2)
        for k in list(j):
            j[k] = _rot(j[k], piv, p.rot)
    if p.ground_lock and not p.rot:
        low = max(j["heel_f"][1], j["heel_b"][1], j["toe_f"][1], j["toe_b"][1])
        dy = 70.2 - low
        if abs(dy) > 0.01:
            for k in j:
                j[k] = (j[k][0], j[k][1] + dy)
    _fit_frame(j, p)
    return Skeleton(j, p)


def _fit_frame(j, p):
    """Keep every frame inside the 48 x 72 canvas (rolls and falls rotate the body
    about a point, which can carry the head or a hand out of the frame); rotated
    bodies rest on the ground."""
    hx, hy = j["head"]
    off = [(-1.0, -9.0), (9.0, -1.0), (1.0, 9.0), (-9.0, 1.0)][p.head_rot % 4]
    pts = [(x, y, 2.8) for (x, y) in j.values()] + [(hx + off[0], hy + off[1], 9.5)]
    minx = min(x - r for x, y, r in pts)
    maxx = max(x + r for x, y, r in pts)
    miny = min(y - r for x, y, r in pts)
    maxy = max(y + r for x, y, r in pts)
    dx = dy = 0.0
    if maxx - minx > 47.0:
        dx = 24.0 - (minx + maxx) / 2.0         # too wide: centre it (probes catch this)
    elif minx < 0.5:
        dx = 0.5 - minx
    elif maxx > 47.5:
        dx = 47.5 - maxx
    if not p.rot and not p.ground_lock and maxy > 71.0:
        dy = 71.0 - maxy
    if p.rot:
        feet = max(y for k, (x, y) in j.items() if k.startswith(("heel", "toe", "knee", "ankle", "hand", "pelvis")))
        dy = 70.4 - max(maxy - 1.0, feet + 1.4)
    if miny + dy < 0.5:
        dy = 0.5 - miny
    if dx or dy:
        for k in j:
            j[k] = (j[k][0] + dx, j[k][1] + dy)


# ------------------------------------------------------------------ the 16 animations
def _walk(i, n, amp_leg, amp_arm, knee_amp, bob, lean=0.0, elbow=0.2, run=False):
    ph = i / n * 2 * math.pi
    s, c = math.sin(ph), math.cos(ph)
    p = Pose()
    p.thigh_f = amp_leg * s
    p.thigh_b = -amp_leg * s
    # the leg swinging forward lifts its foot by bending the knee
    p.knee_f = 0.08 + knee_amp * max(0.0, c) ** 1.2
    p.knee_b = 0.08 + knee_amp * max(0.0, -c) ** 1.2
    if run:
        p.knee_f += 0.35 * max(0.0, -s)
        p.knee_b += 0.35 * max(0.0, s)
        p.ground_lock = False
        p.pelvis = (CANON_HIP[0] + 1.0, CANON_HIP[1] + 1.5 - bob * abs(c))
    else:
        p.ground_lock = True
    p.foot_f = -0.15 * s
    p.foot_b = 0.15 * s
    p.arm_f = -amp_arm * s
    p.arm_b = amp_arm * s
    p.elbow_f = elbow + 0.15 * max(0.0, -s)
    p.elbow_b = elbow + 0.15 * max(0.0, s)
    p.lean = lean
    p.sway = "trail"
    return p


def anim_pose(anim, i):
    """Pose for frame i of an animation."""
    p = Pose()
    if anim == "idle":
        p.chest_rise = 1.0 if i in (1, 2) else 0.0       # doc §7.2: 1 px rise on frames 2-3
        p.arm_f, p.arm_b = 0.06, -0.04
        p.elbow_f, p.elbow_b = 0.18, 0.12
        p.thigh_f, p.thigh_b = 0.05, -0.04
        p.knee_f, p.knee_b = 0.04, 0.04
        p.head_dy = 0.0
        p.eyes = "open"
    elif anim == "walk":
        p = _walk(i, 8, 0.42, 0.38, 0.55, 1.0)
    elif anim == "run":
        p = _walk(i, 8, 0.68, 0.75, 1.15, 1.6, lean=0.22, elbow=1.25, run=True)
    elif anim == "jump":
        if i == 0:      # takeoff: crouch, arms back
            p.pelvis = (24.0, 46.0)
            p.thigh_f, p.knee_f, p.thigh_b, p.knee_b = 0.55, 1.0, 0.25, 0.9
            p.arm_f, p.arm_b, p.elbow_f, p.elbow_b = -0.6, -0.4, 0.4, 0.3
            p.lean = 0.25
        else:           # rise: front knee up, arms up
            p.ground_lock = False
            p.pelvis = (24.0, 40.0)
            p.thigh_f, p.knee_f, p.thigh_b, p.knee_b = 0.95, 1.5, -0.15, 0.55
            p.foot_f = 0.3
            p.arm_f, p.arm_b, p.elbow_f, p.elbow_b = 2.4, 2.0, 0.3, 0.4
            p.sway = "trail"
    elif anim == "fall":
        p.ground_lock = False
        p.pelvis = (24.0, 41.0 + i * 0.5)
        p.thigh_f, p.knee_f, p.thigh_b, p.knee_b = 0.3, 0.5, -0.2, 0.25 + 0.15 * i
        p.foot_f, p.foot_b = 0.35, 0.3
        p.arm_f, p.arm_b = 2.2 - 0.15 * i, 1.9 + 0.1 * i
        p.elbow_f, p.elbow_b = 0.5, 0.6
        p.sway = "trail"
    elif anim == "crawl":
        ph = i / 6 * 2 * math.pi
        s = math.sin(ph)
        p.ground_lock = False
        p.lean = 1.32
        p.pelvis = (20.8, 56.2 - 0.5 * abs(s))
        p.thigh_f, p.thigh_b = 0.05 + 0.32 * s, 0.05 - 0.32 * s
        p.knee_f, p.knee_b = 1.3 + 0.1 * s, 1.3 - 0.1 * s
        p.foot_f = p.foot_b = 1.2
        p.arm_f, p.arm_b = -1.32 + 0.35 * s, -1.32 - 0.35 * s
        p.elbow_f, p.elbow_b = 0.1, 0.1
        p.head_dx, p.head_dy = 1.0, -1.5
        p.head_tilt = -0.2
    elif anim == "swing":
        # frame i shows the arm at swing progress (i + 0.5) / 4 of SWING_FROM -> SWING_TO
        k = (i + 0.5) / 4.0
        a = 3.35 + (0.95 - 3.35) * k
        p.arm_f, p.elbow_f = a, 0.15 if i < 3 else 0.05
        p.arm_b, p.elbow_b = -0.35 + 0.5 * k, 0.6
        p.lean = -0.06 + 0.18 * k
        p.head_dx = 0.4 * k
    elif anim == "land":
        k = 1.0 if i == 0 else 0.45
        p.pelvis = (24.0, 43.0 + 5.0 * k)
        p.thigh_f, p.knee_f = 0.6 * k, 1.2 * k
        p.thigh_b, p.knee_b = 0.35 * k, 1.05 * k
        p.lean = 0.3 * k
        p.arm_f, p.arm_b = 0.5 * k, 0.3 * k
        p.elbow_f = p.elbow_b = 0.4
        p.sway = "swing"
    elif anim == "dodge":
        # crouch -> tucked roll through a full turn -> rise
        tuck = Pose(pelvis=(24.0, 56.0), lean=1.15, thigh_f=2.15, knee_f=2.6, thigh_b=2.0, knee_b=2.55,
                    arm_f=1.6, elbow_f=1.5, arm_b=1.4, elbow_b=1.4, ground_lock=False, eyes="closed",
                    head_dx=-1.0, head_dy=2.0)
        if i == 0:
            p = Pose(pelvis=(24.0, 49.0), lean=0.5, thigh_f=0.9, knee_f=1.4, thigh_b=0.5, knee_b=1.3,
                     arm_f=0.6, elbow_f=0.8, arm_b=0.3, elbow_b=0.7)
        elif i == 5:
            p = Pose(pelvis=(24.0, 47.0), lean=0.35, thigh_f=0.7, knee_f=1.2, thigh_b=0.3, knee_b=1.0,
                     arm_f=0.4, elbow_f=0.6, arm_b=0.2, elbow_b=0.5)
        else:
            p = tuck
            p.rot = (i) * math.pi / 2.0
            p.rot_pivot = None
            p.head_rot = i % 4
        p.mouth = "open" if i == 1 else "neutral"
        p.eyes = "open" if i in (0, 5) else "closed"
        p.sway = "trail"
    elif anim == "hurt":
        k = 1.0 if i == 0 else 0.5
        p.lean = -0.28 * k
        p.head_dx, p.head_dy = -1.4 * k, 0.4 * k
        p.arm_f, p.arm_b = 0.7 * k, 0.5 * k
        p.elbow_f, p.elbow_b = 0.9, 0.8
        p.thigh_f, p.knee_f = 0.15, 0.2
        p.thigh_b, p.knee_b = -0.2, 0.15
        p.eyes, p.mouth = "closed", "grimace"
        p.sway = "swing"
    elif anim == "die":
        p.eyes, p.mouth = "closed", "grimace"
        if i == 0:
            p.lean, p.head_dx = -0.25, -1.2
            p.arm_f, p.arm_b, p.elbow_f = 0.6, 0.5, 0.9
        elif i == 1:     # knees buckle
            p.pelvis = (24.0, 53.0)
            p.thigh_f, p.knee_f, p.thigh_b, p.knee_b = 1.25, 2.6, 1.15, 2.55
            p.foot_f = p.foot_b = 1.3
            p.lean = 0.25
            p.arm_f, p.arm_b, p.elbow_f, p.elbow_b = 0.1, 0.0, 0.3, 0.2
            p.ground_lock = False
        elif i == 2:     # slump forward on the knees
            p.pelvis = (23.0, 54.5)
            p.thigh_f, p.knee_f, p.thigh_b, p.knee_b = 1.25, 2.65, 1.15, 2.6
            p.foot_f = p.foot_b = 1.3
            p.lean = 0.95
            p.head_dy = 1.0
            p.arm_f, p.arm_b, p.elbow_f, p.elbow_b = -0.3, -0.4, 0.2, 0.2
            p.ground_lock = False
        elif i == 3:     # toppling onto the side
            p = Pose(pelvis=(24.0, 56.0), lean=0.9, thigh_f=1.3, knee_f=2.2, thigh_b=1.2, knee_b=2.1,
                     arm_f=0.2, elbow_f=0.6, arm_b=0.0, elbow_b=0.5, ground_lock=False,
                     rot=0.75, rot_pivot=(24.0, 62.0), eyes="closed", mouth="grimace")
        else:            # curled on the ground, head turned 90 degrees (doc §7.1)
            p = Pose(pelvis=(24.0, 57.0), lean=0.75, thigh_f=1.45, knee_f=2.2, thigh_b=1.35, knee_b=2.15,
                     arm_f=0.45, elbow_f=0.9, arm_b=0.3, elbow_b=0.8, ground_lock=False,
                     rot=math.pi / 2, rot_pivot=(27.5, 61.5 + (0.5 if i == 5 else 0.0)), head_rot=1,
                     eyes="closed", mouth="neutral")
    elif anim == "thrust":
        k = [0.0, 0.5, 1.0][i]
        p.arm_f = 1.25 + 0.3 * k
        p.elbow_f = 1.25 * (1 - k) + 0.05
        p.arm_b, p.elbow_b = -0.3 + 0.2 * k, 0.8
        p.lean = -0.05 + 0.2 * k
        p.head_dx = 0.6 * k
    elif anim == "aim":
        a = [2.25, 1.57, 0.95][i]          # up, forward, down
        p.arm_f, p.elbow_f = a, 0.0
        p.arm_b, p.elbow_b = a - 0.15, 1.35
        p.head_dy = [-0.6, 0.0, 0.6][i]
        p.head_tilt = [-0.15, 0.0, 0.12][i]
    elif anim == "cast":
        if i == 0:      # raise
            p.arm_f, p.elbow_f, p.arm_b, p.elbow_b = 1.9, 0.6, 1.5, 0.7
            p.lean = -0.08
        elif i == 1:    # hold while channeling
            p.arm_f, p.elbow_f, p.arm_b, p.elbow_b = 2.6, 0.25, 2.3, 0.4
            p.lean = -0.12
            p.head_dy = -0.5
        else:           # release
            p.arm_f, p.elbow_f, p.arm_b, p.elbow_b = 1.6, 0.0, 0.6, 0.7
            p.lean = 0.12
            p.head_dx = 0.6
    elif anim == "climb":
        ph = i / 4 * 2 * math.pi
        s = math.sin(ph)
        p.arm_f, p.elbow_f = 2.75 + 0.3 * s, 0.35 - 0.3 * s
        p.arm_b, p.elbow_b = 2.75 - 0.3 * s, 0.35 + 0.3 * s
        p.thigh_f, p.knee_f = 0.35 + 0.35 * s, 0.6 + 0.5 * s
        p.thigh_b, p.knee_b = 0.35 - 0.35 * s, 0.6 - 0.5 * s
        p.ground_lock = False
        p.pelvis = (23.0, 44.0)
        p.lean = 0.08
    elif anim == "swim":
        # a diagonal breast-stroke-ish swim: fits the 48 px frame (a flat crawl stroke would not)
        ph = i / 6 * 2 * math.pi
        s, c = math.sin(ph), math.cos(ph)
        p.ground_lock = False
        p.lean = 0.78
        p.pelvis = (19.0, 50.0 + 0.6 * s)
        p.thigh_f, p.knee_f = -0.25 + 0.25 * s, 0.55 + 0.45 * max(0, c)
        p.thigh_b, p.knee_b = -0.25 - 0.25 * s, 0.55 + 0.45 * max(0, -c)
        p.foot_f = p.foot_b = 1.0
        p.arm_f, p.elbow_f = 1.25 + 0.9 * (0.5 + 0.5 * s), 0.85
        p.arm_b, p.elbow_b = 1.25 + 0.9 * (0.5 - 0.5 * s), 0.9
        p.head_dx, p.head_dy = 0.6, -1.0
        p.head_tilt = -0.3
        p.sway = "trail"
    return p


def all_frames(kind):
    """[(anim, i, Pose)] in strip order for 'lower' or 'upper'."""
    out = []
    for a in (lower_anims() if kind == "lower" else upper_anims()):
        for i in range(a[1]):
            out.append((a[0], i, anim_pose(a[0], i)))
    return out
