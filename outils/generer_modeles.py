"""Génère tous les modèles voxel (.vox) et la palette du jeu.

Tu n'as PAS besoin de ce script pour modifier un vaisseau : ouvre directement
les fichiers du dossier modeles/ dans MagicaVoxel (gratuit).
ATTENTION : relancer ce script écrase les .vox du dossier modeles/.

    python outils/generer_modeles.py      (demande : pip install numpy scipy pillow)

Repère : x = largeur, y = longueur (le nez est vers les grands y), z = hauteur.
Couleurs spéciales : 255 = emplacement de tourelle, 254 = réacteur, 253 = roue, 252 = phare, 241-248 = lumières.
"""
import os, struct
import numpy as np
from scipy import ndimage
from PIL import Image

RACINE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
SORTIE = os.path.join(RACINE, "modeles")

PALETTE = """
05060f 0c1024 151a3c 22255a 38307a
4b2468 7c3277 0b2f42 125560 238a86
171c2b 283044 3e4a61 5c6b83 8393a8 aebdc9 d8e4e6 ffffff
0d4a7c 1c86c4 46c8ee b4f7f5
4e2415 8f4219 d6731f f5ad38 ffe795
360c22 741631 bd2839 f2564b ffa088
25162e 3e2443 613a5c 8f5a77
174237 2b7a4c 68c258 c8f28c
28201f 433533 67534b 8e7763 b8a283
5c36c4 9d78f2
""".split()
NOMS = {
    "noir": 1, "nuit": 2, "g0": 11, "g1": 12, "g2": 13, "g3": 14, "g4": 15, "g5": 16, "g6": 17, "blanc": 18,
    "b1": 19, "b2": 20, "b3": 21, "b4": 22, "o0": 23, "o1": 24, "o2": 25, "o3": 26, "o4": 27,
    "r0": 28, "r1": 29, "r2": 30, "r3": 31, "r4": 32, "p0": 33, "p1": 34, "p2": 35, "p3": 36,
    "v1": 37, "v2": 38, "v3": 39, "v4": 40, "k1": 41, "k2": 42, "k3": 43, "k4": 44, "k5": 45,
    "vi1": 46, "vi2": 47, "t1": 8, "t2": 9, "t3": 10,
    # lumières (brillent dans le noir)
    "L_cyan": 241, "L_bleu": 242, "L_orange": 243, "L_jaune": 244, "L_rouge": 245, "L_rose": 246, "L_vert": 247, "L_blanc": 248,
    "PHARE": 252, "ROUE": 253, "REACTEUR": 254, "TOURELLE": 255,
}
LUM = {241: "46c8ee", 242: "1c86c4", 243: "f5ad38", 244: "ffe795", 245: "f2564b", 246: "ffa088", 247: "68c258", 248: "ffffff",
       252: "ffe795", 253: "00ff66", 254: "b4f7f5", 255: "ff00ff"}
C = NOMS


def table_rgba():
    t = np.zeros((256, 4), np.uint8); t[:, 3] = 255
    for i, h in enumerate(PALETTE): t[i, :3] = [int(h[j:j + 2], 16) for j in (0, 2, 4)]
    for i, h in LUM.items(): t[i - 1, :3] = [int(h[j:j + 2], 16) for j in (0, 2, 4)]
    return t


def sauver(nom, V, miroir=False):
    if miroir:                                      # copie la moitié droite sur la moitié gauche
        n = V.shape[0]; V[:n // 2] = V[::-1][:n // 2]
    occ = np.argwhere(V > 0)
    lo, hi = occ.min(0), occ.max(0) + 1
    # on garde la symétrie gauche/droite : même marge des deux côtés
    m = min(lo[0], V.shape[0] - hi[0]); lo[0], hi[0] = m, V.shape[0] - m
    V = V[lo[0]:hi[0], lo[1]:hi[1], lo[2]:hi[2]]
    assert max(V.shape) <= 256, (nom, V.shape)
    p = np.argwhere(V > 0)
    d = np.zeros((len(p), 4), np.uint8); d[:, :3] = p; d[:, 3] = V[tuple(p.T)]
    def bloc(i, c): return i + struct.pack("<II", len(c), 0) + c
    enf = bloc(b"SIZE", struct.pack("<III", *V.shape)) + bloc(b"XYZI", struct.pack("<I", len(p)) + d.tobytes()) + bloc(b"RGBA", table_rgba().tobytes())
    with open(os.path.join(SORTIE, nom + ".vox"), "wb") as f:
        f.write(b"VOX " + struct.pack("<I", 150) + b"MAIN" + struct.pack("<II", 0, len(enf)) + enf)
    print(f"{nom:22s} {V.shape}  {len(p)} voxels")


# ------------------------------------------------------------------ outils de sculpture
def vide(l, L, h): return np.zeros((l, L, h), np.uint8)

def interp(pts):
    a = np.array(pts, float)
    return lambda y: np.interp(y, a[:, 0], a[:, 1])

def coque(V, larg, haut, bas, cz, chanfrein=1.45, puiss=None, coul=1):
    """Sculpte une coque : demi-largeur, hauteur et profondeur en fonction de y."""
    nx, ny, nz = V.shape
    cx = (nx - 1) / 2
    x, z = np.meshgrid(np.arange(nx) - cx, np.arange(nz) - cz, indexing="ij")
    for y in range(ny):
        w, t, b = larg(y), haut(y), bas(y)
        if w <= 0: continue
        h = np.where(z >= 0, max(t, .01), max(b, .01))
        ax, az = np.abs(x) / w, np.abs(z) / h
        ok = (ax ** puiss + az ** puiss <= 1) if puiss else ((ax <= 1) & (az <= 1) & (ax + az <= chanfrein))
        V[:, y, :][ok] = coul

def boite(V, x, y, z, coul, miroir=True):
    """x,y,z = (début, fin exclue). x compté depuis l'axe central si miroir."""
    nx = V.shape[0]
    if miroir:
        c = nx // 2; imp = nx % 2
        V[c + x[0]:c + x[1], y[0]:y[1], z[0]:z[1]] = coul
        V[c + imp - x[1]:c + imp - x[0], y[0]:y[1], z[0]:z[1]] = coul
    else:
        V[x[0]:x[1], y[0]:y[1], z[0]:z[1]] = coul

def surface(V):
    return (V > 0) & ~ndimage.binary_erosion(V > 0, border_value=0)

def panneaux(V, teintes, rng, pas=(5, 7, 4), ligne=None, masque=None):
    """Habille la coque de plaques de teintes différentes, séparées par des joints sombres."""
    nx, ny, nz = V.shape
    c = nx // 2
    X, Y, Z = np.meshgrid(np.abs(np.arange(nx) - (nx - 1) / 2).astype(int), np.arange(ny), np.arange(nz), indexing="ij")
    dec = (X // pas[0]) * 3
    a, b, d = X // pas[0], (Y + dec) // pas[1], Z // pas[2]
    alea = rng.integers(0, 1 << 30, (64, 64, 64))[a % 64, b % 64, d % 64]
    poids = np.array([teintes[i] for i in range(len(teintes))])
    m = V > 0 if masque is None else masque & (V > 0)
    V[m] = poids[alea % len(poids)][m]
    if ligne:
        j = ((Y + dec) % pas[1] == 0) & (alea % 3 > 0)
        V[m & j] = ligne

def greebles(V, n, teintes, rng, zone, tmax=(4, 5, 2), dessous=False):
    """Pose de petits blocs techniques sur le dessus (ou dessous) de la coque."""
    nx, ny, nz = V.shape
    c = nx // 2
    for _ in range(n):
        y = rng.integers(*zone); x = rng.integers(0, c - 1)
        col = np.nonzero(V[c + x, y])[0]
        if len(col) == 0: continue
        a, b, h = [int(rng.integers(1, t + 1)) for t in tmax]
        z = col.min() if dessous else col.max() + 1
        z0, z1 = (z - h, z) if dessous else (z, z + h)
        if z0 < 0 or z1 > nz or y + b >= ny or c + x + a >= nx: continue
        base = V[c + x:c + x + a, y:y + b, z if dessous else z - 1]
        if (base == 0).any() or (base >= 241).any(): continue
        V[c + x:c + x + a, y:y + b, z0:z1] = int(rng.choice(teintes))

def hublots(V, z, ys, coul, densite, rng, prof=1):
    """Allume des petites fenêtres sur les flancs."""
    nx = V.shape[0]; c = nx // 2
    for y in ys:
        if rng.random() > densite: continue
        col = np.nonzero(V[c:, y, z])[0]
        if len(col): V[c + col.max(), y, z] = coul

def flancs(V, ys, zs, coul):
    """Peint une bande sur le bord extérieur de la coque."""
    nx = V.shape[0]; c = nx // 2
    for y in range(*ys):
        for z in range(*zs):
            col = np.nonzero(V[c:, y, z])[0]
            if len(col): V[c + col.max(), y, z] = coul

def dessus(V, xs, ys, coul):
    """Peint le dessus de la coque (symétrique)."""
    nx = V.shape[0]; c = nx // 2
    for x in range(*xs):
        for y in range(*ys):
            col = np.nonzero(V[c + x, y])[0]
            if len(col): V[c + x, y, col.max()] = coul

def poser_dessus(V, x, y, coul, h=1, paire=True):
    """Pose un voxel spécial (tourelle...) au-dessus de la coque."""
    nx = V.shape[0]; c = nx // 2
    lst = [c + x] + ([nx - 1 - (c + x)] if paire and x else [])
    for xx in lst:
        zz = np.nonzero(V[xx, y])[0].max() + 1
        V[xx, y, zz] = coul

def reacteur(V, x, z, r, y0, prof, tuyere=None, paire=True):
    """Tuyère ronde de rayon r, qui dépasse à l'arrière (petits y)."""
    nx, _, nz = V.shape
    for cx in ([x, nx - 1 - x] if paire else [x]):
        X, Z = np.meshgrid(np.arange(nx) - cx, np.arange(nz) - z, indexing="ij")
        d = np.hypot(X, Z)
        for y in range(y0, y0 + prof):
            V[:, y, :][d <= r + .3] = tuyere or C["g1"]
        V[:, y0, :][d <= r - .7] = 0
        V[:, y0 + 1, :][d <= r - .7] = C["REACTEUR"]


# ------------------------------------------------------------------ flotte du joueur
GRIS = [C["g3"], C["g4"], C["g4"], C["g5"], C["g4"], C["g5"]]

def amiral():
    rng = np.random.default_rng(4)
    V = vide(43, 112, 34); cz = 12
    # coque principale en fer de lance, tranchée centrale, deux nacelles
    coque(V, interp([(7, 9), (12, 13), (48, 14), (62, 10), (88, 7.5), (106, 3.5), (111, 1)]),
          interp([(7, 6), (40, 7), (70, 5), (108, 2)]), interp([(7, 6), (50, 7), (80, 4), (108, 1.5)]), cz, 1.5)
    panneaux(V, GRIS, rng, (5, 8, 4), C["g2"])
    N = vide(43, 112, 34)                                  # nacelles latérales
    X, Z = np.meshgrid(np.arange(43) - 21, np.arange(34) - cz, indexing="ij")
    for y in range(6, 58):
        w = np.interp(y, [6, 12, 46, 57], [3, 4.2, 4.2, 1.5])
        N[:, y, :][(np.abs(np.abs(X) - 17) <= w * .75) & (np.abs(Z) <= w)] = 1
    panneaux(N, [C["g3"], C["g4"], C["g3"]], rng, (4, 6, 3), C["g1"])
    V = np.where(N > 0, N, V)
    boite(V, (10, 18), (20, 26), (cz - 2, cz + 2), C["g2"]); boite(V, (10, 18), (40, 45), (cz - 2, cz + 2), C["g2"])
    flancs(V, (14, 52), (cz - 1, cz + 1), C["b2"])
    # tranchée ventilée au centre
    for y in range(52, 92):
        for x in range(-2, 3):
            col = np.nonzero(V[21 + x, y])[0]
            if len(col): V[21 + x, y, col.max()] = 0; V[21 + x, y, col.max() - 1] = C["g1"] if y % 3 else C["L_cyan"]
    greebles(V, 210, [C["g3"], C["g4"], C["g5"], C["g2"]], rng, (12, 96), (3, 5, 2))
    greebles(V, 90, [C["g2"], C["g3"]], rng, (12, 90), (4, 6, 2), dessous=True)
    # marquages
    dessus(V, (4, 11), (46, 49), C["o2"]); dessus(V, (4, 11), (50, 51), C["o2"]); dessus(V, (0, 5), (98, 102), C["o2"])
    dessus(V, (15, 20), (48, 51), C["o2"])
    # château et passerelle
    boite(V, (0, 7), (14, 40), (18, 21), C["g3"]); boite(V, (0, 6), (16, 38), (21, 23), C["g4"])
    boite(V, (0, 5), (18, 33), (23, 26), C["g4"]); boite(V, (0, 4), (20, 30), (26, 29), C["g5"])
    boite(V, (0, 9), (24, 29), (24, 25), C["g3"]); boite(V, (0, 4), (30, 31), (27, 28), C["L_cyan"])
    boite(V, (0, 5), (33, 34), (24, 25), C["L_jaune"]); boite(V, (0, 3), (21, 25), (29, 30), C["g3"])
    V[21, 22, 29:34] = C["g5"]; V[21, 22, 33] = C["L_rouge"]; boite(V, (0, 3), (24, 25), (30, 31), C["g5"]); V[17, 26, 27:32] = C["g4"]; V[25, 26, 27:32] = C["g4"]
    hublots(V, cz + 3, range(20, 96, 2), C["L_jaune"], .55, rng); hublots(V, cz - 3, range(24, 80, 3), C["L_jaune"], .5, rng)
    hublots(V, 21, range(17, 37, 2), C["L_jaune"], .7, rng)
    # réacteurs
    reacteur(V, 21, cz, 5, 2, 7, paire=False); reacteur(V, 13, cz + 1, 3, 4, 6); reacteur(V, 4, cz, 3.2, 1, 7)
    # lance axiale au nez
    boite(V, (0, 2), (104, 112), (cz - 1, cz + 2), C["g2"]); V[21, 111, cz] = C["L_cyan"]
    for x, y, p in [(0, 46, 0), (9, 40, 1), (8, 58, 1), (5, 76, 1), (17, 30, 1), (0, 94, 0)]:
        poser_dessus(V, x, y, C["TOURELLE"], paire=bool(p))
    sauver("amiral", V, True)

def fregate():
    rng = np.random.default_rng(12)
    V = vide(27, 62, 20); cz = 8
    coque(V, interp([(5, 5), (9, 7), (26, 7), (34, 4), (46, 4), (50, 6), (58, 4.5), (61, 2)]),
          interp([(5, 4), (28, 4.5), (40, 3), (60, 2)]), interp([(5, 4), (30, 4), (44, 3), (60, 1.5)]), cz, 1.5)
    panneaux(V, GRIS, rng, (4, 6, 4), C["g2"])
    boite(V, (7, 11), (12, 24), (cz - 1, cz + 1), C["g3"]); boite(V, (10, 13), (8, 32), (cz - 2, cz + 3), C["g4"])
    boite(V, (10, 13), (28, 31), (cz - 2, cz + 3), C["b2"]); boite(V, (11, 12), (32, 36), (cz, cz + 1), C["g2"])
    greebles(V, 80, [C["g3"], C["g5"], C["g2"]], rng, (9, 56), (3, 4, 1)); greebles(V, 30, [C["g2"]], rng, (9, 50), (3, 4, 1), True)
    dessus(V, (0, 7), (51, 54), C["b2"]); dessus(V, (0, 3), (36, 44), C["g2"])
    for y in range(37, 44, 2): dessus(V, (0, 2), (y, y + 1), C["L_cyan"])
    boite(V, (0, 4), (12, 24), (12, 15), C["g4"]); boite(V, (0, 3), (14, 21), (15, 17), C["g5"]); boite(V, (0, 3), (21, 22), (15, 16), C["L_cyan"])
    V[13, 15, 17:20] = C["g4"]; V[13, 15, 19] = C["L_rouge"]
    hublots(V, cz + 2, range(10, 56, 2), C["L_jaune"], .5, rng)
    reacteur(V, 13, cz, 3.4, 1, 6, paire=False); reacteur(V, 2, cz, 2, 4, 5)
    for x, y, p in [(0, 28, 0), (0, 56, 0), (11, 18, 1)]: poser_dessus(V, x, y, C["TOURELLE"], paire=bool(p))
    sauver("fregate", V, True)

def destroyer():
    rng = np.random.default_rng(21)
    V = vide(31, 58, 20); cz = 8
    coque(V, interp([(5, 6), (10, 8), (40, 8), (52, 5), (57, 2)]), interp([(5, 4), (20, 5), (40, 4), (57, 1.5)]),
          interp([(5, 4), (30, 4), (57, 1.5)]), cz, 1.55)
    panneaux(V, [C["g2"], C["g3"], C["g4"], C["g3"], C["g3"]], rng, (4, 7, 4), C["g1"])
    # deux blocs de lance-torpilles
    boite(V, (8, 14), (16, 40), (cz - 2, cz + 5), C["g3"]); boite(V, (9, 13), (15, 41), (cz - 1, cz + 4), C["g2"])
    boite(V, (8, 14), (20, 22), (cz - 2, cz + 5), C["o2"]); boite(V, (8, 14), (34, 36), (cz - 2, cz + 5), C["o2"])
    for x in (9, 11):
        for z in (cz - 1, cz + 2): boite(V, (x, x + 1), (40, 42), (z, z + 1), C["L_orange"])
    for y in range(24, 33, 3): boite(V, (9, 13), (y, y + 2), (cz + 4, cz + 6), C["g1"]); boite(V, (10, 12), (y, y + 1), (cz + 5, cz + 6), C["o1"])
    greebles(V, 70, [C["g2"], C["g4"], C["g1"]], rng, (8, 52), (3, 4, 2)); greebles(V, 30, [C["g1"]], rng, (8, 48), (3, 4, 1), True)
    boite(V, (0, 5), (10, 20), (12, 15), C["g3"]); boite(V, (0, 4), (12, 18), (15, 17), C["g4"]); boite(V, (0, 4), (18, 19), (15, 16), C["L_jaune"])
    dessus(V, (0, 6), (46, 48), C["o2"]); hublots(V, cz + 2, range(42, 54, 2), C["L_jaune"], .7, rng)
    reacteur(V, 11, cz, 3, 1, 6); reacteur(V, 4, cz + 1, 2.2, 10, 6)
    for x, y, p in [(0, 26, 0), (11, 30, 1), (0, 42, 0)]: poser_dessus(V, x, y, C["TOURELLE"], paire=bool(p))
    sauver("destroyer", V, True)

def corvette():
    rng = np.random.default_rng(31)
    V = vide(25, 32, 12); cz = 5
    coque(V, interp([(3, 3), (8, 4), (18, 3.5), (30, 1)]), interp([(3, 2), (12, 3), (30, .8)]), interp([(3, 2), (14, 2), (30, .5)]), cz, 1.5)
    for y in range(4, 19):                                  # ailes en flèche
        r = int(np.interp(y, [4, 8, 18], [11, 11, 4])); boite(V, (3, r + 1), (y, y + 1), (cz - 1, cz), 1)
    panneaux(V, [C["g4"], C["g5"], C["g5"], C["g4"]], rng, (4, 5, 4), C["g3"])
    boite(V, (10, 12), (3, 16), (cz - 2, cz + 2), C["b2"]); boite(V, (10, 12), (15, 17), (cz - 1, cz + 1), C["L_cyan"])
    dessus(V, (4, 9), (8, 10), C["b2"]); boite(V, (0, 2), (16, 22), (cz + 2, cz + 4), C["b1"]); boite(V, (0, 2), (19, 22), (cz + 3, cz + 4), C["L_cyan"])
    greebles(V, 18, [C["g3"], C["g2"]], rng, (5, 14), (2, 3, 1))
    reacteur(V, 9, cz, 2, 0, 5)
    poser_dessus(V, 0, 12, C["TOURELLE"])
    sauver("corvette", V, True)


# ------------------------------------------------------------------ essaim ennemi : les Vorash
PRUNE = [C["p2"], C["p3"], C["p3"], C["p2"], C["r1"]]

def epine(V, p0, p1, r0, r1, coul):
    p0, p1 = np.array(p0, float), np.array(p1, float)
    n = int(np.linalg.norm(p1 - p0) * 2) + 1
    G = np.stack(np.meshgrid(*[np.arange(s) for s in V.shape], indexing="ij"), -1)
    for t in np.linspace(0, 1, n):
        c, r = p0 + (p1 - p0) * t, r0 + (r1 - r0) * t
        lo = np.maximum(np.floor(c - r - 1).astype(int), 0); hi = np.minimum(np.ceil(c + r + 2).astype(int), V.shape)
        if (hi <= lo).any(): continue
        s = tuple(slice(a, b) for a, b in zip(lo, hi))
        V[s][((G[s] - c) ** 2).sum(-1) <= r * r + .2] = coul

def chitine(V, rng, pas=(4, 5, 5)):
    m = V == 1
    panneaux(V, PRUNE, rng, pas, C["p1"], m)

def drone():
    rng = np.random.default_rng(1)
    V = vide(17, 18, 9); c = 8
    coque(V, interp([(2, 2), (7, 3.5), (12, 2.5), (15, 1)]), interp([(2, 1.5), (8, 2.5), (15, 1)]), interp([(2, 1), (8, 1.6), (15, .6)]), 4, puiss=2)
    epine(V, (c + 3, 7, 4), (c + 7, 15, 3), 1.4, .6, 1); epine(V, (c + 3, 6, 4), (c + 6, 1, 6), 1.1, .5, 1); V[:] = np.maximum(V, V[::-1])
    chitine(V, rng); boite(V, (0, 2), (11, 13), (5, 6), C["L_rouge"])
    V[c, 14, 4] = C["L_rouge"]; reacteur(V, c, 4, 1.6, 0, 3, C["r1"], False); poser_dessus(V, 0, 7, C["TOURELLE"])
    sauver("vorash_drone", V, True)

def pillard():
    rng = np.random.default_rng(2)
    V = vide(35, 38, 14); c = 17
    coque(V, interp([(3, 4), (12, 7), (22, 5), (33, 1.5)]), interp([(3, 3), (14, 4.5), (33, 1)]), interp([(3, 2), (14, 3), (33, 1)]), 5, puiss=2)
    epine(V, (c + 5, 12, 5), (c + 15, 20, 5), 2.6, 1.8, 1); epine(V, (c + 15, 20, 5), (c + 11, 36, 4), 1.8, .5, 1)
    epine(V, (c + 5, 8, 6), (c + 12, 3, 9), 1.6, .5, 1)
    V[:] = np.maximum(V, V[::-1]); chitine(V, rng)
    greebles(V, 40, [C["p0"], C["p3"], C["r1"]], rng, (6, 28), (2, 3, 1))
    for y in range(9, 27, 3): dessus(V, (0, 1), (y, y + 2), C["L_rouge"])
    dessus(V, (13, 17), (20, 22), C["r2"]); V[c - 1:c + 2, 32, 5] = C["L_rose"]
    reacteur(V, c, 5, 2.6, 0, 5, C["r1"], False); reacteur(V, c - 6, 5, 1.8, 3, 4, C["r1"])
    for x, y, p in [(4, 14, 1), (0, 28, 0)]: poser_dessus(V, x, y, C["TOURELLE"], paire=bool(p))
    sauver("vorash_pillard", V, True)

def ravageur():
    rng = np.random.default_rng(3)
    V = vide(57, 80, 26); c = 28
    coque(V, interp([(4, 6), (14, 11), (30, 12), (46, 8), (62, 6), (76, 2)]), interp([(4, 5), (24, 9), (50, 5), (76, 2)]), interp([(4, 4), (24, 6), (76, 2)]), 9, puiss=2.3)
    epine(V, (c + 9, 26, 9), (c + 24, 38, 9), 4.5, 3.4, 1); epine(V, (c + 24, 38, 9), (c + 16, 74, 7), 3.4, .7, 1)
    epine(V, (c + 8, 16, 11), (c + 22, 6, 15), 3, .7, 1); epine(V, (c + 5, 24, 16), (c + 9, 8, 24), 1.8, .5, 1)
    V[:] = np.maximum(V, V[::-1])
    for y in range(12, 60, 7): epine(V, (c, y, 9 + interp([(4, 5), (24, 9), (50, 5), (76, 2)])(y)), (c, y - 5, 13 + interp([(4, 5), (24, 9), (50, 5), (76, 2)])(y)), 1.5, .5, 1)
    chitine(V, rng, (5, 6, 5)); greebles(V, 150, [C["p0"], C["p3"], C["p2"], C["r1"]], rng, (8, 66), (3, 4, 2))
    for y in range(12, 66, 4): dessus(V, (3, 5), (y, y + 2), C["L_rouge"])
    flancs(V, (34, 66), (8, 9), C["r3"]); hublots(V, 11, range(10, 60, 3), C["L_rose"], .5, rng)
    V[c - 2:c + 3, 74:77, 9] = C["L_rose"]
    reacteur(V, c, 9, 4.4, 0, 7, C["r1"], False); reacteur(V, c - 9, 9, 3, 3, 7, C["r1"])
    for x, y, p in [(7, 28, 1), (6, 46, 1), (24, 40, 1)]: poser_dessus(V, x, y, C["TOURELLE"], paire=bool(p))
    sauver("vorash_ravageur", V, True)

def leviathan():
    rng = np.random.default_rng(5)
    V = vide(107, 158, 48); c = 53; cz = 18
    h = interp([(6, 9), (40, 17), (80, 13), (120, 8), (152, 3)])
    coque(V, interp([(6, 12), (30, 21), (60, 19), (92, 12), (120, 13), (152, 3)]), h, interp([(6, 8), (50, 12), (152, 3)]), cz, puiss=2.3)
    epine(V, (c + 15, 48, cz), (c + 42, 66, cz), 8, 6.5, 1); epine(V, (c + 42, 66, cz), (c + 34, 142, cz - 3), 6.5, 1, 1)
    epine(V, (c + 14, 30, cz + 2), (c + 48, 10, cz + 8), 6, 1, 1); epine(V, (c + 12, 40, cz + 9), (c + 22, 8, 46), 3.4, .7, 1)
    epine(V, (c + 10, 110, cz), (c + 21, 132, cz - 4), 3, 2, 1); epine(V, (c + 21, 132, cz - 4), (c + 12, 156, cz - 5), 2, .6, 1)
    V[:] = np.maximum(V, V[::-1])
    for y in range(20, 132, 9): epine(V, (c, y, cz + h(y) - 1), (c, y - 8, cz + h(y) + 7), 2.6, .6, 1)
    chitine(V, rng, (6, 8, 6)); greebles(V, 560, [C["p0"], C["p3"], C["p2"], C["p1"], C["r1"]], rng, (10, 140), (4, 5, 2))
    greebles(V, 160, [C["p0"], C["p1"]], rng, (10, 130), (4, 5, 2), True)
    for y in range(16, 140, 5): dessus(V, (5, 8), (y, y + 3), C["L_rouge"])
    for y in range(30, 90, 10): dessus(V, (11, 14), (y, y + 4), C["L_orange"])
    flancs(V, (68, 130), (cz - 2, cz), C["r3"]); hublots(V, cz + 5, range(14, 120, 3), C["L_rose"], .6, rng)
    G = np.stack(np.meshgrid(*[np.arange(s) for s in V.shape], indexing="ij"), -1)      # l'œil
    V[(((G - (c, 106, cz + 9)) / (6, 8, 4)) ** 2).sum(-1) <= 1] = C["r1"]; V[(((G - (c, 107, cz + 10)) / (4, 6, 4)) ** 2).sum(-1) <= 1] = C["L_orange"]
    V[(((G - (c, 108, cz + 12)) / (2, 3, 3)) ** 2).sum(-1) <= 1] = C["L_jaune"]
    reacteur(V, c, cz, 8, 0, 9, C["r1"], False); reacteur(V, c - 14, cz, 5, 3, 9, C["r1"])
    for x, y, p in [(14, 60, 1), (10, 88, 1), (40, 70, 1), (12, 30, 1), (0, 128, 0)]: poser_dessus(V, x, y, C["TOURELLE"], paire=bool(p))
    sauver("vorash_leviathan", V, True)

def nid():
    rng = np.random.default_rng(6)
    V = vide(121, 121, 60); c = 60
    G = np.stack(np.meshgrid(*[np.arange(s) for s in V.shape], indexing="ij"), -1)
    V[(((G - (c, c, 22)) / (24, 24, 16)) ** 2).sum(-1) <= 1] = 1
    r = np.hypot(G[..., 0] - c, G[..., 1] - c); a = np.arctan2(G[..., 1] - c, G[..., 0] - c)
    V[((r - 44) ** 2 + ((G[..., 2] - 20) * 1.3) ** 2 <= 34) & (np.abs(np.sin(a * 3)) > .22)] = 1
    for k in range(6):
        t = k * np.pi / 3 + np.pi / 6; u = np.array([np.cos(t), np.sin(t), 0])
        epine(V, np.array([c, c, 20]) + u * 20, np.array([c, c, 20]) + u * 44, 4, 3, 1)
        epine(V, np.array([c, c, 20]) + u * 44, np.array([c, c, 38 if k % 2 else 26]) + u * 59, 4, .7, 1)
        epine(V, np.array([c, c, 32]) + u * 12, np.array([c, c, 56]) + u * 15, 3.4, .7, 1)
    chitine(V, rng, (6, 7, 5)); greebles(V, 500, [C["p0"], C["p3"], C["r1"], C["p1"]], rng, (6, 114), (4, 4, 2))
    V[(((G - (c, c, 36)) / (9, 9, 7)) ** 2).sum(-1) <= 1] = C["r1"]; V[(((G - (c, c, 39)) / (7, 7, 7)) ** 2).sum(-1) <= 1] = C["L_orange"]
    V[(((G - (c, c, 42)) / (4, 4, 5)) ** 2).sum(-1) <= 1] = C["L_jaune"]
    s = surface(V); V[s & (np.abs(G[..., 2] - 20) < 1) & (r > 40)] = C["L_rouge"]
    V[s & (np.abs(r - 18) < 1) & (np.sin(a * 12) > 0) & (G[..., 2] > 20)] = C["L_rouge"]
    for k in range(6):
        t = k * np.pi / 3; x, y = int(c + 44 * np.cos(t)), int(c + 44 * np.sin(t))
        if (V[x, y] == 0).all(): x, y = int(c + 44 * np.cos(t + .4)), int(c + 44 * np.sin(t + .4))
        V[x, y, np.nonzero(V[x, y])[0].max() + 1] = C["TOURELLE"]
    sauver("vorash_nid", V)


# ------------------------------------------------------------------ décor
def station():
    rng = np.random.default_rng(7)
    V = vide(121, 121, 50); c = 60
    G = np.stack(np.meshgrid(*[np.arange(s) for s in V.shape], indexing="ij"), -1)
    r = np.hypot(G[..., 0] - c, G[..., 1] - c); a = np.degrees(np.arctan2(G[..., 1] - c, G[..., 0] - c)) % 360; z = G[..., 2]
    anneau = (r > 42) & (r < 52) & (np.abs(z - 20) < 4.5) & (np.abs(a - 90) > 26)
    V[anneau] = 1; V[(r < 14) & (z > 8) & (z < 34)] = 1; V[(r < 18) & (np.abs(z - 20) < 6)] = 1; V[(r < 9) & (z >= 34) & (z < 42)] = 1
    for k in range(4):
        t = np.radians(45 + 90 * k); d = np.abs((G[..., 0] - c) * np.sin(t) - (G[..., 1] - c) * np.cos(t)); s = (G[..., 0] - c) * np.cos(t) + (G[..., 1] - c) * np.sin(t)
        V[(d < 3) & (s > 10) & (s < 44) & (np.abs(z - 20) < 2.5)] = 1
    pan = [C["g3"], C["g4"], C["g5"], C["g4"], C["g5"]]
    sect = ((a // 7.5).astype(int) * 7 + (z // 4) * 3 + (r // 6).astype(int)) ; alea = rng.integers(0, 5, 4096)[sect % 4096]
    m = V == 1; V[m] = np.array(pan)[alea][m]; V[m & ((a % 7.5) < .9)] = C["g2"]
    s = surface(V)
    V[s & (r > 51) & (np.abs(z - 20) < 1)] = C["L_jaune"]; V[s & (r > 50) & ((a % 15) < 4) & (np.abs(z - 20) < 1)] = C["g2"]
    V[s & (np.abs(r - 47) < 1.2) & (z > 22)] = C["b2"]; V[s & (r < 15) & ((z == 28) | (z == 12)) & ((a % 12) < 7)] = C["L_jaune"]
    greebles(V, 260, [C["g3"], C["g5"], C["g2"]], rng, (10, 110), (4, 4, 2))
    boite(V, (0, 5), (56, 65), (42, 45), C["g4"]); boite(V, (0, 5), (65, 66), (43, 44), C["L_cyan"]); V[c, c, 45:50] = C["g5"]; V[c, c, 49] = C["L_rouge"]
    for x in (18, 26): boite(V, (x, x + 1), (100, 118), (20, 21), C["g3"]); boite(V, (x, x + 1), (117, 118), (20, 22), C["L_vert"])
    sauver("station", V)

def asteroides():
    for i, (t, trous) in enumerate([(26, 4), (34, 6), (44, 8), (56, 10)]):
        rng = np.random.default_rng(40 + i); n = t + 14
        G = np.stack(np.meshgrid(*[np.arange(n)] * 3, indexing="ij"), -1) - (n - 1) / 2
        def bruit(s, g): b = ndimage.gaussian_filter(g.standard_normal((n,) * 3), s); return b / b.std()
        ech = rng.uniform(.72, 1.05, 3); ech[2] = min(ech[2], .8)
        d = np.sqrt(((G / ech) ** 2).sum(-1)) - t / 2 + bruit(t / 9, rng) * t * .075 + bruit(2, rng) * .8
        dirs = rng.standard_normal((trous, 3)); dirs[:, 2] = np.abs(dirs[:, 2]); dirs /= np.linalg.norm(dirs, axis=1)[:, None]
        crat = np.zeros(d.shape, bool)
        for u in dirs:
            R = rng.uniform(.12, .26) * t; k = np.linalg.norm(G - u * ech * t * .52, axis=-1); d = np.maximum(d, R - k); crat |= k < R + 1.2
        V = np.zeros((n,) * 3, np.uint8); m = d <= 0
        ton = bruit(3, rng) + G[..., 2] / t
        V[m] = np.array([C["k3"], C["k4"], C["k4"], C["k5"]])[np.clip(np.digitize(ton, [-.7, .3, 1.0]), 0, 3)][m]
        V[m & crat] = np.where(ton > .3, C["k3"], C["k2"])[m & crat]
        if i in (1, 3):
            f = bruit(3.5, rng); V[m & (np.abs(f) < .09) & (ton > 0)] = C["L_cyan"]; V[m & (np.abs(f) >= .09) & (np.abs(f) < .2) & (ton > 0)] = C["t2"]
        sauver(f"asteroide_{i + 1}", V)

def epave():
    rng = np.random.default_rng(9)
    V = vide(41, 74, 24)
    coque(V, interp([(4, 9), (30, 11), (60, 7), (70, 3)]), interp([(4, 6), (40, 7), (70, 3)]), interp([(4, 6), (40, 6), (70, 3)]), 10, 1.5)
    inter = ndimage.binary_erosion(V > 0, iterations=2); panneaux(V, [C["g2"], C["g3"], C["g3"], C["g4"], C["k3"]], rng, (5, 7, 4), C["g1"]); V[inter] = 0
    b = ndimage.gaussian_filter(rng.standard_normal(V.shape), 4); V[b / b.std() > .8] = 0
    for y in range(6, 70, 5):
        w = int(interp([(4, 9), (30, 11), (60, 7), (70, 3)])(y)); boite(V, (0, w - 1), (y, y + 1), (9, 11), C["k2"])
    V[(V > 0) & (rng.random(V.shape) < .015)] = C["L_orange"]
    sauver("epave", V)


# ------------------------------------------------------------------ tourelles
def tourelles():
    V = vide(9, 14, 7); boite(V, (0, 3), (1, 6), (0, 3), C["g3"]); boite(V, (0, 2), (2, 5), (3, 4), C["g5"]); boite(V, (1, 2), (6, 12), (1, 2), C["g5"]); boite(V, (1, 2), (11, 12), (1, 2), C["g2"]); sauver("tourelle_canon", V)
    V = vide(13, 22, 8); boite(V, (0, 5), (1, 9), (0, 4), C["g3"]); boite(V, (0, 4), (2, 9), (4, 5), C["g5"]); boite(V, (0, 5), (3, 5), (1, 3), C["o2"]); boite(V, (1, 3), (9, 20), (1, 3), C["g4"]); boite(V, (1, 3), (18, 20), (1, 3), C["g2"]); boite(V, (0, 1), (8, 9), (4, 5), C["L_orange"]); sauver("tourelle_lourde", V)
    V = vide(7, 11, 7); boite(V, (0, 2), (1, 5), (0, 3), C["g4"]); boite(V, (0, 1), (3, 9), (2, 4), C["g5"]); boite(V, (0, 1), (8, 10), (2, 4), C["L_cyan"]); sauver("tourelle_laser", V)
    V = vide(11, 11, 8); boite(V, (0, 4), (1, 9), (0, 2), C["g2"]); boite(V, (0, 4), (1, 9), (2, 5), C["g4"]); boite(V, (1, 2), (8, 9), (3, 4), C["L_orange"]); boite(V, (3, 4), (8, 9), (3, 4), C["L_orange"]); boite(V, (0, 4), (4, 5), (2, 5), C["o2"]); sauver("tourelle_missile", V)
    V = vide(9, 13, 7); boite(V, (0, 3), (1, 6), (0, 3), C["p1"]); boite(V, (0, 2), (2, 7), (3, 4), C["p3"]); boite(V, (0, 1), (6, 11), (1, 3), C["r2"]); boite(V, (0, 1), (10, 12), (1, 3), C["L_rouge"]); sauver("tourelle_vorash", V)
    V = vide(17, 24, 11); boite(V, (0, 6), (1, 11), (0, 5), C["p1"]); boite(V, (0, 5), (2, 11), (5, 7), C["p2"]); boite(V, (0, 2), (3, 9), (7, 8), C["L_rouge"]); boite(V, (1, 4), (11, 21), (2, 5), C["r1"]); boite(V, (1, 4), (20, 22), (2, 5), C["L_orange"]); sauver("tourelle_vorash_lourde", V)



# ------------------------------------------------------------------ machines au sol (convoi)
def roues(V, x, ys, z):
    """Voxels d'attache : le jeu y pose modeles/roue.vox, qui tourne et suit le relief."""
    c = V.shape[0] // 2
    for y in ys: V[c + x, y, z] = V[c - x, y, z] = C["ROUE"]

def chassis(V, l, y0, y1, z0, rng):
    boite(V, (0, l), (y0, y1), (z0, z0 + 3), C["g1"]); boite(V, (0, l + 1), (y0 + 2, y1 - 2), (z0 + 3, z0 + 4), C["g2"])
    for y in range(y0 + 3, y1 - 2, 6): boite(V, (l, l + 1), (y, y + 3), (z0 + 1, z0 + 3), C["g2"])

def tracteur():
    rng = np.random.default_rng(51); V = vide(35, 58, 38)
    chassis(V, 8, 4, 54, 6, rng)
    coque(V, interp([(27, 9), (32, 11), (46, 11), (54, 8)]), interp([(27, 9), (44, 9), (54, 4)]), interp([(27, 4), (54, 4)]), 14, 1.6, coul=1)   # cabine
    m = V == 1; panneaux(V, [C["g5"], C["g6"], C["g5"], C["g4"]], rng, (6, 8, 6), C["g3"], m)
    for y in range(47, 56):                                             # pare-brise
        for x in range(-6, 7):
            col = np.nonzero(V[17 + x, y])[0]
            if len(col) and abs(x) != 3: V[17 + x, y, col.max()] = C["L_jaune"] if y < 50 else C["b1"]
    boite(V, (0, 10), (6, 26), (10, 18), 1); panneaux(V, [C["o2"], C["o2"], C["o3"]], rng, (5, 7, 5), C["o1"], V == 1)      # module arrière
    boite(V, (0, 11), (15, 17), (10, 19), C["g1"]); boite(V, (3, 7), (8, 13), (18, 20), C["g2"]); boite(V, (4, 6), (9, 12), (20, 21), C["L_orange"])
    boite(V, (0, 3), (19, 24), (18, 22), C["g3"]); V[17, 21, 22:35] = C["g4"]; V[17, 21, 35] = C["L_rouge"]; V[12, 20, 18:29] = C["g4"]
    for k in range(-4, 5):                                              # antenne parabolique
        for j in range(-4, 5):
            if k * k + j * j <= 18: V[17 + k, 32 + (k * k + j * j) // 9, 27 + j] = C["g6"]
    boite(V, (0, 2), (30, 33), (22, 27), C["g3"]); V[17, 35, 27] = C["L_cyan"]
    greebles(V, 34, [C["g3"], C["g4"], C["o1"]], rng, (6, 44), (3, 3, 2)); hublots(V, 16, range(30, 46, 4), C["L_jaune"], 1, rng)
    roues(V, 13, (10, 28, 47), 6); V[17 + 5, 55, 11] = V[17 - 5, 55, 11] = C["PHARE"]
    sauver("tracteur", V, True)

def cabine_auto(V, y0, rng):
    """Petite cabine sans vitre : ces camions n'ont personne à bord."""
    boite(V, (0, 9), (y0, y0 + 10), (9, 18), 1); boite(V, (0, 8), (y0 + 10, y0 + 12), (9, 15), 1); panneaux(V, [C["g4"], C["g5"], C["g5"]], rng, (5, 6, 5), C["g3"], V == 1)
    boite(V, (0, 7), (y0 + 10, y0 + 11), (15, 16), C["L_cyan"]); boite(V, (2, 5), (y0 + 2, y0 + 6), (18, 20), C["g2"]); boite(V, (0, 1), (y0 + 4, y0 + 5), (18, 23), C["g4"]); boite(V, (0, 1), (y0 + 4, y0 + 5), (22, 23), C["L_rouge"])
    c = V.shape[0] // 2; V[c + 6, y0 + 12, 11] = V[c - 6, y0 + 12, 11] = C["PHARE"]

def citerne():
    rng = np.random.default_rng(52); V = vide(35, 66, 34); chassis(V, 8, 3, 62, 6, rng); cabine_auto(V, 48, rng)
    X, Z = np.meshgrid(np.arange(35), np.arange(34), indexing="ij")
    for y in range(5, 45):
        r = 7.2 - max(0, 8 - y) * .5 - max(0, y - 41) * .5
        for cx in (10, 24): V[:, y, :][(X - cx) ** 2 + (Z - 17) ** 2 <= r * r] = C["o2"] if y % 13 in (0, 1) else (C["g6"] if (y // 13) % 2 else C["g5"])
    boite(V, (0, 2), (5, 45), (12, 26), C["g2"]); boite(V, (0, 3), (8, 42), (25, 26), C["g3"])
    for y in (12, 25, 38): boite(V, (0, 2), (y, y + 3), (26, 28), C["g4"]); boite(V, (0, 1), (y + 1, y + 2), (28, 29), C["L_vert"])
    for y in range(10, 42, 4): boite(V, (13, 14), (y, y + 2), (16, 17), C["L_vert"])
    roues(V, 13, (8, 22, 38, 54), 6); sauver("citerne", V, True)

def cargo():
    rng = np.random.default_rng(53); V = vide(35, 70, 40); chassis(V, 9, 3, 66, 6, rng); cabine_auto(V, 52, rng)
    for k, (a, b) in enumerate([("b1", "b2"), ("o1", "o2"), ("v1", "v2")]):
        y0 = 5 + k * 14; boite(V, (0, 11), (y0, y0 + 12), (10, 23), C[b])
        for y in range(y0 + 1, y0 + 12, 2): boite(V, (10, 11), (y, y + 1), (11, 22), C[a]); boite(V, (0, 10), (y, y + 1), (22, 23), C[a])
        boite(V, (0, 11), (y0, y0 + 1), (10, 23), C["g3"]); boite(V, (3, 5), (y0 + 5, y0 + 7), (22, 23), C["g6"])
    boite(V, (0, 2), (47, 51), (10, 27), C["g3"]); boite(V, (0, 2), (18, 50), (27, 30), C["o2"]); boite(V, (0, 1), (18, 20), (24, 27), C["g4"])     # grue repliée
    for y in range(20, 48, 4): boite(V, (0, 2), (y, y + 1), (28, 29), C["o0"])
    V[17, 18, 30] = C["L_orange"]
    roues(V, 13, (9, 24, 41, 58), 6); sauver("cargo", V, True)

def roue():
    V = vide(7, 13, 13); G = np.stack(np.meshgrid(*[np.arange(s) for s in V.shape], indexing="ij"), -1); d = np.hypot(G[..., 1] - 6, G[..., 2] - 6); a = np.arctan2(G[..., 1] - 6, G[..., 2] - 6)
    V[d <= 6.2] = C["g1"]; V[(d <= 6.4) & (d > 5) & (np.sin(a * 8) > .1)] = C["g0"]; V[(d <= 3.4) & ((G[..., 0] < 1) | (G[..., 0] > 5))] = C["g4"]; V[(d <= 3.4) & (np.abs(np.sin(a * 1.5)) < .3)] = C["o2"]; V[d <= 1] = C["g5"]
    sauver("roue", V)

def dome(V, cx, cy, r, h, rng, z0=0):
    G = np.stack(np.meshgrid(*[np.arange(s) for s in V.shape], indexing="ij"), -1); q = np.hypot(G[..., 0] - cx, G[..., 1] - cy)
    m = ((q / r) ** 2 + ((G[..., 2] - z0) / h) ** 2 <= 1) & (G[..., 2] >= z0); a = np.degrees(np.arctan2(G[..., 0] - cx, G[..., 1] - cy)) % 360
    V[m] = np.array([C["g4"], C["g5"], C["g6"]])[((a // 30).astype(int) * 5 + (G[..., 2] // 5) * 3) % 3][m]; V[m & ((a % 30) < 2.5)] = C["g2"]; s = surface(V)
    V[m & s & (np.abs(G[..., 2] - z0 - h * .35) < 1) & ((a % 15) < 8)] = C["L_jaune"]; V[m & (G[..., 2] < z0 + 2)] = C["g2"]

def centrale():
    rng = np.random.default_rng(54); V = vide(150, 130, 70)
    dome(V, 48, 78, 30, 24, rng); dome(V, 98, 86, 20, 17, rng); V[52:96, 78:86, 2:9] = C["g3"]; V[52:96, 80:84, 9] = C["L_jaune"]
    for x, y, h in ((106, 36, 52), (124, 46, 42)):                           # tours de refroidissement
        G = np.stack(np.meshgrid(np.arange(150) - x, np.arange(130) - y, indexing="ij"), -1); q = np.hypot(G[..., 0], G[..., 1])
        for z in range(h): V[:, :, z][q <= 9 - 3 * np.sin(z / h * np.pi) + 1] = C["g4"] if (z // 6) % 2 else C["g5"]
        V[:, :, h - 1][q <= 6] = C["o2"]; V[:, :, h - 4][(q > 5)&(q <= 11)&(V[:, :, h-4] > 0)] = C["L_rouge"]
    V[20:80, 12:36, 0:14] = C["g3"]; V[20:80, 12:36, 13] = C["o2"]; V[24:76, 34:36, 2:9] = C["g1"]; V[24:76:4, 35, 9] = C["L_orange"]
    for x in range(24, 78, 13): V[x:x + 9, 16:30, 14:19] = C["g4"]; V[x + 3:x + 6, 20:26, 19:22] = C["g2"]
    greebles(V, 160, [C["g3"], C["g5"], C["g2"]], rng, (10, 100), (4, 4, 3)); V[48, 78, 24:58] = C["g5"]; V[48, 78, 57] = C["L_rouge"]; V[40:57, 78, 48] = C["g4"]
    sauver("centrale", V)

def avant_poste():
    rng = np.random.default_rng(55); V = vide(110, 100, 78)
    dome(V, 34, 40, 17, 15, rng); dome(V, 76, 36, 15, 13, rng); dome(V, 56, 72, 16, 14, rng)
    V[36:74, 36:41, 1:7] = C["g3"]; V[44:49, 40:70, 1:7] = C["g3"]; V[36:74, 38, 7] = C["L_jaune"]
    for z in range(0, 70):                                                    # mât-balise
        r = 5 - z // 16
        for sx in (-r, r):
            for sy in (-r, r): V[56 + sx, 48 + sy, z] = C["o2"] if (z // 8) % 2 else C["g6"]
        if z % 8 == 0: V[56 - r:57 + r, 48 - r:49 + r, z] = C["g3"]
    V[54:59, 46:51, 70:74] = C["L_vert"]; V[56, 48, 74:78] = C["g5"]
    for x in (12, 92): V[x:x + 10, 60:78, 0:8] = C["o2"]; V[x + 2:x + 8, 62:76, 8] = C["g3"]; V[x + 4, 76, 8] = C["L_orange"]
    sauver("avant_poste", V)

def cache():
    V = vide(31, 31, 40); V[3:28, 6:25, 0:2] = C["g2"]; V[5:15, 8:23, 2:11] = C["o2"]; V[5:15, 8:23:3, 2:11] = C["o1"]; V[17:26, 9:22, 2:9] = C["b2"]; V[17:26, 9:22:3, 2:9] = C["b1"]
    V[8:12, 11:19, 11:13] = C["g4"]; V[15, 15, 0:36] = C["g5"]; V[14:17, 14:17, 34:38] = C["L_vert"]; V[21, 15, 9] = C["L_vert"]; sauver("cache", V)

def glaces():
    for i, (t, h) in enumerate([(26, 20), (40, 30), (30, 52)]):               # blocs puis aiguille de glace
        rng = np.random.default_rng(60 + i); n = t + 12; V = np.zeros((n, n, h + 6), np.uint8)
        G = np.stack(np.meshgrid(np.arange(n) - n / 2, np.arange(n) - n / 2, np.arange(h + 6), indexing="ij"), -1)
        b = ndimage.gaussian_filter(rng.standard_normal(V.shape), t / 9); b /= b.std(); d2 = np.full(V.shape, 9.)
        for k in range(1 if i < 2 else 5):
            u = rng.uniform(-.3, .3, 2) * t * (k > 0); hh = h * (1 if k == 0 else rng.uniform(.35, .75)); lean = rng.uniform(-.2, .2, 2); r0 = t * (.5 if i < 2 else .2)
            q = np.maximum(np.abs(G[..., 0] - u[0] - lean[0] * G[..., 2]), np.abs(G[..., 1] - u[1] - lean[1] * G[..., 2]) * .9 + np.abs(G[..., 0] - u[0]) * .3)
            d2 = np.minimum(d2, q / r0 + (G[..., 2] / hh) ** (3 if i < 2 else 1.2) - 1 + b * (.13 if i < 2 else .05))
        m = d2 <= 0; ton = b * .5 + G[..., 2] / h
        V[m] = np.array([C["g2"], C["g3"], C["t3"], C["g5"]] if i < 2 else [C["b1"], C["t3"], C["b3"], C["b4"]])[np.clip(np.digitize(ton, [.15, .5, .85]), 0, 3)][m]
        haut = m & ~np.roll(m, -1, 2); V[haut] = C["g6"] if i < 2 else C["b4"]; sauver(f"glace_{i + 1}", V)


# ------------------------------------------------------------------ base au sol
def pilier(V, x, y, z0, z1, r, coul): V[x - r:x + r + 1, y - r:y + r + 1, z0:z1] = coul

def dalle(V, m, coul=None):
    n, k, _ = V.shape; V[m:n - m, m:k - m, 0:3] = coul or C["g2"]; V[m + 2:n - m - 2, m + 2:k - m - 2, 2] = C["g3"]
    for x in (m, n - m - 4):
        for y in (m, k - m - 4): V[x:x + 4, y:y + 4, 0:4] = C["o2"]

def grille(n, k, h): return np.stack(np.meshgrid(np.arange(n), np.arange(k), np.arange(h), indexing="ij"), -1)

def generateur():
    V = vide(49, 49, 46); dalle(V, 3); G = grille(*V.shape); q = np.hypot(G[..., 0] - 24, G[..., 1] - 24); a = np.arctan2(G[..., 1] - 24, G[..., 0] - 24); z = G[..., 2]
    V[(q <= 13) & (z >= 3) & (z < 26)] = C["g4"]; V[(q <= 13.5) & ((z == 8) | (z == 20))] = C["o2"]; V[(q > 11) & (q <= 13.2) & (z > 9) & (z < 19) & (np.sin(a * 8) > .2)] = C["L_vert"]
    V[(((G - (24, 24, 26)) / (12, 12, 9)) ** 2).sum(-1) <= 1] = C["g5"]; V[(q <= 4) & (z >= 34) & (z < 39)] = C["g3"]; V[(q <= 3) & (z == 39)] = C["L_vert"]
    for x, y in ((8, 24), (40, 24), (24, 8), (24, 40)): pilier(V, x, y, 3, 20, 2, C["g3"]); pilier(V, x, y, 20, 22, 3, C["g2"]); V[min(x, 24):max(x, 24), min(y, 24) - 1:max(y, 24) + 2, 14:16] |= 0
    V[8:12, 23:26, 14:17] = V[37:41, 23:26, 14:17] = C["g2"]; V[23:26, 8:12, 14:17] = V[23:26, 37:41, 14:17] = C["g2"]; sauver("generateur", V)

def foreuse():
    V = vide(49, 49, 76); dalle(V, 4, C["g1"]); V[19:30, 19:30, 0:3] = 0
    for z in range(3, 66):
        r = int(16 - z * .17)
        for sx in (-r, r):
            for sy in (-r, r): V[24 + sx - 1:24 + sx + 1, 24 + sy - 1:24 + sy + 1, z] = C["o2"] if (z // 7) % 2 else C["o3"]
        if z % 14 == 5: V[24 - r:24 + r, 24 - r:24 - r + 1, z] = V[24 - r:24 + r, 24 + r - 1:24 + r, z] = V[24 - r:24 - r + 1, 24 - r:24 + r, z] = V[24 + r - 1:24 + r, 24 - r:24 + r, z] = C["g4"]
        k = (z * .9); V[24, 24, z] = V[23, 24, z] = V[24, 23, z] = C["g5"]; V[int(24 + 3 * np.cos(k)), int(24 + 3 * np.sin(k)), z] = C["g6"]
    V[17:32, 17:32, 60:66] = C["g3"]; V[20:29, 20:29, 66:71] = C["g4"]; V[23:26, 23:26, 71:75] = C["L_orange"]
    V[4:14, 26:42, 3:15] = C["g3"]; V[4:14, 26:42, 14] = C["o2"]; V[14, 28:40:3, 9] = C["L_jaune"]; V[34:44, 8:20, 3:11] = C["k3"]; V[35:43, 9:19, 11:13] = C["L_orange"]; sauver("foreuse", V)

def relais():
    V = vide(31, 31, 84); dalle(V, 5); V[11:20, 11:20, 3:9] = C["g3"]; V[20, 13:18, 5] = C["L_cyan"]
    for z in range(9, 74):
        r = 3 - z // 30
        for sx in (-r, r):
            for sy in (-r, r): V[15 + sx, 15 + sy, z] = C["g5"] if (z // 6) % 2 else C["b2"]
        if z % 6 == 0: V[15 - r:16 + r, 15 - r:16 + r, z] = C["g3"]
    for z0, s in ((52, 1), (62, -1)):
        for k in range(-6, 7):
            for j in range(-6, 7):
                if k * k + j * j <= 38: V[15 + k, 15 + s * (4 + (38 - k * k - j * j) // 14), z0 + j] = C["g6"]
        V[15, 15 + s * 9, z0] = C["L_cyan"]
    V[14:17, 14:17, 74:78] = C["L_cyan"]; V[15, 15, 78:84] = C["g5"]; sauver("relais", V)

def abri():
    rng = np.random.default_rng(71); V = vide(67, 61, 32); dalle(V, 3); G = grille(*V.shape); q = np.hypot(G[..., 0] - 33, (G[..., 2] - 3) * 1.25); y = G[..., 1]
    m = (q <= 24) & (y > 8) & (y < 50) & (G[..., 2] >= 3); V[m] = C["g5"]; V[m & ((y % 9) < 2)] = C["g3"]; V[m & (q > 22) & (np.abs(G[..., 0] - 33) < 3)] = C["o2"]
    V[(q <= 21) & (y > 44) & (y < 50) & (G[..., 2] >= 3)] = 0; V[(q <= 21) & (y == 44) & (G[..., 2] >= 3)] = C["g1"]; V[(q <= 21) & (q > 19) & (y == 45)] = C["L_jaune"]   # grand hangar ouvert
    V[24:43, 50:58, 3] = C["o2"]; V[26:41:4, 50:58, 3] = C["g1"]
    for yy in range(14, 42, 6): V[(q > 23) & (q <= 24) & (y == yy) & (np.abs(G[..., 2] - 9) < 2)] = C["L_jaune"]
    greebles(V, 40, [C["g3"], C["g4"]], rng, (10, 44), (4, 4, 2)); sauver("abri", V)

def plateforme():
    V = vide(109, 109, 72); G = grille(*V.shape); q = np.hypot(G[..., 0] - 54, G[..., 1] - 54); a = np.degrees(np.arctan2(G[..., 1] - 54, G[..., 0] - 54)) % 360; z = G[..., 2]
    V[(q <= 48) & (z < 7)] = C["g2"]; V[(q <= 46) & (z == 6)] = C["g3"]; V[(q > 40) & (q <= 43) & (z == 6) & ((a % 30) < 16)] = C["o2"]; V[(q > 30) & (q <= 32) & (z == 6)] = C["g5"]
    V[(q > 46) & (q <= 48) & (z == 7) & ((a % 20) < 4)] = C["L_orange"]
    b = (np.abs(G[..., 0] - 54) < 3) & (np.abs(G[..., 1] - 54) < 18) | (np.abs(G[..., 1] - 54) < 3) & (np.abs(G[..., 0] - 54) < 12); V[b & (z == 6)] = C["g6"]
    for k in range(3):                                                         # trois mâts de guidage
        t = np.radians(90 + 120 * k); x, y = int(54 + 45 * np.cos(t)), int(54 + 45 * np.sin(t)); pilier(V, x, y, 0, 58, 2, C["g4"]); pilier(V, x, y, 20, 24, 3, C["o2"]); pilier(V, x, y, 40, 44, 3, C["o2"]); pilier(V, x, y, 58, 62, 1, C["L_vert"])
    V[84:104, 40:68, 0:18] = C["g4"]; V[84:104, 40:68, 17] = C["o2"]; V[84, 43:66:4, 11:14] = C["L_jaune"]; V[92:98, 50:58, 18:26] = C["g5"]; V[92, 51:57, 22] = C["L_cyan"]; sauver("plateforme", V)

def entrepot():
    rng = np.random.default_rng(91); V = vide(61, 49, 34); dalle(V, 3)
    V[8:53, 8:41, 3:22] = C["g4"]; V[8:53, 8:41, 10:12] = C["o2"]
    for x in range(8, 53, 6): V[x:x + 1, 7:42, 3:23] = C["g2"]
    for x in range(8, 53):                                                      # toit en dents de scie
        h = 22 + (x - 8) % 15 // 2; V[x, 8:41, 22:h] = C["g3"]; V[x, 8:41, h - 1] = C["g5"]
    V[22:39, 40:42, 3:17] = C["g1"]; V[22:39, 41, 16] = C["L_jaune"]; V[24:37:4, 41, 4:15] = C["o2"]
    for x, y in ((3, 43), (9, 44), (46, 43), (53, 42)): V[x:x + 5, y:y + 4, 3:7 + int(rng.integers(0, 3))] = C[str(rng.choice(["o3", "k3", "b2"]))]
    sauver("entrepot", V)

def raffinerie():
    V = vide(57, 57, 74); dalle(V, 3); G = grille(*V.shape); z = G[..., 2]
    for x, y, r, h, c in ((17, 18, 9, 40, "g5"), (38, 17, 7, 52, "g4"), (18, 40, 6, 28, "o2")):
        q = np.hypot(G[..., 0] - x, G[..., 1] - y); V[(q <= r) & (z >= 3) & (z < h)] = C[c]; V[(q <= r + .6) & (z % 11 == 6) & (z < h) & (z > 3)] = C["g2"]
        V[(((G - (x, y, h)) / (r, r, r * .5)) ** 2).sum(-1) <= 1] = C["g6"] if c != "o2" else C["o3"]
    pilier(V, 41, 40, 3, 64, 2, C["g3"]); pilier(V, 41, 40, 30, 33, 3, C["o2"]); pilier(V, 41, 40, 50, 53, 3, C["o2"]); V[39:44, 38:43, 64:67] = C["L_orange"]; V[40:43, 39:42, 67:71] = C["L_jaune"]
    V[17:39, 17:19, 24:26] = V[17:19, 18:40, 17:19] = V[18:42, 39:41, 13:15] = C["g2"]; V[37:39, 17:41, 34:36] = C["g2"]
    V[26:36, 44:53, 3:15] = C["g3"]; V[26:36, 52, 9:12] = C["L_cyan"]; V[26:36, 44:53, 14] = C["o2"]
    for h in (14, 22, 30): V[17, 8:10, h] = C["L_vert"]
    sauver("raffinerie", V)

def garage():
    V = vide(75, 59, 36); dalle(V, 3); G = grille(*V.shape); y = G[..., 1]; z = G[..., 2]
    for cx in (21, 53):                                                         # deux hangars en demi-lune
        q = np.hypot(G[..., 0] - cx, (z - 3) * .82); m = (q <= 16) & (y > 7) & (y < 47) & (z >= 3); V[m] = C["g4"]; V[m & ((y % 8) < 2)] = C["g2"]
        V[(q <= 13.5) & (y > 12) & (y < 47) & (z >= 3)] = 0; V[(q <= 13.5) & (y == 13) & (z >= 3)] = C["g1"]; V[(q <= 13.5) & (q > 12) & (y == 14) & (z >= 3)] = C["L_orange"]
        V[(q <= 16) & (q > 13.5) & (y == 46) & (z >= 3) & (((G[..., 0] + z) % 8) < 4)] = C["o2"]
        for k in range(18, 46, 6): V[cx - 1:cx + 2, k:k + 3, 3] = C["o2"]
    V[35:40, 10:44, 3:20] = C["g3"]; V[35:40, 43, 9:13] = C["L_cyan"]; V[36:39, 24:28, 20:33] = C["g5"]; V[36:39, 24:28, 33] = C["L_vert"]; sauver("garage", V)

def tourelle_base():
    V = vide(33, 33, 34); dalle(V, 5); G = grille(*V.shape); q = np.hypot(G[..., 0] - 16, G[..., 1] - 16); z = G[..., 2]
    V[(q <= 11 - (z - 3) * .16) & (z >= 3) & (z < 26)] = C["g3"]; V[(q <= 9) & (z >= 8) & (z < 11)] = C["b2"]; V[(q > 7.6) & (q <= 8.6) & (z == 18)] = C["L_cyan"]; V[(q <= 9) & (z >= 24) & (z < 28)] = C["g5"]; V[(q <= 6) & (z >= 28) & (z < 31)] = C["g2"]; sauver("tourelle_base", V)

def centrale_cristal():
    V = vide(69, 69, 70); dalle(V, 4); G = grille(*V.shape); q = np.hypot(G[..., 0] - 34, G[..., 1] - 34); a = np.arctan2(G[..., 1] - 34, G[..., 0] - 34); z = G[..., 2]
    r = 20 - 7 * np.sin(np.clip((z - 3) / 44, 0, 1) * np.pi * .8); m = (z >= 3) & (z < 47)
    V[m & (q <= r) & (q > r - 3)] = C["g5"]; V[m & (q <= r) & (q > r - 3) & ((z == 12) | (z == 44))] = C["o2"]; V[m & (q <= r) & (q > r - 1.2) & (np.sin(a * 6) > .82) & (z > 16) & (z < 40)] = C["L_cyan"]
    for h in range(20, 66):                                                     # le cristal, au cœur
        w = 6 * (1 - abs(h - 46) / 21); V[(np.abs(G[..., 0] - 34) + np.abs(G[..., 1] - 34) <= w) & (z == h)] = C["L_cyan"] if h % 5 else C["L_blanc"] if "L_blanc" in C else C["L_cyan"]
    for t in range(4):
        x, y = int(34 + 27 * np.cos(t * np.pi / 2 + .785)), int(34 + 27 * np.sin(t * np.pi / 2 + .785)); pilier(V, x, y, 3, 22, 3, C["g3"]); pilier(V, x, y, 22, 24, 4, C["g2"]); pilier(V, x, y, 24, 26, 1, C["L_vert"])
    sauver("centrale_cristal", V)

def gisement():
    rng = np.random.default_rng(77); V = vide(41, 41, 24); G = grille(*V.shape)
    V[(((G - (20, 20, 0)) / (17, 16, 4)) ** 2).sum(-1) + ndimage.gaussian_filter(rng.standard_normal(V.shape), 2) * 1.4 <= 1] = C["k2"]
    for _ in range(11):
        p = rng.uniform(-11, 11, 2); epine(V, (20 + p[0], 20 + p[1], 1), (20 + p[0] * 1.5, 20 + p[1] * 1.5, rng.uniform(8, 22)), rng.uniform(1.6, 3), .5, int(rng.choice([C["o3"], C["L_orange"], C["o2"], C["o4"]])))
    sauver("gisement", V)


# ------------------------------------------------------------------ méchas : un torse par modèle, membres communs
def torse(nom, l, L, h, teintes, sombre, accent, graine, large=0, antenne=False, sac=0):
    rng = np.random.default_rng(graine); n = l + 14 + large * 2; n += 1 - n % 2; V = vide(n, L + 10 + sac, h + 18); c = n // 2; y0 = sac + 2; m = l // 2
    coque(V, interp([(y0, m * .8), (y0 + 5, m), (y0 + L * .6, m), (y0 + L, m * .62)]), interp([(y0, h * .42), (y0 + L * .5, h * .5), (y0 + L, h * .3)]), interp([(y0, h * .34), (y0 + L * .6, h * .48), (y0 + L, h * .36)]), h // 2 + 2, 1.55)
    panneaux(V, teintes, rng, (5, 6, 5), sombre, V == 1)
    zc = h // 2 + 3                                                             # verrière, avec le pilote derrière
    for y in range(y0 + int(L * .55), y0 + L + 1):
        for z in range(zc - 1, zc + int(h * .34)):
            col = np.nonzero(V[c:, y, z])[0]
            if len(col) == 0: continue
            for x in range(-min(int(col.max()), 6), min(int(col.max()), 6) + 1):
                q = np.nonzero(V[c + x, :, z])[0]
                if len(q): V[c + x, q.max(), z] = C["b1"] if (x + z) % 5 else C["b3"]
    y = y0 + L - 1
    for x, z, k in ((0, zc + 3, "o4"), (-1, zc + 3, "o4"), (1, zc + 3, "o4"), (0, zc + 4, "blanc"), (-1, zc + 4, "blanc"), (1, zc + 4, "blanc"), (0, zc + 1, "o2"), (-1, zc + 1, "o2"), (1, zc + 1, "o2"), (0, zc + 2, "o2")):
        q = np.nonzero(V[c + x, :, z])[0]
        if len(q): V[c + x, q.max(), z] = C[k]
    boite(V, (m - 1, m + 5 + large), (y0 + 4, y0 + L - 6), (zc - 3, zc + 6), sombre); boite(V, (m, m + 5 + large), (y0 + 5, y0 + L - 7), (zc + 5, zc + 7), accent)          # épaules
    boite(V, (0, m - 2), (y0 - 2 - sac, y0 + 2), (4, h - 2), C["g2"]); boite(V, (2, m - 3), (y0 - 2 - sac, y0 - 1 - sac), (6, h - 6), C["g1"])                                  # sac dorsal
    boite(V, (2, m - 3), (y0 - 2 - sac, y0 + 1), (h - 2, h + 1), accent); boite(V, (3, 5), (y0 - 1, y0 + 1), (h + 1, h + 6), C["g3"]); boite(V, (3, 5), (y0 - 1, y0 + 1), (h + 5, h + 6), C["L_orange"])
    boite(V, (m - 4, m - 2), (y0 + L - 5, y0 + L - 1), (2, 5), C["g2"]); V[c + m - 3, y0 + L, 3] = V[c - m + 3, y0 + L, 3] = C["PHARE"]
    if antenne: V[c + 5, y0 + 5, h:h + 14] = C["g5"]; V[c + 5, y0 + 5, h + 14] = C["L_rouge"]; boite(V, (0, 3), (y0 + 6, y0 + 9), (h, h + 7), C["g4"]); boite(V, (0, 4), (y0 + 9, y0 + 10), (h + 3, h + 8), C["L_cyan"])
    greebles(V, 26, [C["g3"], C["g2"], accent], rng, (y0 + 1, y0 + int(L * .5)), (3, 3, 1)); sauver(nom, V, not antenne)

def membres():
    V = vide(9, 18, 9); boite(V, (0, 4), (0, 18), (1, 8), C["g2"]); boite(V, (0, 3), (2, 16), (0, 9), C["g4"]); boite(V, (3, 5), (5, 13), (2, 7), C["o2"]); boite(V, (0, 5), (0, 3), (2, 7), C["g3"]); sauver("mecha_cuisse", V)
    V = vide(9, 18, 9); boite(V, (0, 3), (0, 18), (1, 7), C["g2"]); boite(V, (0, 4), (4, 15), (3, 9), C["g5"]); boite(V, (0, 1), (5, 14), (8, 9), C["o2"]); boite(V, (0, 5), (0, 3), (2, 7), C["g3"]); sauver("mecha_tibia", V)
    V = vide(15, 21, 6); boite(V, (0, 6), (4, 17), (0, 3), C["g2"]); boite(V, (0, 4), (6, 14), (3, 6), C["g3"]); boite(V, (1, 6), (15, 21), (0, 3), C["g4"]); boite(V, (0, 4), (0, 5), (0, 3), C["g4"]); boite(V, (2, 5), (19, 21), (1, 3), C["o2"]); sauver("mecha_pied", V)
    V = vide(13, 24, 13); boite(V, (0, 4), (0, 10), (3, 10), C["g3"]); boite(V, (0, 6), (9, 19), (1, 12), C["g2"]); boite(V, (0, 5), (10, 18), (0, 13), C["o2"]); boite(V, (0, 5), (19, 23), (2, 11), C["g4"]); boite(V, (5, 6), (12, 16), (5, 8), C["L_orange"]); sauver("mecha_bras_foreuse", V)
    V = vide(13, 20, 13); G = grille(*V.shape); q = np.hypot(G[..., 0] - 6, G[..., 2] - 6); a = np.arctan2(G[..., 0] - 6, G[..., 2] - 6); r = 6.2 * (1 - G[..., 1] / 20) + .4
    V[q <= r] = C["g4"]; V[(q <= r) & (np.sin(a * 2 + G[..., 1] * .9) > .35)] = C["g6"]; V[(q <= r) & (np.sin(a * 2 + G[..., 1] * .9) < -.7)] = C["g2"]; sauver("mecha_foret", V)
    V = vide(15, 30, 13); boite(V, (0, 3), (0, 18), (3, 10), C["g3"]); boite(V, (0, 4), (6, 16), (2, 11), C["g5"]); boite(V, (0, 5), (17, 21), (2, 11), C["g2"]); boite(V, (3, 7), (20, 27), (3, 6), C["o2"]); boite(V, (3, 7), (20, 27), (8, 11), C["o2"]); boite(V, (2, 5), (26, 30), (3, 6), C["g5"]); boite(V, (2, 5), (26, 30), (8, 11), C["g5"]); V[7, 21, 6] = C["L_cyan"]; sauver("mecha_bras_pince", V)

def mechas():
    torse("mecha_belier", 25, 23, 24, [C["o2"], C["o2"], C["o3"], C["o1"]], C["g1"], C["g5"], 81, large=1, sac=3)
    torse("mecha_cabri", 17, 19, 18, [C["g5"], C["g6"], C["g6"], C["g4"]], C["g2"], C["b2"], 82, antenne=True)
    torse("mecha_golem", 31, 25, 27, [C["v2"], C["v2"], C["v1"], C["v3"]], C["g1"], C["o3"], 83, large=2, sac=9); membres()

# ------------------------------------------------------------------ décors des autres planètes
def bloc_roche(nom, t, h, teintes, dessus, graine, colonnes=0, veine=None):
    rng = np.random.default_rng(graine); n = t + 14; V = np.zeros((n, n, h + 6), np.uint8); G = grille(n, n, h + 6).astype(float); x, y, z = G[..., 0] - n / 2, G[..., 1] - n / 2, G[..., 2]
    b = ndimage.gaussian_filter(rng.standard_normal(V.shape), t / 9); b /= b.std()
    if colonnes:                                                                # orgues basaltiques
        m = np.zeros(V.shape, bool)
        for _ in range(colonnes):
            p = rng.normal(0, t * .2, 2); hh = h * rng.uniform(.4, 1) * (1 - np.hypot(*p) / t * .8); m |= (np.abs(x - p[0]) + np.abs(y - p[1]) * .7 <= t * .13) & (z <= hh)
    else: m = np.maximum(np.abs(x), np.abs(y) * .9 + np.abs(x) * .25) / (t * .46) * (1 - .25 * np.sin(z / h * 5)) + (z / h) ** 4 - 1 + b * .13 <= 0
    ton = b * .5 + z / h; V[m] = np.array([C[k] for k in teintes])[np.clip(np.digitize(ton, [.15, .5, .85]), 0, 3)][m]; V[m & (z.astype(int) % 7 == 0) & (colonnes == 0)] = C[teintes[0]]
    V[m & ~np.roll(m, -1, 2)] = C[dessus]
    if veine: f = ndimage.gaussian_filter(rng.standard_normal(V.shape), 3.5); f /= f.std(); V[m & (np.abs(f) < .1)] = C[veine]
    sauver(nom, V)

def champignon(nom, r, h, chap, pois, graine):
    rng = np.random.default_rng(graine); n = r * 2 + 9; n += 1 - n % 2; V = vide(n, n, h + r); G = grille(*V.shape).astype(float); c = n // 2; z = G[..., 2]; q = np.hypot(G[..., 0] - c - np.sin(z / h * 2.2) * 3, G[..., 1] - c)
    V[(q <= r * .16 + 1.6 + 3 * np.exp(-z / 5)) & (z < h)] = C["p3"]; V[(q <= r * .16 + 1.2) & (z < h) & (z.astype(int) % 6 < 2)] = C["p2"]
    d = (q / r) ** 2 + ((z - h) / (r * .52)) ** 2; m = (d <= 1) & (z >= h - 1); V[m] = C[chap[0]]; V[m & (d > .72)] = C[chap[1]]; V[m & (z < h + 1)] = C["p2"]
    V[(q <= r - 2) & (q > r * .25) & (np.abs(z - h + 1) < 1) & (np.sin(np.arctan2(G[..., 1] - c, G[..., 0] - c) * 14) > .2)] = C[pois]
    s = surface(V) & m
    for _ in range(9): a, k = rng.uniform(0, 6.28), rng.uniform(.2, .8) * r; p = (c + k * np.cos(a), c + k * np.sin(a)); V[s & (np.hypot(G[..., 0] - p[0], G[..., 1] - p[1]) < rng.uniform(1.4, 3))] = C[pois]
    sauver(nom, V)

def ossements():
    V = vide(61, 81, 44)
    for i, y in enumerate(range(8, 74, 9)):
        r = 24 - abs(i - 3) * 3
        for t in np.linspace(.05, np.pi * .8, 60):
            for s in (-1, 1): X, Z = int(30 + s * r * np.sin(t)), int(r * 1.35 * (1 - np.cos(t)) * .5); V[max(X - 1, 0):X + 2, y - 1:y + 2, max(Z, 0):Z + 3] = C["k5"] if i % 2 else C["g6"]
    V[28:33, 2:79, 0:4] = C["k5"]; V[28:33, 4:78:5, 3:7] = C["g6"]; sauver("sable_3", V)

def hangar():
    """Le hangar du mode Aventure : fond, murs, sol et plateforme. Agrandi deux fois dans le jeu."""
    rng = np.random.default_rng(77)
    l, L, h = 120, 84, 46
    V = vide(l, L, h)
    V[:, :, 0:2] = C["g3"]                                       # sol en dalles
    for x in range(0, l, 12): V[x, :, 1] = C["g2"]
    for y in range(0, L, 12): V[:, y, 1] = C["g2"]
    for _ in range(260):
        x, y = rng.integers(0, l - 4), rng.integers(0, L - 4); V[x:x + rng.integers(1, 4), y:y + rng.integers(1, 4), 1] = C[["g2", "g4", "g2", "k3"][rng.integers(4)]]
    X, Y = np.meshgrid(np.arange(l), np.arange(L), indexing="ij")
    d = np.hypot(X - 59.5, Y - 38)
    V[:, :, 2][d < 25] = C["g4"]; V[:, :, 2][(d < 25) & (d > 23)] = C["o3"]
    a = (np.arctan2(Y - 38, X - 59.5) * 12 / np.pi).astype(int) % 2 == 0
    V[:, :, 2][(d < 25) & (d > 23) & a] = C["noir"]; V[:, :, 2][(d < 8) & (d > 7)] = C["g6"]
    for s_ in (0, 1):                                            # murs latéraux avec piliers et lampes
        m = slice(0, 4) if s_ == 0 else slice(l - 4, l)
        V[m, :, 2:h] = C["g3"]
        for y in range(4, L, 16):
            p = slice(0, 8) if s_ == 0 else slice(l - 8, l)
            V[p, y:y + 4, 2:h] = C["g4"]
            q = 8 if s_ == 0 else l - 9
            V[q, y + 1:y + 3, 8:36] = C["L_cyan"]; V[p, y:y + 4, 3:6] = C["o3"]; V[p, y:y + 2, 3:6] = C["noir"]
        for _ in range(40):
            y, z = rng.integers(0, L - 6), rng.integers(4, h - 6); V[4 if s_ == 0 else l - 5, y:y + rng.integers(2, 6), z:z + rng.integers(2, 5)] = C[["g2", "g0", "b1", "g3"][rng.integers(4)]]
    V[:, L - 4:L, 2:h] = C["g3"]                                 # fond, avec une grande porte ouverte sur l'espace
    V[16:104, L - 4:L, 4:38] = 0
    V[14:16, L - 5:L, 4:40] = V[104:106, L - 5:L, 4:40] = C["o3"]; V[14:106, L - 5:L, 38:40] = C["o3"]
    for k in range(14, 106, 6): V[k:k + 3, L - 5:L, 38:40] = C["noir"]
    for z in range(4, 40, 6): V[14:16, L - 5:L, z:z + 3] = V[104:106, L - 5:L, z:z + 3] = C["noir"]
    V[20:100:10, L - 5, 41:43] = C["L_orange"]
    def caisse(x, y, w, p, k, c, b):
        V[x:x + w, y:y + p, 2:2 + k] = c; V[x:x + w, y:y + p, 2 + k - 1] = b; V[x, y:y + p, 2:2 + k] = b; V[x + w - 1, y:y + p, 2:2 + k] = b
    caisse(12, 58, 12, 10, 9, C["o1"], C["o2"]); caisse(14, 59, 8, 8, 16, C["b1"], C["b2"]); caisse(12, 46, 9, 9, 8, C["v1"], C["v2"])
    caisse(96, 60, 12, 10, 10, C["r1"], C["r2"]); caisse(98, 48, 8, 9, 7, C["k3"], C["k4"]); caisse(99, 32, 9, 12, 5, C["o1"], C["o2"])
    V[24:28, 60:64, 2:30] = C["g3"]; V[24:58, 60:64, 28:31] = C["o3"]; V[54:58, 60:64, 24:28] = C["g4"]      # grue
    sauver("hangar", V)


def speeders():
    rng = np.random.default_rng(5)
    V = vide(14, 38, 12)                                       # Libellule : moto volante
    V[5:9, 4:34, 3:6] = C["r2"]; V[6:8, 30:38, 3:5] = C["g5"]; V[5:9, 26:31, 6] = C["r3"]; V[6:8, 27:30, 7] = C["L_cyan"]
    V[5:9, 8:14, 6:8] = C["g1"]; V[5:9, 14:20, 6] = C["k1"]; V[4:10, 2:9, 2:7] = C["g3"]; V[5:9, 2:9, 6] = C["o3"]
    V[1:4, 22:34, 2:4] = V[10:13, 22:34, 2:4] = C["g4"]; V[1:4, 30:34, 3] = V[10:13, 30:34, 3] = C["o3"]; V[4, 24:26, 3] = V[9, 24:26, 3] = C["g2"]
    V[5:9, 1, 3:6] = C["REACTEUR"]; V[6:8, 16:19, 7:11] = C["b3"]; V[6:8, 17:19, 11] = C["g6"]; V[6:8, 19, 8:10] = C["b2"]   # pilote
    V[6:8, 37, 4] = C["PHARE"]
    sauver("speeder_libellule", V, miroir=True)
    V = vide(26, 52, 16)                                       # Bourdon : barge de transport
    V[4:22, 4:48, 4:7] = C["o2"]; V[6:20, 46:52, 4:6] = C["o1"]; V[4:22, 4:48, 4] = C["g2"]
    V[0:5, 6:22, 3:7] = V[21:26, 6:22, 3:7] = C["g3"]; V[0:5, 32:44, 3:6] = V[21:26, 32:44, 3:6] = C["g3"]
    V[1:4, 8:20, 7] = V[22:25, 8:20, 7] = C["o3"]; V[1:4, 34:42, 6] = V[22:25, 34:42, 6] = C["o3"]
    V[6:20, 8:32, 7:9] = C["k2"]; V[8:18, 10:30, 8] = 0; V[6:20, 8:32:4, 8] = C["noir"]
    V[9:17, 34:44, 7:12] = C["o3"]; V[9:17, 40:44, 8:11] = C["b3"]; V[10:16, 44, 8:11] = C["b4"]; V[9:17, 34:42, 12] = C["o4"]; V[12:14, 34:36, 13:16] = C["g4"]; V[12:14, 34:36, 15] = C["L_rouge"]
    V[1:4, 5, 4:6] = V[22:25, 5, 4:6] = C["REACTEUR"]; V[7:19, 3, 4:7] = C["g1"]; V[8:18, 51, 5] = C["PHARE"]
    sauver("speeder_bourdon", V, miroir=True)


def blindes():
    """Chars, giravion, leurs canons, le dôme et le canon antiaérien (version 32)."""
    rng = np.random.default_rng(320); OR, KK = [C["o1"], C["o1"], C["o2"]], [C["k2"], C["k3"], C["k3"], C["k4"]]
    # Auroch : un coin blindé posé sur quatre patins magnétiques
    V = vide(38, 62, 22)
    coque(V, interp([(2, 11), (6, 13), (44, 13), (58, 7)]), interp([(2, 5), (8, 7), (40, 7), (59, 1)]), interp([(2, 3), (40, 4), (59, 2)]), 9, 1.6)
    panneaux(V, KK, rng, (5, 8, 4), C["k1"]); dessus(V, (0, 13), (46, 48), C["o2"]); dessus(V, (9, 12), (10, 42), C["o1"])
    for y0, y1 in ((3, 25), (31, 55)):                       # patins, de chaque côté
        boite(V, (12, 19), (y0, y1), (2, 11), C["g2"]); boite(V, (12, 19), (y0 + 1, y1 - 1), (9, 12), C["k3"]); boite(V, (13, 18), (y0 + 2, y1 - 2), (12, 13), C["k4"]); boite(V, (18, 19), (y0 + 3, y1 - 3), (6, 8), C["o2"])
        boite(V, (13, 18), (y0 + 1, y1 - 1), (1, 2), C["L_orange"]); boite(V, (12, 19), (y1 - 1, y1), (3, 6), 0)
    greebles(V, 40, [C["k1"], C["g3"], C["g2"]], rng, (5, 40), (3, 4, 1))
    boite(V, (3, 8), (1, 3), (8, 13), C["g1"]); boite(V, (4, 7), (1, 2), (9, 12), C["REACTEUR"]); boite(V, (5, 8), (55, 56), (9, 10), C["PHARE"])
    V[18:20, 27, 17] = C["TOURELLE"]; sauver("char_auroch", V, miroir=True)
    V = vide(26, 34, 13)                                     # sa tourelle ; le pivot est à une demi-largeur de l'arrière
    coque(V, interp([(0, 8), (5, 12), (18, 12), (30, 6)]), interp([(0, 5), (18, 7), (31, 3)]), interp([(0, 4), (31, 3)]), 4, 1.6); V[:, :, 0] = 0
    panneaux(V, KK, rng, (4, 6, 4), C["k1"]); dessus(V, (4, 7), (4, 9), C["g2"]); boite(V, (4, 7), (5, 8), (11, 13), C["g3"]); boite(V, (4, 6), (7, 8), (11, 12), C["L_cyan"])
    boite(V, (0, 3), (28, 32), (3, 8), C["g2"]); boite(V, (9, 12), (3, 8), (8, 11), C["g2"]); boite(V, (10, 11), (7, 8), (9, 10), C["L_rouge"]); dessus(V, (0, 2), (12, 22), C["o2"]); sauver("char_auroch_tourelle", V, miroir=True)
    V = vide(11, 40, 9); boite(V, (0, 4), (0, 9), (1, 8), C["g3"]); boite(V, (0, 2), (8, 34), (3, 6), C["g5"])
    for y in (11, 17, 23): boite(V, (0, 3), (y, y + 3), (2, 7), C["g2"]); boite(V, (0, 3), (y + 1, y + 2), (4, 5), C["L_orange"])
    boite(V, (0, 3), (33, 39), (2, 7), C["g1"]); boite(V, (0, 1), (38, 40), (4, 5), C["L_orange"]); sauver("arme_canon_char", V)
    # Hérisson : plus court, plus haut, radar dans le dos
    V = vide(32, 48, 22); VT = [C["v1"], C["v2"], C["v2"], C["g3"]]
    coque(V, interp([(1, 10), (5, 11), (34, 11), (45, 6)]), interp([(1, 6), (30, 7), (46, 1)]), interp([(1, 3), (46, 2)]), 8, 1.6); panneaux(V, VT, rng, (4, 7, 4), C["g1"])
    for y0, y1 in ((2, 13), (17, 28), (32, 43)): boite(V, (10, 16), (y0, y1), (2, 10), C["g2"]); boite(V, (10, 16), (y0 + 1, y1 - 1), (9, 11), C["v1"]); boite(V, (11, 15), (y0 + 1, y1 - 1), (1, 2), C["L_vert"])
    greebles(V, 26, [C["g1"], C["g3"]], rng, (3, 34), (3, 3, 1)); dessus(V, (0, 10), (36, 37), C["o3"])
    boite(V, (3, 7), (0, 2), (7, 12), C["g1"]); boite(V, (4, 6), (0, 1), (8, 11), C["REACTEUR"]); boite(V, (4, 6), (43, 44), (8, 9), C["PHARE"]); V[15:17, 20, 16] = C["TOURELLE"]; sauver("char_herisson", V, miroir=True)
    V = vide(22, 26, 22); boite(V, (0, 8), (2, 20), (0, 7), C["v2"]); boite(V, (0, 7), (18, 22), (1, 5), C["v1"]); boite(V, (7, 10), (5, 17), (1, 9), C["g3"]); boite(V, (8, 10), (4, 16), (8, 10), C["v1"]); boite(V, (0, 6), (4, 14), (7, 8), C["g2"])
    boite(V, (0, 1), (2, 4), (7, 14), C["g3"])                # antenne radar
    for x in range(-8, 9): V[11 + x - (x > 0), 1 + (abs(x) > 5), 13:20] = C["g5"] if x % 4 else C["o3"]
    boite(V, (0, 3), (20, 21), (5, 7), C["b3"]); sauver("char_herisson_tourelle", V, miroir=True)
    V = vide(17, 30, 13); boite(V, (0, 7), (0, 9), (2, 10), C["g3"]); boite(V, (0, 5), (1, 8), (10, 12), C["o1"])
    for z in (3, 8):
        boite(V, (4, 6), (8, 28), (z, z + 2), C["g5"]); boite(V, (3, 7), (24, 27), (z - 1, z + 3), C["g2"]); boite(V, (4, 6), (28, 29), (z, z + 2), C["L_jaune"])
    sauver("arme_quadritube", V)
    V = vide(17, 22, 12); boite(V, (0, 3), (3, 10), (0, 3), C["g2"])
    for z in (3, 8):
        for x in (1, 5): boite(V, (x, x + 3), (1, 19), (z, z + 3), C["g5"]); boite(V, (x, x + 3), (4, 6), (z, z + 3), C["b2"]); boite(V, (x + 1, x + 2), (19, 21), (z + 1, z + 2), C["L_cyan"])
    boite(V, (0, 8), (9, 11), (2, 12), C["g2"]); sauver("arme_missiles_sol", V)
    # Martinet : giravion à quatre rotors carénés
    V = vide(62, 66, 24); BL = [C["g3"], C["g4"], C["g3"], C["b1"]]
    coque(V, interp([(0, 1.5), (14, 2.6), (24, 6), (48, 7), (58, 5), (65, 1)]), interp([(0, 2), (22, 4), (34, 7), (50, 6), (64, 1)]), interp([(0, 2), (24, 5), (50, 6), (64, 2)]), 9, None, 2.2); panneaux(V, BL, rng, (3, 6, 4), C["g1"])
    G = grille(*V.shape); X = np.abs(G[..., 0] - 30.5); Y = G[..., 1]; Z = G[..., 2]
    V[(((X / 5.2) ** 2 + ((Y - 52) / 9) ** 2 + ((Z - 12) / 5.5) ** 2) <= 1) & (Z > 10)] = C["b3"]; V[(X < 1) & (Y > 44) & (Y < 61) & (V > 0) & (Z > 13)] = C["g2"]
    for cx, cy, r in ((19.5, 40, 10.5), (15.5, 11, 7.5)):          # anneaux : deux grands devant, deux petits derrière
        q = np.hypot(X - cx, Y - cy); V[(q <= r) & (q > r - 2) & (Z >= 9) & (Z < 14)] = C["g4"]; V[(q <= r) & (q > r - 1.2) & (Z == 11)] = C["b3"]; V[(q <= r - 1) & (q > r - 2) & (Z == 9)] = C["L_cyan"]; V[(q <= 1.6) & (Z >= 9) & (Z < 13)] = C["g1"]
        V[(X > 3) & (X < cx - r + 1.5) & (np.abs(Y - cy) < 2.4) & (Z >= 10) & (Z < 13)] = C["g2"]; V[(np.abs(Y - cy) < .8) & (X < cx + r - 1) & (X > cx - r + 1) & (Z == 9)] = C["g2"]
        V[(np.abs(X - cx) < .7) & (Y == cy) & (Z == 14)] = C["TOURELLE"]
    boite(V, (0, 1), (0, 8), (11, 22), C["g3"]); boite(V, (0, 1), (0, 8), (19, 21), C["b3"]); boite(V, (0, 2), (22, 32), (15, 18), C["g2"]); boite(V, (1, 2), (22, 23), (15, 17), C["REACTEUR"])
    boite(V, (4, 6), (30, 50), (1, 2), C["g2"]); boite(V, (4, 5), (34, 36), (2, 5), C["g2"]); boite(V, (4, 5), (45, 47), (2, 5), C["g2"]); boite(V, (1, 2), (63, 64), (8, 9), C["PHARE"]); sauver("giravion_martinet", V, miroir=True)
    V = vide(21, 21, 2); G = grille(*V.shape); q = np.hypot(G[..., 0] - 10, G[..., 1] - 10); a = np.degrees(np.arctan2(G[..., 1] - 10, G[..., 0] - 10)) % 72
    V[(q <= 9.4) & (a < 17) & (G[..., 2] == 0)] = C["g2"]; V[(q <= 9.4) & (q > 7.6) & (a < 17) & (G[..., 2] == 0)] = C["o3"]; V[q <= 2] = C["g4"]; sauver("rotor", V)
    # Dôme : une aiguille et trois émetteurs
    V = vide(57, 57, 62); dalle(V, 4); G = grille(*V.shape); q = np.hypot(G[..., 0] - 28, G[..., 1] - 28); z = G[..., 2]
    V[(q <= 15 - z * .3) & (z >= 3) & (z < 18)] = C["g3"]; V[(q <= 15 - z * .3) & (q > 14 - z * .3) & ((z == 8) | (z == 13))] = C["L_cyan"]; V[(q <= 7) & (z >= 18) & (z < 22)] = C["g5"]
    for h in range(22, 50, 7): V[(q <= 4) & (z >= h) & (z < h + 5)] = C["g4"]; V[(q <= 6) & (z >= h + 5) & (z < h + 7)] = C["b1"]; V[(q <= 6) & (q > 5) & (z == h + 5)] = C["L_bleu"]
    V[(((G - (28, 28, 54)) / (6, 6, 6)) ** 2).sum(-1) <= 1] = C["L_cyan"]; V[(((G - (28, 28, 54)) / (6, 6, 6)) ** 2).sum(-1) <= .45] = C["L_blanc"]
    for t in range(3):
        x, y = int(28 + 21 * np.cos(t * 2.0944 + .52)), int(28 + 21 * np.sin(t * 2.0944 + .52)); pilier(V, x, y, 3, 20, 3, C["g4"]); pilier(V, x, y, 20, 22, 4, C["g2"]); pilier(V, x, y, 22, 26, 2, C["L_cyan"]); pilier(V, x, y, 11, 13, 4, C["o2"])
    sauver("dome_bouclier", V)
    V = vide(41, 41, 30); dalle(V, 5); G = grille(*V.shape); q = np.hypot(G[..., 0] - 20, G[..., 1] - 20); z = G[..., 2]
    V[(q <= 14 - (z - 3) * .3) & (z >= 3) & (z < 18)] = C["g3"]; V[(q > 10) & (q <= 11.2) & (z == 11)] = C["o3"]; V[(q <= 10) & (z >= 18) & (z < 23)] = C["g5"]; V[(q > 9) & (q <= 10) & (z == 20)] = C["L_jaune"]; V[(q <= 7) & (z >= 23) & (z < 26)] = C["g2"]
    for x, y in ((6, 6), (34, 34)): V[x - 3:x + 4, y - 3:y + 4, 3:9] = C["o1"]; V[x - 3:x + 4, y - 3:y + 4, 8] = C["o2"]
    pilier(V, 34, 7, 3, 24, 1, C["g4"]); V[31:38, 6:8, 19:26] = C["g5"]; V[34, 8, 22] = C["L_rouge"]; sauver("antiaerien_base", V)


def armement():
    """Armes communes aux vaisseaux et aux machines au sol. Le canon pointe vers les y croissants."""
    def socle(l, L, h, r=3): V = vide(l, L, h); boite(V, (0, r), (1, 6), (0, 2), C["g2"]); return V
    V = socle(9, 17, 7); boite(V, (0, 3), (1, 8), (2, 5), C["g4"]); boite(V, (1, 3), (8, 15), (2, 4), C["g5"]); boite(V, (1, 3), (13, 16), (2, 4), C["g2"]); boite(V, (0, 1), (2, 7), (5, 6), C["L_cyan"]); sauver("arme_impulsion", V)
    V = socle(11, 14, 8); boite(V, (0, 4), (1, 7), (2, 6), C["o1"]); boite(V, (0, 4), (6, 12), (2, 6), C["g3"]); boite(V, (0, 3), (11, 13), (3, 5), C["noir"]); boite(V, (0, 4), (7, 8), (2, 6), C["L_jaune"]); boite(V, (0, 2), (2, 6), (6, 7), C["g5"]); sauver("arme_grenaille", V)
    V = socle(11, 17, 9); boite(V, (0, 2), (1, 11), (2, 5), C["g3"]); boite(V, (2, 5), (1, 8), (2, 6), C["r2"]); boite(V, (2, 5), (3, 4), (2, 6), C["o3"]); boite(V, (0, 1), (10, 16), (3, 4), C["g5"]); boite(V, (0, 2), (14, 16), (2, 5), C["g1"]); boite(V, (0, 1), (15, 16), (5, 6), C["L_orange"]); sauver("arme_flammes", V)
    V = socle(13, 14, 10); boite(V, (0, 5), (1, 12), (2, 8), C["g4"]); boite(V, (0, 5), (5, 6), (2, 8), C["r2"])
    for x in (1, 3):
        for z in (3, 6): boite(V, (x, x + 1), (11, 13), (z, z + 1), C["L_rouge"])
    sauver("arme_roquettes", V)
    V = socle(9, 17, 9); boite(V, (0, 3), (1, 7), (2, 6), C["p1"]); boite(V, (0, 1), (6, 15), (3, 4), C["g5"])
    for y in (8, 11, 14): boite(V, (0, 3), (y, y + 1), (2, 6), C["p2"])
    boite(V, (0, 1), (15, 17), (3, 4), C["L_violet"] if "L_violet" in C else C["L_cyan"]); boite(V, (0, 1), (2, 6), (6, 7), C["L_cyan"]); sauver("arme_arc", V)
    V = socle(11, 15, 10); boite(V, (0, 3), (1, 13), (2, 6), C["g3"]); boite(V, (0, 4), (3, 8), (3, 9), C["v1"]); boite(V, (0, 2), (4, 7), (9, 10), C["L_vert"]); boite(V, (0, 2), (12, 14), (3, 5), C["noir"]); sauver("arme_grenades", V)
    V = socle(9, 27, 8); boite(V, (0, 3), (1, 9), (2, 6), C["b1"]); boite(V, (1, 3), (8, 25), (2, 5), C["g5"]); boite(V, (0, 1), (8, 24), (3, 4), C["L_cyan"])
    for y in (11, 16, 21): boite(V, (1, 4), (y, y + 2), (2, 6), C["g2"])
    sauver("arme_rail", V)


def lasers():
    """Gros lasers qui chargent : un canon entouré de bobines."""
    V = vide(13, 26, 11); boite(V, (0, 4), (1, 9), (0, 5), C["g3"]); boite(V, (0, 3), (1, 8), (5, 7), C["g5"]); boite(V, (0, 3), (8, 22), (2, 6), C["g4"])
    for y in (10, 14, 18): boite(V, (0, 5), (y, y + 2), (1, 7), C["g2"]); boite(V, (0, 5), (y, y + 1), (3, 5), C["L_rouge"])
    boite(V, (0, 2), (21, 25), (3, 5), C["L_rouge"]); boite(V, (2, 4), (21, 24), (2, 6), C["g1"]); sauver("arme_rayon", V)
    V = vide(21, 36, 15); boite(V, (0, 8), (1, 14), (0, 6), C["g3"]); boite(V, (0, 7), (2, 13), (6, 9), C["g5"]); boite(V, (0, 2), (3, 12), (9, 11), C["L_violet"] if "L_violet" in C else C["L_cyan"])
    boite(V, (0, 4), (13, 31), (2, 8), C["g4"]); boite(V, (8, 9), (4, 11), (2, 5), C["o2"])
    for y in (15, 20, 25): boite(V, (0, 7), (y, y + 3), (1, 9), C["g2"]); boite(V, (0, 7), (y + 1, y + 2), (3, 7), C["L_violet"] if "L_violet" in C else C["L_cyan"])
    boite(V, (2, 5), (30, 34), (2, 8), C["g1"]); boite(V, (0, 2), (30, 35), (4, 6), C["L_violet"] if "L_violet" in C else C["L_cyan"]); sauver("tourelle_rayon", V)

def impulsions():
    """Lance-roquettes ionique et lance-grenades magnétique."""
    V = vide(13, 15, 10); boite(V, (0, 3), (1, 6), (0, 2), C["g2"]); boite(V, (0, 5), (1, 12), (2, 8), C["g5"]); boite(V, (0, 5), (4, 5), (2, 8), C["b2"]); boite(V, (0, 5), (8, 9), (2, 8), C["b2"])
    for x in (1, 3):
        for z in (3, 6): boite(V, (x, x + 1), (11, 14), (z, z + 1), C["L_cyan"])
    sauver("arme_impulsion_roquettes", V)
    V = vide(11, 17, 11); boite(V, (0, 3), (1, 6), (0, 2), C["g2"]); boite(V, (0, 3), (1, 13), (2, 7), C["g3"]); boite(V, (0, 5), (4, 6), (1, 9), C["o2"]); boite(V, (0, 5), (8, 10), (1, 9), C["o2"])
    boite(V, (0, 4), (12, 15), (2, 8), C["g1"]); boite(V, (0, 2), (13, 16), (4, 6), C["L_orange"]); boite(V, (0, 2), (2, 11), (7, 8), C["L_orange"]); sauver("arme_magnetique", V)

def tourelles_geantes():
    V = vide(29, 44, 15)                                       # triple canon du vaisseau colossal
    boite(V, (0, 13), (3, 20), (0, 7), C["g3"]); boite(V, (0, 11), (1, 20), (2, 9), C["g4"]); boite(V, (0, 9), (3, 18), (9, 11), C["g5"]); boite(V, (0, 4), (4, 9), (11, 13), C["g2"]); boite(V, (0, 3), (8, 9), (11, 13), C["L_orange"])
    boite(V, (0, 14), (6, 8), (1, 7), C["o2"]); boite(V, (9, 11), (12, 14), (9, 10), C["L_rouge"])
    for a, b in ((0, 2), (6, 10)):
        boite(V, (a, b), (18, 40), (4, 8), C["g4"]); boite(V, (a, b), (20, 28), (3, 9), C["g3"]); boite(V, (a, b), (38, 42), (3, 9), C["g2"]); boite(V, (a, b), (41, 43), (5, 7), C["L_orange"])
    sauver("tourelle_titan", V)
    V = vide(19, 60, 15)                                       # lance solaire : un long tube et ses anneaux
    boite(V, (0, 9), (1, 20), (0, 8), C["g3"]); boite(V, (0, 7), (0, 18), (6, 11), C["g5"]); boite(V, (0, 3), (3, 14), (11, 13), C["L_jaune"])
    boite(V, (0, 4), (18, 56), (3, 10), C["g4"]); boite(V, (0, 2), (18, 58), (9, 11), C["L_jaune"])
    for y in (24, 33, 42, 51): boite(V, (0, 7), (y, y + 3), (1, 12), C["g2"]); boite(V, (4, 7), (y + 1, y + 2), (6, 8), C["L_orange"])
    boite(V, (0, 5), (56, 59), (2, 11), C["g6"]); boite(V, (0, 2), (58, 60), (5, 9), C["L_jaune"]); sauver("tourelle_lance", V)


def drones():
    V = vide(20, 18, 9)                                        # combat : flèche à deux canons
    boite(V, (0, 3), (3, 15), (3, 6), C["g4"]); boite(V, (0, 2), (12, 18), (3, 5), C["b2"]); boite(V, (0, 1), (9, 14), (6, 7), C["L_cyan"])
    boite(V, (3, 8), (4, 9), (3, 5), C["g3"]); boite(V, (7, 9), (3, 14), (3, 5), C["b1"]); boite(V, (7, 8), (13, 17), (3, 4), C["g1"])
    boite(V, (0, 2), (1, 3), (3, 5), C["REACTEUR"]); boite(V, (7, 9), (2, 3), (3, 5), C["REACTEUR"]); sauver("drone_combat", V)
    V = vide(18, 18, 12)                                       # mineur : boule jaune, pinces et foret
    boite(V, (0, 5), (4, 13), (3, 9), C["o3"]); boite(V, (0, 4), (3, 14), (4, 8), C["o2"]); boite(V, (0, 3), (12, 14), (6, 8), C["L_jaune"])
    boite(V, (5, 7), (6, 11), (4, 7), C["g2"]); boite(V, (5, 7), (11, 17), (3, 5), C["g4"]); boite(V, (0, 1), (13, 18), (4, 5), C["g6"])
    boite(V, (0, 3), (5, 11), (9, 11), C["k3"]); boite(V, (1, 3), (2, 3), (5, 7), C["REACTEUR"]); sauver("drone_mineur", V)
    V = vide(18, 16, 11)                                       # secours : blanc, croix verte
    boite(V, (0, 5), (3, 12), (3, 7), C["g6"]); boite(V, (0, 4), (4, 11), (7, 8), C["g5"]); boite(V, (0, 1), (5, 10), (8, 9), C["L_vert"]); boite(V, (0, 3), (7, 8), (8, 9), C["L_vert"])
    boite(V, (5, 8), (6, 9), (4, 6), C["g3"]); boite(V, (3, 4), (12, 15), (3, 5), C["g4"]); boite(V, (0, 2), (2, 3), (4, 6), C["REACTEUR"]); sauver("drone_secours", V)


def bandits_sol():
    V = vide(16, 36, 16)                                       # motard
    V[6:10, 4:32, 3:6] = C["g1"]; V[7:9, 28:36, 3:5] = C["r1"]; V[5:11, 22:29, 5:7] = C["r2"]; V[6:10, 23:28, 7] = C["noir"]
    V[4:12, 2:10, 2:7] = C["g2"]; V[5:11, 1, 3:6] = C["REACTEUR"]; V[1:4, 18:30, 2:4] = V[12:15, 18:30, 2:4] = C["g3"]
    for y in (20, 24, 28): V[0:2, y, 3:6] = V[14:16, y, 3:6] = C["g5"]                      # pointes
    V[6:10, 14:18, 6:11] = C["k2"]; V[6:10, 15:18, 11:14] = C["r3"]; V[6:10, 18, 11:13] = C["L_jaune"]; V[7:9, 35, 3:5] = C["L_rouge"]
    sauver("hostile_motard", V, miroir=True)
    V = vide(24, 22, 11)                                       # drone
    boite(V, (0, 5), (5, 17), (3, 8), C["g2"]); boite(V, (0, 4), (6, 16), (8, 9), C["r2"]); boite(V, (0, 2), (16, 19), (4, 7), C["L_rouge"])
    boite(V, (5, 8), (10, 12), (5, 6), C["g4"]); boite(V, (7, 12), (6, 16), (5, 7), C["g3"]); boite(V, (8, 11), (7, 15), (7, 8), C["noir"]); boite(V, (0, 1), (8, 14), (1, 3), C["g5"]); sauver("hostile_drone", V)
    V = vide(27, 27, 17); X, Y = np.meshgrid(np.arange(27) - 13, np.arange(27) - 13, indexing="ij"); d = np.maximum(np.abs(X), np.abs(Y)) + np.minimum(np.abs(X), np.abs(Y)) * .4
    for z in range(17): V[:, :, z][d < 13.5 - z * .55] = C["k3"] if z % 4 else C["k2"]        # tourelle blindée
    V[:, :, 15:][d < 5] = C["g2"]; V[12:15, 26 - 4:26, 3:8] = C["r2"]; V[12:15, 1:5, 3:8] = C["r2"]; V[:, :, 9][(d < 9.5) & (d > 7.5)] = C["L_rouge"]
    sauver("hostile_tourelle", V)
    rng = np.random.default_rng(31); V = vide(64, 64, 40); c = 31.5   # camp : palissade, tente, mât
    for k in range(40):
        a = k / 40 * 2 * np.pi
        if abs(np.sin(a / 2 + .2)) < .16: continue                                              # entrée
        x, y = int(c + np.cos(a) * 28), int(c + np.sin(a) * 28); hh = int(rng.integers(9, 15)); V[x - 1:x + 2, y - 1:y + 2, 0:hh] = C[["k3", "k4", "g2", "r1"][rng.integers(4)]]
    for z in range(16):
        w = 11 - int(z * .7); V[18:44, 32 - w:32 + w, z] = C["r1"] if z % 5 else C["r2"]
    V[18:44, 31:33, 0:8] = C["noir"]; V[42:44, 26:38, 0:7] = C["noir"]
    V[46:52, 44:52, 0:7] = C["o2"]; V[46:52, 44:52, 6] = C["o3"]; V[12:18, 14:20, 0:9] = C["g3"]; V[13:17, 15:19, 9] = C["L_orange"]
    V[50, 14, 0:38] = C["g4"]; V[50, 15:28, 27:37] = C["noir"]; V[50, 18:25, 30:35] = C["blanc"]; V[50, 19:21, 32:34] = V[50, 22:24, 32:34] = C["noir"]
    sauver("camp_bandit", V)


def jetons():
    """Morceau de minerai flottant."""
    V = vide(7, 7, 6); g = grille(7, 7, 6); d = np.abs(g - np.array([3, 3, 2.5])).sum(-1)
    V[d < 4.3] = C["g6"]; V[(d < 4.3) & (g[..., 2] > 3)] = C["blanc"]; V[(d < 4.3) & (g[..., 2] < 2)] = C["g5"]
    sauver("morceau", V)


def recolte():
    """Blocs de minerai (teintés par le jeu), bras articulé, harpon, benne et hotte des méchas."""
    for i, (nx, ny, nz) in enumerate([(9, 8, 7), (8, 9, 8), (10, 8, 6)], 1):
        rng = np.random.default_rng(700 + i); V = vide(nx, ny, nz); G = grille(nx, ny, nz); c = (np.array([nx, ny, nz]) - 1) / 2
        d = ((np.abs(G - c) / (c + .35)) ** 2.4).sum(-1) + rng.normal(0, .16, (nx, ny, nz))
        m = d < 1.12; V[m] = np.array([C["k3"], C["g3"], C["g2"]])[rng.integers(0, 3, (nx, ny, nz))][m]
        n = rng.normal(size=3); n /= np.linalg.norm(n); veine = np.abs(((G - c) * n).sum(-1)) < 1.3          # une veine claire en travers
        V[m & veine] = C["g6"]; V[m & veine & (rng.random((nx, ny, nz)) < .35)] = C["blanc"]; V[m & (rng.random((nx, ny, nz)) < .08)] = C["g6"]
        sauver("bloc_%d" % i, V)
    V = vide(5, 20, 5); V[1:4, :, 1:4] = C["o3"]; V[:, 0:3, :] = C["g4"]; V[:, 17:20, :] = C["g4"]; V[1:4, 3:17, 0] = C["o2"]                          # segment de bras
    for y in (7, 8, 12, 13): V[1:4, y, 1:4] = C["noir"]
    V[2, 9:11, 4] = C["L_blanc"]; sauver("bras_segment", V)
    V = vide(5, 9, 3); V[1:4, 0:3, :] = C["g5"]; V[0:3, 3:6, :] = C["o3"]; V[0:2, 5:8, :] = C["g6"]; V[1:3, 7:9, 1:2] = C["blanc"]; sauver("bras_doigt", V)
    V = vide(7, 18, 7); V[2:5, 0:12, 2:5] = C["g4"]; V[3, 10:18, 3] = C["g6"]; V[2:5, 12:15, 2:5] = C["g5"]; V[1:6, 0:3, 1:6] = C["o2"]                 # harpon et ses barbes
    for k in range(4): V[3, 14 - k, 3 + k - 0] = V[3, 14 - k, 3 - k] = V[3 + k, 14 - k, 3] = V[3 - k, 14 - k, 3] = C["r2"]
    sauver("harpon", V)
    V = vide(30, 22, 15); V[:, :, :] = C["o2"]; V[2:28, 2:20, 2:] = 0; V[:, :, 0:2] = C["g2"]                                                          # benne ouverte
    for x in range(30):
        for z in range(9, 13):
            if (x + z) % 6 < 3: V[x, 0:2, z][V[x, 0:2, z] > 0] = C["noir"]; V[x, 20:22, z][V[x, 20:22, z] > 0] = C["noir"]
    for x in (0, 1, 28, 29): V[x, :, 13:15] = C["g4"]; V[x, 0:2, :] = V[x, 20:22, :] = C["g3"]
    V[2:28, 2:20, 2] = C["g1"]; V[14:16, 0, 4:7] = V[14:16, 21, 4:7] = C["L_orange"]; sauver("benne", V)
    V = vide(20, 11, 15); V[:, :, :] = C["g3"]; V[2:18, 2:9, 2:] = 0; V[:, 0:1, 3:5] = C["o2"]; V[:, 0:1, 9:11] = C["o2"]; V[0:2, :, 13:15] = V[18:20, :, 13:15] = C["g4"]; V[2:18, 2:9, 2] = C["g1"]
    V[4:6, 0, 6:8] = V[14:16, 0, 6:8] = C["L_rouge"]; sauver("mecha_hotte", V)


def decors():
    bloc_roche("basalte_1", 28, 22, ["noir", "k1", "k2", "g2"], "g2", 91, 26); bloc_roche("basalte_2", 40, 40, ["noir", "k1", "k2", "g2"], "g2", 92, 34, "L_orange"); bloc_roche("basalte_3", 26, 30, ["r0", "k1", "k2", "k3"], "k3", 93, 0, "L_rouge")
    champignon("spore_1", 17, 26, ("t2", "t3"), "L_vert", 94); champignon("spore_2", 25, 48, ("p2", "nuit"), "L_rose", 95); champignon("spore_3", 10, 15, ("vi1", "vi2"), "L_cyan", 96)
    bloc_roche("sable_1", 32, 26, ["o0", "o1", "o1", "o2"], "k5", 97); bloc_roche("sable_2", 26, 54, ["o0", "o1", "o1", "o2"], "k5", 98); ossements()
    rng = np.random.default_rng(99); V = vide(37, 37, 34); V[(((grille(*V.shape) - (18, 18, 0)) / (15, 14, 4)) ** 2).sum(-1) <= 1] = C["g2"]                                     # filon : cristaux rares
    for _ in range(9): p = rng.uniform(-9, 9, 2); epine(V, (18 + p[0], 18 + p[1], 1), (18 + p[0] * 1.7, 18 + p[1] * 1.7, rng.uniform(14, 31)), rng.uniform(1.8, 3.2), .5, int(rng.choice([C["vi2"], C["L_cyan"], C["vi1"], C["b4"]])))
    sauver("filon", V)

# ------------------------------------------------------------------ habitats en orbite et caravane
def habitat_anneau():
    """Grande roue habitée : jardins sous verrière à l'intérieur de l'anneau, moyeu et quais."""
    rng = np.random.default_rng(401); V = vide(201, 201, 64); c = 100; G = grille(*V.shape).astype(np.float32); X = G[..., 0] - c; Y = G[..., 1] - c; z = G[..., 2]
    r = np.hypot(X, Y); a = np.degrees(np.arctan2(Y, X)) % 360
    tore = ((r - 82) / 14) ** 2 + ((z - 30) / 11) ** 2; V[tore <= 1] = C["g5"]
    m = V > 0; alea = rng.integers(0, 5, 8192)[((a // 5).astype(int) * 11 + (z // 5).astype(int) * 3 + (r // 7).astype(int)) % 8192]
    V[m] = np.array([C["g4"], C["g5"], C["g5"], C["g6"], C["g4"]])[alea][m]; V[m & ((a % 15) < .9)] = C["g2"]
    vitre = m & (r < 76) & (z > 24) & (z < 37); V[vitre] = C["b3"]; V[vitre & ((a % 7.5) < 1)] = C["g3"]                  # verrières tournées vers le moyeu
    serre = vitre & ((a // 30).astype(int) % 2 == 0) & ((a % 7.5) >= 1); V[serre] = C["v3"]; V[serre & (rng.random(V.shape) < .18)] = C["L_vert"]
    V[m & (tore > .8) & (np.abs(z - 30) < 1.2) & (r > 90) & ((a % 6) < 3)] = C["L_jaune"]; V[m & (z > 38) & (np.abs(r - 82) < 1.5)] = C["o2"]
    V[(r < 18) & (np.abs(z - 30) < 16)] = C["g4"]; V[(r < 18) & (np.abs(z - 30) < 16) & ((z % 8) < 1)] = C["g2"]; V[(r < 24) & (np.abs(z - 30) < 5)] = C["g5"]; V[(r < 24) & (r > 22) & (np.abs(z - 30) < 1) & ((a % 12) < 7)] = C["L_cyan"]
    for k in range(6):
        t = np.radians(60 * k); d = np.abs(X * np.sin(t) - Y * np.cos(t)); q = X * np.cos(t) + Y * np.sin(t); b = (d < 3.2) & (q > 16) & (q < 72) & (np.abs(z - 30) < 3); V[b] = C["g3"]; V[b & ((q % 9) < 2)] = C["o2"]
    for h, w in ((46, 9), (52, 5), (58, 2)): V[(r < w) & (z >= 44) & (z < h + 5)] = C["g5"]
    V[c, c, 62] = C["L_rouge"]; V[(r < 10) & (z < 14) & (z > 8)] = C["g2"]; V[(r < 7) & (z <= 8) & (z > 4)] = C["L_cyan"]                    # quai principal
    greebles(V, 420, [C["g3"], C["g5"], C["g2"], C["o2"]], rng, (6, 195), (5, 5, 2)); V[~surface(V)] = 0; sauver("habitat_anneau", V)

def habitat_cylindre():
    """Cylindre tournant à trois longues baies, avec ses miroirs déployés vers l'étoile."""
    rng = np.random.default_rng(402); V = vide(151, 201, 111); G = grille(*V.shape).astype(np.float32); X = G[..., 0] - 75; y = G[..., 1]; Z = G[..., 2] - 55; r = np.hypot(X, Z); a = np.degrees(np.arctan2(Z, X)) % 360
    corps = (r <= 30) & (y > 24) & (y < 176); V[corps] = C["g5"]; V[corps & ((y % 19) < 1.2)] = C["g2"]; alea = rng.integers(0, 4, 4096)[((a // 12).astype(int) * 7 + (y // 9).astype(int) * 5) % 4096]
    m = V == C["g5"]; V[m] = np.array([C["g5"], C["g4"], C["g6"], C["g5"]])[alea][m]
    for k in range(3):
        baie = corps & (np.abs((a - 30 - 120 * k + 180) % 360 - 180) < 24) & (y > 34) & (y < 166); V[baie] = C["b3"]; V[baie & ((y % 11) < 1)] = C["g3"]; V[baie & (rng.random(V.shape) < .10)] = C["v3"]; V[baie & (rng.random(V.shape) < .05)] = C["L_jaune"]
        t = np.radians(30 + 120 * k)                                              # miroirs
        for q in range(34, 150):
            e = 34 + (q - 34) * .26
            for w in range(-9, 10):
                x = int(75 + np.cos(t) * e - np.sin(t) * w); zz = int(55 + np.sin(t) * e + np.cos(t) * w)
                if 0 <= x < 151 and 0 <= zz < 111: V[x, q, zz] = C["L_blanc"] if (q // 6 + (w + 9) // 6) % 2 and abs(w) < 8 else C["b4"]
    for y0, s1 in ((24, -1), (176, 1)):
        for k in range(16):
            V[(r <= 30 - k * 1.3) & (np.abs(y - (y0 + s1 * k)) < .6)] = C["g4"] if k % 5 else C["o2"]
    V[(r < 9) & (y > 188)] = C["g3"]; V[(r < 6) & (y > 194)] = C["L_cyan"]; V[(r < 34) & (r > 29) & (np.abs(y - 100) < 3)] = C["o2"]; V[(r < 35) & (r > 33) & (np.abs(y - 100) < 1) & ((a % 20) < 9)] = C["L_orange"]
    greebles(V, 160, [C["g3"], C["g4"], C["o2"]], rng, (26, 172), (4, 6, 2)); V[~surface(V)] = 0; sauver("habitat_cylindre", V)

def caravane():
    """Le marchand : un remorqueur rafistolé qui tire des conteneurs de toutes les couleurs."""
    rng = np.random.default_rng(403); V = vide(61, 171, 44)
    V[22:39, 128:160, 12:30] = C["g4"]; V[24:37, 158:168, 14:26] = C["g5"]; V[26:35, 164:170, 18:24] = C["L_cyan"]; V[20:41, 124:134, 10:32] = C["o1"]; V[26:35, 130:150, 30:36] = C["g3"]; V[28:33, 148, 32:35] = C["L_jaune"]
    V[29:32, 4:126, 18:22] = C["g2"]
    for k, y in enumerate(range(8, 120, 23)):                                  # les wagons
        for j, (x0, z0) in enumerate(((8, 6), (33, 6), (8, 22), (33, 22))):
            if rng.random() < .12: continue
            t = C[["r2", "b2", "o2", "v2", "vi1", "k4", "t3", "p2"][int(rng.integers(8))]]; h = int(rng.integers(12, 15)); V[x0:x0 + 20, y:y + 20, z0:z0 + h] = t; V[x0:x0 + 20, y:y + 20:4, z0:z0 + h] = C["g2"]; V[x0, y + 8:y + 12, z0 + 5:z0 + 9] = C["blanc"]; V[x0 + 19, y + 8:y + 12, z0 + 5:z0 + 9] = C["blanc"]
        V[27:34, y - 2:y, 14:26] = C["g3"]
        for x in (6, 54): V[x, y + 9, 5 + (k % 2) * 16:36] = C["g4"]; V[x, y + 9, 36] = C["L_orange" if k % 2 else "L_rose"]
    for x in (18, 40): V[x:x + 4, 118:130, 8:16] = C["g3"]; V[x:x + 4, 116:118, 9:15] = C["REACTEUR"]
    V[14:16, 60:61, 30:44] = C["g4"]; V[14, 61:74, 36:43] = C["r3"]; V[14, 64:70, 38:41] = C["o4"]                # enseigne
    V[~surface(V)] = 0; sauver("caravane", V)

# ------------------------------------------------------------------ bases abandonnées ou habitées
def postes():
    rng = np.random.default_rng(420)
    V = vide(27, 53, 20); boite(V, (0, 10), (4, 49), (3, 9), C["r1"]); boite(V, (0, 9), (14, 38), (9, 15), C["g2"]); boite(V, (0, 8), (16, 24), (10, 14), 0); boite(V, (0, 8), (27, 36), (10, 14), 0); V[(rng.random(V.shape) < .22) & (V > 0)] = C["o1"]   # carcasse
    for y in (9, 40): boite(V, (8, 12), (y, y + 6), (0, 5), C["noir"])
    V[8, 6:12, 9:12] = C["g3"]; sauver("poste_carcasse", V)
    V = vide(23, 17, 15); boite(V, (0, 10), (2, 15), (0, 9), C["o2"]); boite(V, (0, 10), (2, 15), (9, 11), C["o3"]); boite(V, (0, 10), (7, 10), (0, 11), C["g2"]); boite(V, (0, 2), (14, 16), (5, 8), C["L_jaune"]); boite(V, (9, 11), (2, 15), (0, 11), C["g2"]); V[11, 8, 11:15] = C["g5"]; V[11, 8, 14] = C["L_jaune"]; sauver("poste_coffre", V)
    V = vide(13, 13, 20); G = grille(*V.shape); q = np.hypot(G[..., 0] - 6, G[..., 1] - 6); z = G[..., 2]; V[(q <= 4.4) & (z < 11)] = C["o1"]; V[(q <= 4.6) & ((z == 3) | (z == 7))] = C["g2"]; V[(q <= 3.4) & (z == 11)] = C["L_orange"]
    for x, y, h in ((6, 6, 18), (5, 7, 15), (8, 5, 14)): V[x, y, 11:h] = C["L_jaune"]
    sauver("poste_brasero", V)
    V = vide(61, 13, 24)                                                       # barricade des parias
    for k in range(15): x = 1 + k * 4; V[x:x + 4, 4 + k % 3:8 + k % 3, 0:int(rng.integers(9, 21))] = C[["k3", "g3", "r1", "o1", "g2", "b1"][int(rng.integers(6))]]
    V[0:61, 5:7, 6:8] = C["g4"]; V[14:22, 9:11, 9:15] = C["blanc"]; V[16:20, 10, 11:13] = C["noir"]; sauver("poste_barricade", V)
    V = vide(45, 77, 30); G = grille(*V.shape); X = G[..., 0] - 22; Y = G[..., 1]; z = G[..., 2]       # module d'habitation : un cylindre sur patins
    q = np.hypot(X, (z - 13) * 1.02); m = (q <= 12) & (Y > 6) & (Y < 70); V[m] = C["g6"]; V[m & ((Y % 16) < 2)] = C["g3"]; V[m & (np.abs(z - 13) < 1.2) & (q > 11)] = C["o2"]
    for y in range(13, 64, 8): V[m & (q > 10.6) & (np.abs(Y - y) < 2.2) & (z > 14) & (z < 19)] = C["L_jaune"]
    V[(q <= 9) & (Y >= 70) & (Y < 74)] = C["g4"]; V[(q <= 9) & (Y >= 3) & (Y <= 6)] = C["g4"]; V[18:27, 72:75, 5:18] = C["g2"]; V[20:25, 74, 7:16] = C["b2"]; V[22, 75, 12] = C["L_vert"]
    for y in (14, 58):
        for x in (12, 30): V[x:x + 3, y:y + 4, 0:6] = C["g2"]
        V[8:37, y:y + 4, 0:2] = C["g3"]
    pilier(V, 22, 38, 25, 30, 2, C["g4"]); V[~surface(V)] = 0; sauver("poste_module", V)

# ------------------------------------------------------------------ parias et faune
def faune():
    rng = np.random.default_rng(600)
    # paria : manteau rapiécé, masque à gaz, fusil de récupération
    V = vide(16, 14, 24); boite(V, (0, 5), (4, 11), (0, 11), C["k3"]); boite(V, (0, 5), (10, 11), (0, 9), C["k2"]); boite(V, (0, 4), (5, 10), (11, 13), C["k2"]); boite(V, (0, 3), (4, 10), (13, 19), C["k4"]); boite(V, (0, 3), (3, 9), (17, 20), C["r1"]); boite(V, (0, 3), (10, 11), (14, 17), C["g2"]); boite(V, (1, 2), (11, 12), (15, 17), C["L_vert"]); boite(V, (0, 1), (11, 13), (13, 15), C["g4"])
    V[(rng.random(V.shape) < .13) & (V == C["k3"])] = C["o1"]; boite(V, (0, 3), (1, 4), (3, 11), C["g3"]); V[12:14, 5:14, 8:10] = C["g4"]; V[12:14, 7:9, 6:8] = C["k1"]; sauver("paria", V)
    V = vide(5, 6, 12); V[1:4, 1:4, 1:12] = C["k2"]; V[1:4, 1:6, 0:3] = C["noir"]; sauver("paria_jambe", V)
    # survivant des bases : combinaison claire, visière cyan
    V = vide(16, 14, 24); boite(V, (0, 5), (4, 11), (0, 11), C["g6"]); boite(V, (0, 5), (4, 11), (4, 6), C["o2"]); boite(V, (0, 4), (5, 10), (11, 13), C["g5"]); boite(V, (0, 4), (4, 11), (13, 20), C["blanc"]); boite(V, (0, 3), (10, 12), (14, 18), C["L_cyan"]); boite(V, (0, 4), (1, 4), (2, 12), C["g4"]); V[11:13, 5:9, 1:10] = C["g5"]; V[3:5, 5:9, 1:10] = C["g5"]; V[8, 2, 12] = C["L_vert"]; sauver("survivant", V)
    def quadrupede(nom, L, l, h, corps, dos, ventre, oeil, tete, pointes=None, queue=8, machoire="blanc"):
        W = l * 2 + 9; V = vide(W, L + tete + queue + 6, h + 16); y0 = queue + 3; cz = 6 + h // 2
        coque(V, interp([(y0, l * .55), (y0 + L * .3, l), (y0 + L * .75, l * .95), (y0 + L, l * .6)]), interp([(y0, h * .4), (y0 + L * .6, h * .55), (y0 + L, h * .4)]), interp([(y0, h * .3), (y0 + L * .5, h * .5), (y0 + L, h * .35)]), cz, 1.5)
        coque(V, interp([(y0 + L - 2, l * .55), (y0 + L + tete * .5, l * .62), (y0 + L + tete, l * .3)]), interp([(y0 + L - 2, h * .35), (y0 + L + tete, h * .16)]), interp([(y0 + L - 2, h * .32), (y0 + L + tete, h * .3)]), cz + 2, 1.5)
        m = V > 0; zz = np.arange(V.shape[2])[None, None, :]; V[m] = C[corps]; V[m & (zz > cz + h * .22)] = C[dos]; V[m & (zz < cz - h * .22)] = C[ventre]; V[(rng.random(V.shape) < .10) & m] = C[dos]
        for k in range(queue): V[W // 2 - 1:W // 2 + 2, y0 - k, cz + k // 3:cz + k // 3 + 3] = C[dos if k % 3 else corps]
        yo = y0 + L + int(tete * .45); w = int(l * .62); boite(V, (w - 1, w + 1), (yo, yo + 2), (cz + 3, cz + 5), C[oeil]); boite(V, (0, max(int(l * .34), 1)), (y0 + L + tete - 3, y0 + L + tete - 1), (cz - 2, cz), C[machoire])
        if pointes:
            for k in range(0, L - 3, 4): V[W // 2, y0 + 2 + k:y0 + 4 + k, cz + int(h * .4):cz + int(h * .4) + 5 + k % 3] = C[pointes]
        sauver(nom, V)
    def patte(nom, h, c1, c2, ep=3, griffe="g6"):
        V = vide(ep + 2, ep + 5, h); V[1:1 + ep, 1:1 + ep, h // 2:h] = C[c1]; V[1:1 + ep, 2:1 + ep, 0:h // 2 + 1] = C[c2]; V[1:1 + ep, 1 + ep:ep + 4, 0:2] = C[c2]; V[1:1 + ep:2, ep + 4, 0] = C[griffe]; sauver(nom, V)
    quadrupede("bete_molosse", 20, 6, 11, "k3", "k2", "k4", "L_rouge", 11, queue=10); patte("bete_molosse_patte", 12, "k3", "k2")
    quadrupede("bete_givreur", 26, 8, 14, "g6", "blanc", "b4", "L_cyan", 13, "b4", 12); patte("bete_givreur_patte", 15, "g6", "g5")
    quadrupede("bete_salamandre", 38, 11, 13, "k1", "r1", "o1", "L_jaune", 16, "L_orange", 24, "L_orange"); patte("bete_salamandre_patte", 10, "k1", "r1", 4)
    # scorpion des mesas : pinces et dard
    V = vide(47, 62, 40); coque(V, interp([(16, 5), (28, 10), (40, 9), (46, 5)]), interp([(16, 4), (30, 7), (46, 4)]), interp([(16, 3), (46, 3)]), 10, 1.5); V[V > 0] = C["o1"]; zz = np.arange(40)[None, None, :]; V[(V > 0) & (zz > 13)] = C["o2"]; V[:, 18:46:5, :][(V[:, 18:46:5, :] > 0)] = C["k1"]
    for k in range(17): t = k / 16 * 2.6; y, z = int(17 - np.sin(t) * 13), int(12 + (1 - np.cos(t)) * 11); V[21:26, max(y - 2, 0):y + 2, z - 2:z + 2] = C["o2"] if k % 4 else C["k1"]
    V[22:25, 12:17, 30:33] = C["L_rouge"]
    for k in range(9): boite(V, (7 + k, 10 + k), (42 + k, 46 + k), (8, 12), C["o1"])
    boite(V, (13, 21), (50, 57), (7, 13), C["o2"]); boite(V, (13, 16), (56, 62), (8, 12), C["o1"]); boite(V, (19, 21), (56, 61), (8, 12), C["o1"]); boite(V, (2, 4), (45, 47), (12, 14), C["L_jaune"]); sauver("bete_scorpion", V); patte("bete_scorpion_patte", 13, "o1", "k2", 2, "o3")
    # traqueur de Floréal : une araignée qui porte sa colonie de champignons
    V = vide(35, 44, 40); coque(V, interp([(5, 6), (16, 13), (27, 8)]), interp([(5, 5), (16, 11), (27, 6)]), interp([(5, 4), (16, 7), (27, 5)]), 13, 1.5); coque(V, interp([(25, 6), (32, 7), (38, 4)]), interp([(25, 5), (38, 4)]), interp([(25, 4), (38, 4)]), 12, 1.5); m = V > 0; V[m] = C["p2"]; V[m & (rng.random(V.shape) < .3)] = C["p3"]
    for x, y, h, c in ((17, 14, 13, "L_rose"), (11, 11, 8, "L_vert"), (23, 18, 9, "L_vert"), (20, 8, 7, "L_rose")): zb = 20; V[x - 1:x + 1, y - 1:y + 1, zb:zb + h - 2] = C["g6"]; V[x - 4:x + 4, y - 4:y + 4, zb + h - 3:zb + h - 1] = C["vi1"]; V[x - 2:x + 2, y - 2:y + 2, zb + h - 1] = C[c]
    for x, z in ((2, 15), (5, 14), (1, 12)): boite(V, (x, x + 1), (37, 39), (z, z + 1), C["L_vert"])
    boite(V, (2, 4), (37, 43), (7, 10), C["g6"]); sauver("bete_traqueur", V); patte("bete_traqueur_patte", 16, "p2", "p3", 2, "g6")


if __name__ == "__main__":
    os.makedirs(SORTIE, exist_ok=True)
    img = Image.new("RGB", (len(PALETTE), 1)); img.putdata([tuple(int(h[j:j + 2], 16) for j in (0, 2, 4)) for h in PALETTE])
    os.makedirs(os.path.join(RACINE, "donnees"), exist_ok=True); img.save(os.path.join(RACINE, "donnees", "palette.png"))
    amiral(); fregate(); destroyer(); corvette()
    drone(); pillard(); ravageur(); leviathan(); nid()
    station(); asteroides(); epave(); tourelles()
    tracteur(); citerne(); cargo(); roue(); centrale(); avant_poste(); cache(); glaces()
    generateur(); foreuse(); relais(); abri(); plateforme(); gisement()
    entrepot(); raffinerie(); garage(); tourelle_base(); centrale_cristal()
    mechas(); decors(); hangar(); jetons(); recolte(); speeders(); drones(); tourelles_geantes(); lasers(); impulsions(); armement(); bandits_sol(); blindes()
    habitat_anneau(); habitat_cylindre(); caravane(); postes(); faune()
