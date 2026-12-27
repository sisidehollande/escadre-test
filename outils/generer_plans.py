"""Dessine les plans de départ et ceux des bandits (donnees/plans/*.json).

Tu n'en as PAS besoin pour jouer : le hangar du jeu lit et écrit le même format.
ATTENTION : relancer ce script écrase ces fichiers.    python outils/generer_plans.py   (demande numpy)
"""
import json, os
import numpy as np
SORTIE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "donnees", "plans")

def profil(points):
    """points : (rangée, demi-largeur). Renvoie la demi-largeur de chaque rangée."""
    ys, ws = zip(*points)
    return lambda H: [np.interp(y, ys, ws) if ys[0] <= y <= ys[-1] else 0 for y in range(H)]

class Dessin:
    def __init__(s, g="2_polyvalent", L=40, H=56): s.g, s.L, s.H, s.a = g, L, H, L // 2; s.c = np.zeros((H, L), int); s.r = np.full((H, L), 3); s.m = []
    def coque(s, pts, bord, milieu, clair, dx=0):
        for y, w in enumerate(profil(pts)(s.H)):
            w = int(round(w))
            for k in range(w):
                for x in (s.a + k, s.a - 1 - k) if dx == 0 else (s.a + dx + k, s.a + dx - k, s.a - 1 - dx - k, s.a - 1 - dx + k):
                    if 0 <= x < s.L: s.c[y, x] = bord if k >= w - 1 else milieu if k >= w * 0.45 else clair
    def pave(s, y0, y1, k0, k1, coul, relief=None):
        """Rectangle symétrique : k compte les pixels depuis l'axe."""
        for y in range(y0, y1):
            for k in range(k0, k1):
                for x in (s.a + k, s.a - 1 - k):
                    if 0 <= x < s.L and 0 <= y < s.H and s.c[y, x]:
                        if coul: s.c[y, x] = coul
                        if relief is not None: s.r[y, x] = relief
    def ajoute(s, y0, y1, k0, k1, coul):
        for y in range(y0, y1):
            for k in range(k0, k1): s.c[y, s.a + k] = s.c[y, s.a - 1 - k] = coul
    def lignes(s, pas, coul, graine):
        """Lignes de tôle et plaques un peu plus claires ou foncées."""
        rng = np.random.default_rng(graine)
        for y in range(2, s.H, pas):
            for x in range(s.L // 2):
                if s.c[y, x] and rng.random() < .8 and s.c[y, x] < 240: s.c[y, x] = s.c[y, s.L - 1 - x] = coul
    def module(s, id, x, y): s.m.append({"id": id, "x": x, "y": y})
    def paire(s, id, x, y, l): s.module(id, x, y); s.module(id, s.L - x - l, y)
    def ranger(s):
        """Écarte les pièces qui se chevauchent : la première posée garde sa place, les suivantes glissent au plus près."""
        import re
        pris, reste = np.zeros((s.H, s.L), bool), []
        def taille(id): t = re.search(r'dessin = Array\[String\]\(\[(.*?)\]\)', open(os.path.join(SORTIE, "..", "modules", id.split("@")[0] + ".tres")).read()).group(1).split(", "); return len(t[0]) - 2, len(t)
        i = 0
        while i < len(s.m):
            m = s.m[i]; w, h = taille(m["id"]); double = i + 1 < len(s.m) and s.m[i + 1]["id"] == m["id"] and s.m[i + 1]["y"] == m["y"] and s.m[i + 1]["x"] == s.L - m["x"] - w
            mieux = None
            for y in range(max(m["y"] - 14, 0), min(m["y"] + 15, s.H - h)):
                for x in range(max(m["x"] - 14, 0), min(m["x"] + 15, s.L - w)):
                    if double and x + w > s.a: continue
                    if not double and w > 8 and x != m["x"]: continue
                    if pris[y:y + h, x:x + w].any() or "moteur" not in m["id"] and (s.c[y:y + h, x:x + w] == 0).any(): continue
                    e = abs(y - m["y"]) + abs(x - m["x"])
                    if mieux is None or e < mieux[0]: mieux = (e, x, y)
            if mieux:
                _, x, y = mieux; pris[y:y + h, x:x + w] = True; reste.append({"id": m["id"], "x": x, "y": y})
                if double: pris[y:y + h, s.L - x - w:s.L - x] = True; reste.append({"id": m["id"], "x": s.L - x - w, "y": y})
            else: print("  pas de place :", m)
            i += 2 if double else 1
        s.m = reste
    def sauver(s, fichier, nom):
        os.makedirs(SORTIE, exist_ok=True)
        d = {"nom": nom, "gabarit": s.g, "couleur": ["".join("%02x" % v for v in l) for l in s.c], "relief": ["".join(map(str, l)) for l in s.r], "modules": s.m}
        json.dump(d, open(os.path.join(SORTIE, fichier + ".json"), "w"), ensure_ascii=False, indent=0)
        print(fichier, int((s.c > 0).sum()), "pixels")

def luciole():
    d = Dessin()
    d.coque([(12, 2), (17, 4), (24, 6), (38, 7), (41, 6)], 13, 15, 16)
    for y in range(24, 37):                                    # ailes
        for k in range(6, min(6 + (y - 22), 13)): d.c[y, 20 + k] = d.c[y, 19 - k] = 14 if y < 35 else 13
    d.lignes(5, 14, 1)
    d.pave(16, 21, 0, 2, 241, 5); d.pave(15, 16, 0, 2, 12); d.pave(21, 22, 0, 3, 12)     # verrière
    d.pave(26, 28, 7, 13, 26); d.pave(28, 29, 7, 13, 25)                                  # bandes orange
    d.pave(34, 35, 11, 13, 245)
    d.c[41:43, :] = 0; d.ajoute(37, 41, 0, 7, 13)
    d.module("06_foreuse_taupe", 18, 23); d.module("09_soute", 17, 29)
    d.paire("01_moteur_etincelle", 14, 36, 4); d.module("03_canon_leger", 9, 30)
    d.sauver("1_luciole", "Luciole")

def mulet():
    d = Dessin("4_cargo", 44, 56)
    d.coque([(8, 5), (12, 7), (16, 7), (18, 11), (40, 12), (44, 10)], 23, 43, 44)
    d.lignes(6, 42, 2); d.pave(10, 13, 0, 5, 244, 5); d.pave(13, 14, 0, 6, 41)
    d.pave(17, 19, 0, 12, 26); d.pave(38, 40, 0, 12, 26)
    for k in range(0, 12, 4): d.pave(17, 19, k, k + 2, 1); d.pave(38, 40, k, k + 2, 1)
    d.ajoute(20, 38, 12, 15, 42); d.ajoute(22, 36, 14, 16, 24)
    d.pave(28, 29, 14, 16, 243)
    d.module("10_grande_soute", 14, 21); d.module("10_grande_soute", 23, 21)
    d.module("09_soute", 14, 29); d.module("12_reservoir", 26, 29); d.module("06_foreuse_taupe", 20, 30)
    d.paire("02_moteur_comete", 13, 38, 6)
    d.sauver("2_mulet", "Mulet")

def faucon():
    d = Dessin()
    d.coque([(3, 1), (10, 2), (18, 4), (30, 6), (44, 6), (46, 5)], 12, 14, 15)
    for y in range(20, 45):
        a, b = int(5 + (y - 20) * .62), int(4 + max(0, y - 34) * .9)
        for k in range(b, min(a, 19)): d.c[y, 20 + k] = d.c[y, 19 - k] = 13 if k < a - 1 else 19
    d.lignes(4, 13, 3); d.pave(11, 17, 0, 2, 242, 5); d.pave(17, 20, 0, 1, 12)
    d.pave(30, 32, 6, 14, 30); d.pave(32, 33, 6, 14, 29); d.pave(41, 43, 16, 19, 245)
    d.paire("03_canon_leger", 10, 34, 3);
    d.module("11_bouclier", 17, 23); d.module("06_foreuse_taupe", 18, 30)
    d.paire("01_moteur_etincelle", 15, 41, 4) ; d.c[46:, :] = 0
    d.sauver("3_faucon", "Faucon")

def rapace():
    d = Dessin()
    d.coque([(16, 1), (22, 4), (34, 5), (38, 4)], 28, 29, 30)
    for y in range(20, 38):
        for k in range(4, 14):
            if abs(k - 4 - (y - 22) * .7) < 3.2 or (k > 10 and 22 < y < 36): d.c[y, 20 + k] = d.c[y, 19 - k] = 41 if k < 11 else 42
    d.lignes(3, 28, 4); d.pave(23, 26, 0, 1, 243, 5); d.pave(24, 26, 11, 14, 245)
    d.module("03_canon_leger", 18, 27) ; d.paire("01_moteur_etincelle", 16, 33, 4); d.c[38:, :] = 0
    d.sauver("bandit_1_rapace", "Rapace")

def pilleur():
    d = Dessin()
    d.coque([(10, 4), (14, 6), (20, 8), (40, 9), (43, 8)], 41, 42, 43)
    d.ajoute(16, 40, 10, 13, 41); d.ajoute(12, 26, 12, 15, 28); d.ajoute(26, 29, 8, 12, 41); d.ajoute(34, 37, 8, 12, 41)
    d.lignes(5, 12, 5); d.pave(12, 14, 0, 4, 245, 5); d.pave(20, 22, 0, 8, 29); d.pave(24, 25, 12, 15, 243)
    for k, y in ((1, 25), (2, 26), (3, 27), (2, 28), (1, 29)): d.pave(y, y + 1, 0, k, 17)          # tête de mort sommaire
    d.pave(26, 27, 1, 2, 1)
    d.module("04_canon_lourd", 13, 31); d.module("04_canon_lourd", 22, 31); d.module("03_canon_leger", 18, 15)
    d.paire("02_moteur_comete", 12, 37, 6); d.c[44:, :] = 0
    d.sauver("bandit_2_pilleur", "Pilleur")

def frelon():
    d = Dessin("1_chasseur", 26, 34)
    d.coque([(3, 1), (8, 2), (16, 4), (26, 4), (28, 3)], 1, 26, 27)
    for y in range(13, 27):                                       # ailes en flèche inversée
        for k in range(4, 12):
            if abs((y - 20) - (7 - k) * .55) < 3.4: d.c[y, 13 + k] = d.c[y, 12 - k] = 12 if k < 11 else 26
    d.lignes(4, 1, 8); d.pave(9, 13, 0, 1, 241, 5); d.pave(13, 14, 0, 2, 1); d.pave(17, 19, 0, 4, 1); d.pave(17, 20, 10, 12, 245)
    for y in range(24, 30): d.ajoute(y, y + 1, 1, 5, 12)
    d.module("03_canon_leger", 4, 19); d.module("03_canon_leger", 19, 19); d.module("06_foreuse_taupe", 11, 15)
    d.paire("01_moteur_etincelle", 8, 24, 4); d.c[29:, :] = 0
    d.sauver("4_frelon", "Frelon")

def massue():
    d = Dessin("3_bombardier", 48, 46)
    d.coque([(6, 4), (10, 7), (30, 8), (38, 7)], 37, 38, 39)
    for y in range(14, 34):
        w = int(np.interp(y, [14, 20, 30, 33], [8, 22, 23, 18]))
        for k in range(7, w): d.c[y, 24 + k] = d.c[y, 23 - k] = 38 if k < w - 1 else 37
    d.lignes(5, 37, 9); d.pave(8, 12, 0, 3, 244, 5); d.pave(12, 13, 0, 4, 11); d.pave(16, 18, 9, 21, 27); d.pave(28, 30, 9, 22, 11)
    d.pave(22, 24, 21, 23, 245); d.pave(30, 32, 19, 23, 26)
    d.paire("17_torpilles", 7, 20, 6); d.module("03_canon_leger", 22, 14)
    d.module("09_soute", 21, 19); d.module("06_foreuse_taupe", 22, 25)
    d.c[31:39, :] = np.where(np.abs(np.arange(48) - 23.5)[None, :] < 9, np.maximum(d.c[31:39, :], 37), d.c[31:39, :])
    d.paire("02_moteur_comete", 17, 32, 6); d.c[39:, :] = 0
    d.sauver("5_massue", "Massue")

def souverain():
    d = Dessin("5_amiral", 60, 92)
    d.coque([(2, 3), (8, 6), (22, 9), (30, 13), (40, 14), (52, 15), (70, 17), (84, 15)], 12, 14, 15)
    for y in range(34, 78):                                       # grands ponts latéraux
        w = int(np.interp(y, [34, 40, 72, 77], [15, 28, 29, 24]))
        for k in range(13, w): d.c[y, 30 + k] = d.c[y, 29 - k] = 13 if k < w - 1 else 19
    rng = np.random.default_rng(12)
    for _ in range(150):                                          # plaques de blindage
        y, k = rng.integers(4, 82), rng.integers(0, 27); t = int(rng.choice([13, 14, 14, 15, 16])); d.pave(y, y + rng.integers(1, 4), k, k + rng.integers(1, 5), t)
    d.lignes(6, 12, 12)
    d.pave(6, 9, 0, 2, 242, 5); d.pave(9, 10, 0, 6, 11); d.pave(20, 22, 0, 9, 30); d.pave(22, 23, 0, 9, 29)
    d.pave(66, 68, 17, 29, 30); d.pave(38, 39, 17, 27, 241)
    for y in range(26, 80, 4): d.pave(y, y + 1, 11, 12, 244)       # hublots
    d.pave(32, 40, 0, 4, 16, 6); d.pave(33, 35, 0, 3, 241, 6); d.pave(36, 39, 0, 2, 12, 6)   # passerelle
    d.paire("20_pont_envol", 3, 45, 12)
    d.paire("04_canon_lourd", 24, 23, 5); 
    d.paire("03_canon_leger", 8, 40, 3); d.paire("03_canon_leger", 8, 68, 3)
    d.module("11_bouclier", 24, 42); d.module("11_bouclier", 31, 42); d.module("10_grande_soute", 22, 50); d.module("10_grande_soute", 31, 50)
    d.module("12_reservoir", 24, 58); d.module("12_reservoir", 32, 58); d.module("13_oxygene", 24, 65); d.module("13_oxygene", 32, 65)
    d.module("06_foreuse_taupe", 28, 58); 
    d.paire("19_moteur_titan", 16, 74, 10); d.c[85:, :] = 0
    d.sauver("6_souverain", "Souverain")

def colosse():
    d = Dessin("6_colosse", 96, 140)
    d.coque([(1, 4), (6, 9), (30, 13), (40, 19), (60, 23), (78, 26), (100, 28), (122, 27), (128, 22)], 12, 14, 15)
    for y in range(34, 74):                                       # flancs avant, en gradins
        w = int(np.interp(y, [34, 40, 66, 73], [17, 30, 33, 28]))
        for k in range(16, w): d.c[y, 48 + k] = d.c[y, 47 - k] = 13 if k < w - 2 else 19
    for y in range(76, 126):                                      # grandes ailes de ponts
        w = int(np.interp(y, [76, 84, 118, 125], [30, 45, 47, 38]))
        for k in range(24, w): d.c[y, 48 + k] = d.c[y, 47 - k] = 13 if k < w - 2 else 19
    rng = np.random.default_rng(31)
    for _ in range(620):                                          # plaques de blindage
        y, k = rng.integers(3, 126), rng.integers(0, 45); t = int(rng.choice([13, 13, 14, 14, 15, 16])); d.pave(y, y + rng.integers(1, 5), k, k + rng.integers(1, 6), t)
    d.lignes(7, 12, 13)
    for y0, k0, k1 in ((28, 0, 14), (62, 0, 33), (97, 0, 46), (119, 24, 44)): d.pave(y0, y0 + 2, k0, k1, 30); d.pave(y0 + 2, y0 + 3, k0, k1, 29)   # bandes rouges
    for k, y0, y1 in ((21, 38, 74), (43, 84, 118), (8, 6, 28), (26, 76, 124)): d.pave(y0, y1, k, k + 1, 12, 2)                                       # tranchées
    for y in range(8, 124, 3):                                    # hublots par centaines
        for k in (10, 15, 18, 24, 29, 36, 41, 44):
            if rng.random() < .62: d.pave(y, y + 1, k, k + 1, int(rng.choice([244, 244, 243, 241])))
    d.pave(1, 4, 0, 3, 245); d.pave(33, 34, 26, 29, 241); d.pave(84, 85, 38, 43, 241); d.pave(124, 125, 38, 41, 245)
    for y in range(30, 126):                                      # épine dorsale surélevée
        d.pave(y, y + 1, 0, 11, None, 5); d.pave(y, y + 1, 11, 14, None, 4)
    d.module("1b_lance_solaire", 42, 8)
    d.module("1a_tourelle_titan", 41, 33); d.module("1a_tourelle_titan", 41, 49); d.paire("1a_tourelle_titan", 16, 45, 14)
    d.module("1f_citadelle", 40, 66); d.module("1a_tourelle_titan", 41, 104)
    d.paire("20_pont_envol", 4, 98, 12); d.paire("20_pont_envol", 18, 78, 12)
    d.paire("18_batterie_lourde", 32, 39, 7); d.paire("18_batterie_lourde", 24, 65, 7); d.paire("18_batterie_lourde", 32, 86, 7); d.paire("18_batterie_lourde", 24, 108, 7)
    d.paire("17_torpilles", 17, 63, 6); d.paire("17_torpilles", 5, 88, 6)
    for x, y in ((35, 12), (35, 20), (29, 36), (15, 41), (32, 74), (32, 80), (12, 90), (18, 98), (18, 103), (18, 119), (34, 119)): d.paire("05_laser", x, y, 4)
    d.module("1e_bouclier_forteresse", 43, 86); d.paire("11_bouclier", 33, 48, 5)
    d.paire("10_grande_soute", 32, 96, 7); d.paire("10_grande_soute", 33, 56, 7);
    d.paire("12_reservoir", 34, 104, 4); d.paire("13_oxygene", 34, 112, 4); d.paire("07_foreuse_magma", 36, 27, 5)
    d.module("08_grappin", 46, 28); d.paire("28_drones_combat", 22, 101, 8); d.paire("29_drones_mineurs", 24, 58, 8)
    d.paire("1d_moteur_colosse", 14, 125, 16); d.paire("1d_moteur_colosse", 31, 125, 16)
    d.c[128:, :] = 0
    d.m.sort(key=lambda m: "moteur" not in m["id"])               # les moteurs d'abord : ils ne bougent pas
    d.ranger(); d.sauver("c_colosse", "Colosse")

if __name__ == "__main__":
    luciole(); mulet(); faucon(); rapace(); pilleur(); frelon(); massue(); souverain(); colosse()
