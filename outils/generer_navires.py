"""Dessine les dix types de navires ajoutés en version 16, et deux navires de bandits (donnees/plans/ et donnees/gabarits/).

Tu n'en as PAS besoin pour jouer ni pour modifier un vaisseau : le hangar du jeu lit et écrit le même format.
ATTENTION : relancer ce script écrase ces fichiers.    python outils/generer_navires.py   (demande numpy et pillow)
"""
import os
import numpy as np
from PIL import Image, ImageDraw
from generer_plans import Dessin, SORTIE

# trois teintes par livrée : bord, milieu, centre. Les numéros sont ceux de donnees/palette.png (le premier est 1).
GRIS, CLAIR, ACIER = (13, 15, 16), (14, 16, 17), (13, 15, 15)
SARCELLE, NACRE, OCRE = (9, 10, 16), (15, 16, 17), (24, 25, 26)
PRUNE, KAKI, ROUGE = (7, 36, 47), (43, 44, 45), (28, 29, 30)
VERT, BLEU = (37, 38, 39), (3, 19, 20)
CYAN, BLEUTE, ORANGE, JAUNE, ROUGE_L, ROSE, VERT_L, BLANC = range(241, 249)


class Navire(Dessin):
    def bord(s, m):
        """Distance de chaque pixel de m au vide, à 3 près."""
        d, reste = m.astype(int), m
        for n in (2, 3):
            p = np.pad(reste, 1); reste = p[1:-1, 1:-1] & p[:-2, 1:-1] & p[2:, 1:-1] & p[1:-1, :-2] & p[1:-1, 2:]
            d[reste] = n
        return d
    def masque(s, pts, sym=True):
        """Polygone. sym : les x comptent depuis l'axe, et l'autre moitié suit."""
        im = Image.new("1", (s.L, s.H)); ImageDraw.Draw(im).polygon([(x + s.a if sym else x, y) for x, y in pts], fill=1)
        m = np.array(im)
        if sym: m[:, :s.a] = False; m |= m[:, ::-1]
        return m
    def forme(s, pts, teintes, sym=True, relief=3, dessus=True):
        m = s.masque(pts, sym)
        if not dessus: m &= s.c == 0
        d = s.bord(m)
        for n in (1, 2, 3): s.c[m & (d == n)] = teintes[n - 1]
        s.r[m] = relief
        return m
    def trait(s, y0, y1, x0, x1, coul, relief=None, sym=True):
        """Peint là où il y a déjà de la coque."""
        for y in range(y0, y1):
            for x in range(x0, x1):
                for xx in ((s.a + x, s.a - 1 - x) if sym else (x,)):
                    if 0 <= xx < s.L and 0 <= y < s.H and s.c[y, xx]:
                        if coul is not None: s.c[y, xx] = coul
                        if relief is not None: s.r[y, xx] = relief
    def plaques(s, n, teintes, graine):
        """Tôles et panneaux, pour que la coque ait du détail."""
        g = np.random.default_rng(graine)
        for _ in range(n):
            y, x, h, l, t = g.integers(1, s.H), g.integers(0, s.a), g.integers(1, 5), g.integers(1, 6), int(g.choice(teintes))
            s.trait(y, y + h, x, x + l, t)
    def hublots(s, y0, y1, pas, xs, couls, graine, taux=.7):
        g = np.random.default_rng(graine)
        for y in range(y0, y1, pas):
            for x in xs:
                if g.random() < taux: s.trait(y, y + 1, x, x + 1, int(g.choice(couls)))
    def finir(s, fichier, nom):
        s.m.sort(key=lambda m: "moteur" not in m["id"])           # les moteurs d'abord : ils ne bougent pas
        s.ranger(); s.sauver(fichier, nom)


def harpie(teintes=SARCELLE, accent=JAUNE, fichier="e_harpie", nom="Harpie", canon="03_canon_leger@2_voltane"):
    """Intercepteur : une coque effilée et, d'un seul côté, un flotteur armé, comme une pirogue à balancier."""
    d = Navire("7_intercepteur", 32, 36)
    d.forme([(10, 1), (12, 1), (14, 9), (15, 18), (15, 28), (13, 31), (9, 31), (7, 28), (7, 18), (8, 9)], teintes, False)
    d.forme([(23, 9), (25, 9), (27, 14), (27, 24), (25, 28), (23, 28), (22, 22), (22, 14)], teintes, False, 2)
    for y in (13, 22): d.forme([(14, y), (24, y - 1), (24, y + 1), (14, y + 3)], (15, 16, 16), False, 2, False)
    d.forme([(7, 20), (2, 26), (2, 29), (7, 28)], teintes, False, 2, False)
    for y, x in ((17, 8), (20, 12), (23, 9), (28, 11), (17, 25), (22, 24), (26, 24)): d.trait(y, y + 2, x, x + 2, teintes[1] + 1 if teintes[1] > 40 else 21, None, False)
    d.trait(5, 7, 10, 13, accent, None, False); d.trait(9, 14, 10, 13, BLEUTE, 5, False); d.trait(14, 15, 9, 14, 11, None, False)
    d.trait(24, 26, 7, 16, accent - 217 if accent < 245 else 30, None, False); d.trait(11, 12, 23, 27, accent, None, False)
    d.module("02_moteur_comete@2_voltane" if fichier[0] == "e" else "02_moteur_comete", 8, 27); d.module("01_moteur_etincelle", 23, 26)
    d.module(canon, 23, 15); d.module(canon, 23, 19); d.module(canon, 10, 18)
    d.finir(fichier, nom)

def requin():
    """Chasseur lourd : large front droit bardé de canons, corps qui s'affine, queue en croissant."""
    d = Navire("8_chasseur_lourd", 44, 46)
    d.forme([(0, 5), (13, 7), (19, 5), (20, 9), (17, 13), (7, 15), (0, 15)], (13, 15, 16), True, 2)
    d.forme([(0, 7), (6, 9), (8, 18), (6, 30), (5, 38), (0, 38)], (14, 16, 17), True, 4)
    d.forme([(5, 27), (15, 36), (16, 40), (11, 38), (5, 36)], (13, 15, 16), True, 2, False)
    d.plaques(44, [14, 15, 15, 16, 17, 20], 3)
    d.trait(6, 14, 11, 13, 20); d.trait(35, 39, 10, 12, 20); d.trait(10, 15, 0, 2, CYAN, 6); d.trait(15, 16, 0, 3, 11); d.trait(6, 8, 18, 20, ROUGE_L)
    for y in (24, 27, 30): d.trait(y, y + 1, 4, 7, 2)
    d.paire("02_moteur_comete", 15, 36, 6)
    d.paire("03_canon_leger@4_cerbere", 4, 8, 3); d.paire("03_canon_leger@4_cerbere", 10, 9, 3)
    d.module("11_bouclier@4_cerbere", 19, 17); d.module("17_torpilles", 19, 23); d.module("2a_drone_secours", 19, 30)
    d.finir("f_requin", "Requin")

def vagabond():
    """Contrebandier : un remorqueur tout en long, ses caisses accrochées d'un seul côté."""
    d = Navire("9_contrebandier", 48, 58)
    d.forme([(10, 3), (16, 3), (19, 9), (20, 46), (17, 49), (9, 49), (6, 46), (7, 9)], KAKI, False, 4)
    d.forme([(26, 10), (40, 10), (42, 12), (42, 24), (40, 26), (26, 26), (24, 24), (24, 12)], (24, 25, 26), False, 3)
    d.forme([(25, 29), (38, 29), (40, 31), (40, 43), (38, 45), (25, 45), (23, 43), (23, 31)], (43, 45, 45), False, 3)
    for y in (13, 21, 33, 40): d.forme([(18, y), (27, y), (27, y + 2), (18, y + 2)], (11, 12, 13), False, 2, False)
    g = np.random.default_rng(9)
    for _ in range(60):                                            # réparations de fortune
        y, x = g.integers(4, 48), g.integers(6, 40); d.trait(y, y + g.integers(1, 5), x, x + g.integers(2, 5), int(g.choice([43, 44, 45, 45, 15, 25, 10])), None, False)
    d.trait(6, 10, 10, 16, CYAN, 6, False); d.trait(10, 11, 9, 17, 11, None, False); d.trait(7, 9, 12, 14, 12, None, False)
    d.trait(24, 26, 7, 20, 26, None, False); d.trait(10, 11, 27, 40, ORANGE, None, False); d.trait(44, 45, 26, 38, ORANGE, None, False)
    d.module("02_moteur_comete@2_voltane", 10, 46); d.module("02_moteur_comete@6_rafistole", 25, 43); d.module("02_moteur_comete@6_rafistole", 32, 43)
    d.module("10_grande_soute", 25, 14); d.module("10_grande_soute", 33, 14); d.module("10_grande_soute@6_rafistole", 25, 32); d.module("09_soute", 34, 32)
    d.module("21_dispersion@6_rafistole", 11, 13); d.module("05_laser", 11, 33); d.module("11_bouclier@6_rafistole", 11, 19); d.module("62_reservoir_long", 10, 26)
    d.module("08_grappin", 16, 13); d.module("06_foreuse_taupe", 12, 38)
    d.finir("g_vagabond", "Vagabond")

def estafette():
    """Corvette rapide : une aiguille, et des moteurs au bout de bras tout le long."""
    d = Navire("a_corvette", 56, 96)
    d.forme([(0, 2), (2, 4), (4, 18), (7, 26), (7, 78), (5, 84), (0, 84)], CLAIR, True, 4)
    for y in (16, 46):
        d.forme([(5, y + 4), (16, y + 9), (16, y + 13), (5, y + 11)], (8, 9, 10), True, 2)
        d.forme([(17, y), (21, y), (24, y + 7), (24, y + 17), (15, y + 17), (15, y + 7)], CLAIR, True, 3)
        d.trait(y + 5, y + 7, 15, 25, 38); d.trait(y + 1, y + 3, 18, 21, VERT_L)
    d.plaques(130, [15, 16, 16, 17, 14, 18], 5)
    for y in (12, 42, 66): d.trait(y, y + 2, 0, 8, 38); d.trait(y + 2, y + 3, 0, 8, 37)
    d.hublots(20, 80, 2, (5, 6), [JAUNE, BLANC, 12], 6); d.trait(20, 23, 0, 3, CYAN, 6); d.trait(23, 24, 0, 5, 12)
    d.paire("02_moteur_comete@3_plume", 5, 31, 6); d.paire("02_moteur_comete@3_plume", 5, 61, 6); d.paire("02_moteur_comete@3_plume", 21, 81, 6)
    d.module("11_bouclier@5_nebula", 22, 27); d.module("11_bouclier@5_nebula", 29, 27); d.module("04_canon_lourd", 25, 14)
    d.paire("05_laser", 7, 24, 4); d.paire("05_laser", 7, 54, 4); d.module("23_arc_ionique", 26, 50)
    d.module("09_soute", 22, 56); d.module("09_soute", 29, 56); d.module("12_reservoir", 23, 34); d.module("12_reservoir", 29, 34); d.module("13_oxygene", 26, 45); d.module("06_foreuse_taupe", 26, 70)
    d.module("15_scanner", 26, 8)
    d.finir("h_estafette", "Estafette")

def crabe():
    """Navette d'assaut : une carapace large, deux bras qui portent les méchas, une rampe entre les deux."""
    d = Navire("b_navette", 60, 54)
    d.forme([(0, 15), (12, 15), (20, 19), (23, 27), (21, 37), (13, 44), (0, 45)], OCRE, True, 4)
    d.forme([(13, 3), (22, 2), (27, 6), (28, 18), (25, 27), (15, 25), (12, 16), (11, 7)], KAKI, True, 3)
    d.plaques(110, [43, 44, 45, 25, 26, 24, 26], 7)
    d.trait(3, 5, 13, 24, 26); d.trait(3, 5, 15, 17, 1); d.trait(3, 5, 19, 21, 1); d.trait(16, 19, 0, 4, JAUNE, 6); d.trait(19, 20, 0, 6, 41)
    d.trait(28, 30, 17, 24, 26); d.trait(40, 42, 2, 12, 41); d.trait(20, 22, 26, 28, ROUGE_L); d.hublots(20, 42, 3, (13, 19), [ORANGE, JAUNE], 4)
    d.paire("02_moteur_comete@1_ferrand", 15, 40, 6); d.paire("02_moteur_comete@1_ferrand", 21, 41, 6)
    d.paire("14_baie_mecha", 6, 8, 9); d.module("16_rampe", 27, 21); d.paire("04_canon_lourd", 8, 20, 5)
    d.module("11_bouclier", 24, 28); d.module("11_bouclier", 31, 28); d.module("21_dispersion", 20, 22); d.module("21_dispersion", 36, 22)
    d.module("09_soute", 17, 29); d.module("09_soute", 38, 29); d.module("12_reservoir", 28, 35); d.module("06_foreuse_taupe", 22, 35); d.paire("38_blindage@1_ferrand", 14, 35, 5)
    d.finir("i_crabe", "Crabe")

def sextant():
    """Explorateur : une raie manta, aile ronde pleine de laboratoires, longue queue de capteurs."""
    d = Navire("c_explorateur", 72, 72)
    d.forme([(0, 5), (4, 6), (10, 12), (20, 17), (31, 27), (35, 38), (27, 34), (18, 36), (9, 44), (4, 48), (0, 49)], NACRE, True, 4)
    d.forme([(0, 46), (3, 46), (2, 60), (3, 62), (3, 68), (0, 69)], (20, 21, 22), True, 3, False)
    d.plaques(150, [15, 16, 16, 17, 14, 18], 8)
    for k in range(6, 32, 3): d.trait(int(np.interp(k, [6, 20, 32], [13, 21, 31])), int(np.interp(k, [6, 20, 32], [14, 22, 32])), k, k + 2, CYAN)
    d.hublots(16, 40, 3, (12, 16, 20, 24, 28), [CYAN, JAUNE, BLANC], 11, .8); d.trait(9, 13, 0, 3, BLEUTE, 6); d.trait(13, 14, 0, 5, 19)
    d.trait(18, 42, 5, 6, 20); d.trait(63, 67, 0, 2, VERT_L); d.trait(33, 36, 31, 35, 20)
    d.paire("02_moteur_comete@5_nebula", 21, 40, 6); d.paire("02_moteur_comete@5_nebula", 13, 34, 6)
    d.paire("11_bouclier@5_nebula", 25, 21, 5); d.module("15_scanner@5_nebula", 34, 17); d.module("15_scanner@5_nebula", 34, 62)
    d.paire("13_oxygene@5_nebula", 21, 22, 4); d.paire("62_reservoir_long@3_plume", 16, 23, 6); d.module("29_drones_mineurs", 32, 29)
    d.module("2a_drone_secours", 26, 30); d.module("09_soute", 41, 30); d.paire("05_laser@5_nebula", 10, 28, 4); d.module("23_arc_ionique@5_nebula", 34, 24); d.module("07_foreuse_magma", 34, 38); d.module("08_grappin", 30, 38)
    d.finir("j_sextant", "Sextant")

def murene():
    """Raider : un long corps en anneaux, et une proue fendue qui cache les torpilles."""
    d = Navire("d_raider", 36, 76)
    pts = [(0, 17)]
    for i, y in enumerate(range(17, 66, 7)): w = [9, 10, 10, 9, 9, 8, 7][i]; pts += [(w, y), (w + 1, y + 3), (w - 1, y + 6)]
    d.forme(pts + [(6, 68), (0, 68)], PRUNE, True, 4)
    d.forme([(3, 4), (6, 2), (10, 6), (12, 14), (10, 21), (5, 20), (3, 16)], PRUNE, True, 3)
    for y in range(17, 66, 7): d.trait(y - 1, y, 0, 12, 34); d.trait(y + 2, y + 4, 8, 11, 46)
    d.plaques(60, [36, 47, 47, 35, 46], 10)
    d.trait(3, 5, 4, 8, ROSE); d.trait(19, 22, 0, 2, ROUGE_L, 6); d.hublots(26, 66, 7, (3, 5), [ROSE, ROUGE_L], 5, .9)
    for y in range(24, 64, 7): d.trait(y, y + 4, 0, 1, None, 6)      # arête dorsale
    d.paire("02_moteur_comete@5_nebula", 11, 64, 6)
    d.paire("17_torpilles", 7, 8, 6); d.module("27_camouflage@5_nebula", 15, 24); d.module("27_camouflage", 15, 45); d.module("24_plasma", 11, 32); d.module("24_plasma", 20, 32)
    d.module("12_reservoir", 13, 38); d.module("12_reservoir", 19, 38); d.module("13_oxygene", 16, 52); d.module("09_soute", 15, 58) 
    d.finir("k_murene", "Murène")

def enclume(teintes=ACIER, accent=26, fichier="l_enclume", nom="Enclume", m1="@4_cerbere", bandit=False):
    """Escorteur : une enclume. Court, épais, et bien trop armé pour sa taille."""
    d = Navire("e_escorteur", 54, 54)
    d.forme([(0, 5), (17, 5), (24, 9), (24, 17), (16, 21), (11, 25), (11, 29), (19, 33), (20, 44), (15, 47), (0, 47)], teintes, True, 4)
    d.trait(8, 18, 0, 19, None, 5); d.trait(34, 44, 0, 14, None, 5)
    d.plaques(110, [teintes[0], teintes[1], teintes[2], teintes[2], teintes[1] + 1, teintes[1] + 1], 12)
    for k in range(0, 24, 4): d.trait(5, 7, k, k + 2, accent); d.trait(5, 7, k + 2, k + 4, 1)
    d.trait(24, 26, 0, 12, accent); d.trait(42, 43, 14, 20, accent); d.trait(9, 11, 0, 3, ROUGE_L if bandit else CYAN, 6); d.trait(11, 12, 0, 4, 11); d.trait(14, 16, 22, 24, ROUGE_L)
    d.paire("02_moteur_comete", 9, 43, 6); d.paire("02_moteur_comete", 16, 43, 6); d.module("02_moteur_comete", 24, 43)
    d.module("18_batterie_lourde" if not bandit else "04_canon_lourd", 23, 13); d.paire("04_canon_lourd" + (m1 if not bandit else ""), 6, 10, 5); 
    if not bandit:
        d.paire("25_essaim", 13, 12, 6); d.paire("05_laser@4_cerbere", 11, 36, 4); d.module("11_bouclier@4_cerbere", 21, 26); d.module("11_bouclier@4_cerbere", 28, 26)
        d.module("12_reservoir", 22, 33); d.module("12_reservoir", 28, 33); d.module("13_oxygene", 18, 34); d.module("06_foreuse_taupe", 34, 34)
    else: d.paire("03_canon_leger@6_rafistole", 16, 11, 3)
    d.paire("38_blindage" + m1, 17, 20, 5); d.paire("38_blindage" + m1, 8, 33, 5)
    d.finir(fichier, nom)

def albatros():
    """Porte-vaisseaux : deux coques jumelles reliées par trois ponts, et le vide au milieu pour décoller."""
    d = Navire("f_porteur", 92, 116)
    for y0, y1 in ((22, 34), (54, 76), (88, 98)): d.forme([(0, y0), (26, y0 + 2), (26, y1 - 2), (0, y1)], (13, 15, 16), True, 3)
    d.forme([(27, 4), (32, 3), (39, 14), (43, 28), (44, 92), (41, 104), (22, 104), (20, 92), (20, 26), (23, 12)], GRIS, True, 4)
    d.plaques(420, [14, 15, 15, 16, 16, 17], 14)
    for y in (17, 40, 84): d.trait(y, y + 2, 20, 45, 21); d.trait(y + 2, y + 3, 20, 45, 20)
    d.hublots(20, 102, 2, (21, 42, 43), [CYAN, BLANC, JAUNE], 15, .75); d.hublots(24, 98, 3, (3, 9, 15), [JAUNE, CYAN], 16, .7)
    d.trait(6, 9, 29, 33, BLEUTE, 6); d.trait(9, 10, 27, 35, 11); d.trait(23, 24, 0, 18, CYAN); d.trait(96, 97, 0, 18, ORANGE)
    d.paire("19_moteur_titan", 4, 97, 10); d.paire("19_moteur_titan", 15, 97, 10)
    d.module("1f_citadelle", 38, 55)
    for y in (25, 45, 65): d.paire("20_pont_envol", 8, y, 12)
    d.module("1e_bouclier_forteresse", 41, 23); d.paire("11_bouclier", 27, 25, 5)
    d.paire("05_laser", 13, 12, 4); d.paire("05_laser", 3, 40, 4); d.paire("05_laser", 21, 85, 4); d.paire("05_laser", 28, 57, 4); d.paire("25_essaim", 12, 17, 6); d.paire("04_canon_lourd", 33, 90, 5)
    d.paire("28_drones_combat", 26, 64, 8);
    d.paire("10_grande_soute", 8, 85, 7); d.paire("12_reservoir", 16, 85, 4); d.paire("12_reservoir", 16, 91, 4); d.paire("13_oxygene", 34, 66, 4);
    d.module("07_foreuse_magma", 44, 89)
    d.finir("m_albatros", "Albatros")

def bastion():
    """Cuirassé : un trident. Trois proues, trois tourelles géantes, un château au centre."""
    d = Navire("g_cuirasse", 92, 132)
    d.forme([(0, 62), (30, 58), (41, 70), (43, 104), (36, 118), (0, 118)], (29, 14, 15), True, 3)
    d.forme([(18, 20), (25, 16), (31, 26), (35, 60), (34, 74), (20, 74), (16, 58), (16, 30)], (13, 15, 16), True, 4)
    d.forme([(0, 2), (4, 3), (9, 16), (12, 40), (13, 112), (0, 112)], (13, 15, 16), True, 5)
    d.plaques(520, [14, 14, 15, 15, 16, 29], 17)
    for y0, k0, k1 in ((30, 0, 12), (52, 16, 35), (78, 13, 43), (108, 13, 42)): d.trait(y0, y0 + 2, k0, k1, 30); d.trait(y0 + 2, y0 + 3, k0, k1, 26)
    for y0, y1, k in ((24, 72, 25), (82, 114, 28), (82, 112, 36)): d.trait(y0, y1, k, k + 1, 11, 3)
    d.hublots(10, 116, 3, (8, 11, 19, 32, 40), [JAUNE, ORANGE, ROUGE_L], 18, .6)
    d.trait(3, 6, 0, 3, ROUGE_L); d.trait(18, 21, 21, 26, ROUGE_L); d.trait(100, 101, 30, 40, ORANGE)
    d.paire("1d_moteur_colosse", 14, 113, 16); d.module("1d_moteur_colosse", 38, 113)
    d.module("1a_tourelle_titan", 39, 24); d.module("1a_tourelle_titan", 39, 42); d.module("1f_citadelle", 38, 62); d.module("1a_tourelle_titan", 39, 86)
    d.paire("18_batterie_lourde", 17, 26, 7); d.paire("18_batterie_lourde", 15, 40, 7); d.paire("18_batterie_lourde", 14, 62, 7); d.paire("18_batterie_lourde", 8, 84, 7)
    d.paire("17_torpilles", 22, 40, 6); d.paire("17_torpilles", 24, 62, 6); d.paire("26_aiguille", 41, 12, 5)
    d.paire("1e_bouclier_forteresse", 22, 82, 10); d.paire("10_grande_soute", 8, 95, 7); d.paire("10_grande_soute", 24, 95, 7)
    for x, y in ((16, 54), (24, 54), (4, 76), (4, 104), (18, 76), (33, 36)): d.paire("05_laser", x, y, 4)
    d.paire("12_reservoir", 17, 96, 4); d.paire("12_reservoir", 17, 103, 4); d.paire("13_oxygene", 32, 103, 4); d.module("07_foreuse_magma", 41, 104); d.module("08_grappin", 48, 105)
    d.finir("n_bastion", "Bastion")

def sagaie():
    """Vedette lance-missiles : une lame, et deux râteliers de missiles qui avancent de chaque côté."""
    d = Navire("h_vedette", 56, 96)
    d.forme([(0, 6), (3, 10), (6, 26), (8, 40), (9, 70), (6, 82), (0, 82)], CLAIR, True, 4)
    d.forme([(12, 14), (19, 10), (24, 18), (25, 48), (22, 62), (13, 60), (11, 40)], (12, 14, 16), True, 3)
    for y in (24, 38, 52): d.forme([(5, y), (14, y - 1), (14, y + 4), (5, y + 6)], (11, 12, 13), True, 2, False)
    d.forme([(8, 60), (20, 72), (21, 80), (13, 78), (8, 76)], ACIER, True, 2, False)
    d.plaques(150, [13, 15, 15, 16, 16, 17, 20], 21)
    d.trait(12, 14, 13, 24, 26); d.trait(56, 58, 12, 24, 26); d.trait(74, 76, 10, 21, 26)
    d.trait(20, 24, 0, 3, CYAN, 6); d.trait(24, 25, 0, 4, 11); d.trait(16, 17, 18, 20, ROUGE_L); d.hublots(30, 76, 2, (4, 7), [ORANGE, JAUNE, 12], 8)
    d.paire("02_moteur_comete@2_voltane", 6, 80, 6); d.paire("02_moteur_comete@2_voltane", 19, 78, 6)
    d.paire("2b_missile_chaleur", 7, 19, 5); d.paire("2c_missile_infrarouge", 6, 26, 6); d.paire("2d_missile_radar", 6, 34, 6); d.paire("2f_missile_filoguide", 7, 44, 6)
    d.module("2e_missile_lourd", 24, 32); d.module("03_canon_leger@4_cerbere", 26, 12)
    d.paire("05_laser", 5, 56, 4); d.module("11_bouclier@4_cerbere", 25, 44); d.module("11_bouclier@4_cerbere", 25, 51)
    d.paire("2g_lance_leurres", 6, 70, 4); d.module("2h_lance_paillettes", 26, 58); d.module("2h_lance_paillettes", 26, 63)
    d.module("12_reservoir", 25, 67); d.module("15_scanner", 26, 26); d.module("06_foreuse_taupe", 26, 74)
    d.finir("o_sagaie", "Sagaie")

def raie():
    """Bombardier d'altitude (version 32) : une aile, rien d'autre. Des soutes à bombes, et quatre petites tourelles pour se défendre."""
    d = Navire("n_bombardier_d_altitude", 88, 52)
    d.forme([(0, 3), (4, 5), (11, 14), (27, 24), (41, 32), (43, 37), (36, 38), (29, 35), (20, 42), (12, 38), (6, 46), (0, 46)], (11, 13, 14), True, 3)
    d.forme([(0, 5), (4, 9), (8, 18), (9, 32), (5, 42), (0, 42)], (13, 14, 15), True, 5)
    d.forme([(12, 20), (24, 27), (25, 33), (18, 37), (12, 35)], (12, 13, 14), True, 4, True)
    d.plaques(170, [12, 13, 13, 14, 14, 15], 33)
    d.trait(33, 35, 30, 42, 26); d.trait(35, 36, 32, 42, 25); d.trait(40, 42, 1, 6, 26); d.trait(20, 21, 12, 17, 25)
    d.trait(8, 12, 0, 3, BLEUTE, 7); d.trait(12, 13, 0, 4, 11); d.trait(32, 33, 38, 41, ROUGE_L); d.hublots(16, 36, 2, (9,), [ORANGE, JAUNE], 34, .5)
    d.paire("02_moteur_comete", 24, 35, 6); d.paire("02_moteur_comete", 37, 42, 6)
    d.paire("2r_soute_bombes", 37, 15, 6); d.paire("2r_soute_bombes", 25, 24, 6); d.paire("2s_bombe_planante", 38, 24, 4)
    d.paire("2g_lance_leurres", 19, 29, 4); d.paire("2h_lance_paillettes", 32, 22, 4)
    d.module("2t_bombe_lourde", 40, 31); d.module("11_bouclier", 41, 43); d.paire("12_reservoir", 32, 28, 4); d.module("13_oxygene", 34, 37)
    d.paire("05_laser", 33, 18, 4); d.paire("03_canon_leger", 15, 30, 3)
    d.finir("u_raie", "Raie")

# ------------------------------------------------------------------ escadre de bord (version 20) : les petits vaisseaux que les géants emportent
def moucheron():
    """Chasseur de bord : une goutte et trois ailerons plats. Fait en série, jamais seul."""
    d = Navire("i_chasseur_de_bord", 24, 26)
    d.forme([(0, 3), (2, 4), (4, 9), (4, 18), (3, 21), (0, 21)], GRIS, True, 4)
    d.forme([(3, 9), (9, 5), (11, 7), (11, 15), (9, 18), (3, 16)], (13, 15, 16), True, 2, False)
    d.trait(6, 8, 7, 12, 26); d.trait(14, 15, 7, 12, 26); d.trait(8, 14, 10, 11, 20); d.trait(5, 9, 0, 2, BLEUTE, 6); d.trait(9, 10, 0, 3, 11)
    d.paire("01_moteur_etincelle", 8, 19, 4); d.paire("03_canon_leger", 3, 9, 3)
    d.finir("p_moucheron", "Moucheron")

def lynx():
    """Intercepteur de bord : deux longs crocs qui portent chacun un missile, et le poste entre les deux."""
    d = Navire("j_intercepteur_de_bord", 28, 32)
    d.forme([(4, 2), (7, 1), (10, 6), (12, 16), (12, 25), (8, 28), (4, 26), (3, 12)], SARCELLE, True, 3)
    d.forme([(0, 11), (3, 12), (5, 18), (5, 27), (0, 27)], NACRE, True, 4)
    d.trait(3, 5, 5, 9, ORANGE); d.trait(22, 24, 6, 13, 26); d.trait(12, 15, 0, 2, CYAN, 6); d.trait(15, 16, 0, 3, 11); d.trait(8, 20, 11, 12, 21)
    d.module("02_moteur_comete@2_voltane", 11, 25); d.paire("01_moteur_etincelle", 5, 25, 4)
    d.paire("2c_missile_infrarouge", 4, 11, 6); d.module("03_canon_leger@4_cerbere", 12, 17); d.module("2g_lance_leurres", 12, 21)
    d.finir("q_lynx", "Lynx")

def cogneur():
    """Bombardier de bord : une tête de marteau pleine de torpilles sur un manche court."""
    d = Navire("k_bombardier_de_bord", 40, 38)
    d.forme([(0, 6), (14, 4), (18, 7), (18, 16), (13, 19), (0, 19)], KAKI, True, 4)
    d.forme([(0, 17), (7, 17), (8, 24), (7, 32), (0, 32)], (24, 43, 44), True, 3, False)
    d.plaques(40, [43, 44, 44, 45, 25], 31)
    for k in range(0, 18, 4): d.trait(5, 7, k, k + 2, 26); d.trait(5, 7, k + 2, k + 4, 1)
    d.trait(8, 11, 0, 3, JAUNE, 6); d.trait(11, 12, 0, 4, 41); d.trait(16, 18, 14, 17, ROUGE_L); d.trait(27, 29, 3, 8, 26)
    d.paire("02_moteur_comete@1_ferrand", 13, 30, 6)
    d.paire("17_torpilles", 4, 9, 6); d.module("21_dispersion", 18, 13); d.module("11_bouclier", 17, 20); d.paire("38_blindage@1_ferrand", 11, 13, 5)
    d.finir("r_cogneur", "Cogneur")

def fouine():
    """Éclaireur de bord : un croissant noir et mince. Il voit loin et on ne le voit pas."""
    d = Navire("l_eclaireur_de_bord", 34, 26)
    d.forme([(0, 3), (3, 4), (9, 8), (15, 15), (16, 21), (13, 18), (8, 16), (5, 20), (0, 21)], PRUNE, True, 3)
    d.trait(4, 7, 0, 2, ROSE, 6); d.trait(7, 8, 0, 3, 34); d.trait(16, 18, 14, 16, ROSE); d.trait(10, 11, 7, 11, 34); d.trait(13, 14, 10, 14, 34)
    d.module("02_moteur_comete@5_nebula", 14, 18); d.module("15_scanner", 15, 4); d.module("27_camouflage", 14, 11); d.paire("26_aiguille", 7, 9, 5)
    d.finir("s_fouine", "Fouine")

def taupin():
    """Ouvrier de bord : une barge carrée, une foreuse entre deux pinces. Il mine pendant que le géant attend."""
    d = Navire("m_ouvrier_de_bord", 38, 40)
    d.forme([(0, 10), (12, 10), (14, 13), (14, 31), (11, 34), (0, 34)], OCRE, True, 4)
    d.forme([(9, 2), (14, 2), (16, 6), (16, 14), (12, 15), (12, 8), (9, 6)], (12, 13, 14), True, 3)
    d.plaques(36, [24, 25, 26, 25, 44], 33)
    d.trait(3, 5, 9, 14, 1); d.trait(3, 5, 11, 12, 26); d.trait(29, 31, 0, 15, 1); d.trait(29, 31, 3, 6, 26); d.trait(29, 31, 9, 12, 26)
    d.trait(12, 15, 5, 9, CYAN, 6); d.trait(15, 16, 5, 10, 11); d.trait(20, 21, 12, 14, VERT_L)
    d.paire("02_moteur_comete@1_ferrand", 7, 32, 6); d.module("07_foreuse_magma", 16, 11); d.module("10_grande_soute", 12, 20); d.module("09_soute", 21, 20)
    d.module("08_grappin", 6, 8); d.module("03_canon_leger", 27, 14)
    d.finir("t_taupin", "Taupin")

GABARITS = {
    "n_bombardier_d_altitude": dict(nom="Bombardier d'altitude", description="Une aile pleine de bombes, pour raser une base. Quatre petites tourelles le défendent, pas plus : mieux vaut une escorte.", largeur=88, longueur=52, echelle=1.2, pixels=2100, prix=6200, plan="u_raie", coque=1.25, vitesse=1.0, virage=0.8, soute=0.5, bouclier=1.3, encombrement=0, radar=0.9, radar_secteur=200.0, radar_tour=2.4, radar_ecoute=1.1),
    "i_chasseur_de_bord": dict(nom="Chasseur de bord", description="Minuscule et bon marché. Tient partout sur un pont, et ne vient jamais seul.", largeur=24, longueur=26, pixels=340, prix=420, plan="p_moucheron", coque=0.75, vitesse=1.45, virage=1.6, degats=1.1, soute=0.2, autonomie=0.5, encombrement=1),
    "j_intercepteur_de_bord": dict(nom="Intercepteur de bord", description="Deux missiles infrarouges et un moteur trop gros pour lui.", largeur=28, longueur=32, pixels=580, prix=1100, plan="q_lynx", coque=0.65, vitesse=1.6, virage=1.45, degats=1.15, soute=0.2, autonomie=0.6, encombrement=1),
    "k_bombardier_de_bord": dict(nom="Bombardier de bord", description="Une tête pleine de torpilles. Lent, solide, fait pour les gros.", largeur=40, longueur=38, pixels=780, prix=1900, plan="r_cogneur", coque=1.3, vitesse=1.05, virage=1.05, degats=1.35, soute=0.3, autonomie=0.8, encombrement=2),
    "l_eclaireur_de_bord": dict(nom="Éclaireur de bord", description="Camouflé, avec des yeux partout et deux longs canons à rail. Il frappe de loin, puis disparaît.", largeur=34, longueur=26, pixels=440, prix=1500, plan="s_fouine", coque=0.6, vitesse=1.35, virage=1.4, soute=0.3, capteurs=1.5, furtif=1.5, encombrement=1),
    "m_ouvrier_de_bord": dict(nom="Ouvrier de bord", description="Foreuse, grappin et grande soute : il mine pendant que le géant attend.", largeur=38, longueur=40, pixels=900, prix=1600, plan="t_taupin", coque=1.1, vitesse=0.95, virage=0.95, soute=1.5, encombrement=2),
    "7_intercepteur": dict(nom="Intercepteur", description="Le plus vif de tous, presque rien dans le réservoir. Fait pour chasser en meute.", largeur=32, longueur=36, pixels=420, prix=950, plan="e_harpie", coque=0.6, vitesse=1.75, virage=1.5, degats=1.15, soute=0.3, autonomie=0.6, encombrement=1),
    "8_chasseur_lourd": dict(nom="Chasseur lourd", description="Bouclier, torpilles et drone de secours : il part loin et il revient.", largeur=44, longueur=46, pixels=900, prix=2100, plan="f_requin", coque=1.15, virage=1.45, degats=1.25, soute=0.5, bouclier=1.2, encombrement=2),
    "9_contrebandier": dict(nom="Contrebandier", description="Un cargo trafiqué. Il a l'air d'une épave, et il sème tout le monde.", largeur=48, longueur=58, pixels=1400, prix=2600, plan="g_vagabond", coque=0.95, vitesse=1.15, virage=1.2, soute=1.4, autonomie=1.3, encombrement=0),
    "a_corvette": dict(nom="Corvette", description="Longue, légère, six moteurs au bout de ses bras. Force les barrages.", largeur=56, longueur=96, echelle=1.25, pixels=2150, prix=4200, plan="h_estafette", coque=1.1, virage=0.95, soute=1.2, bouclier=1.2, encombrement=0),
    "b_navette": dict(nom="Navette d'assaut", description="Dépose quatre méchas et un speeder en pleine zone de tir. Blindée, lente.", largeur=60, longueur=54, pixels=1900, prix=3400, plan="i_crabe", coque=1.5, vitesse=0.9, virage=0.8, encombrement=0),
    "c_explorateur": dict(nom="Explorateur", description="Un laboratoire volant : boucliers renforcés, capteurs à longue portée, vivres pour des mois.", largeur=72, longueur=72, echelle=1.15, pixels=2150, prix=4800, plan="j_sextant", vitesse=0.85, virage=0.95, degats=0.8, soute=1.3, bouclier=1.5, capteurs=1.6, autonomie=2.0, encombrement=0),
    "d_raider": dict(nom="Raider", description="S'approche camouflé, frappe à la torpille, disparaît. Ne supporte pas un long combat.", largeur=36, longueur=76, echelle=1.15, pixels=1400, prix=4600, plan="k_murene", coque=0.85, vitesse=1.2, virage=1.3, degats=1.4, soute=0.6, furtif=2.0, encombrement=0),
    "e_escorteur": dict(nom="Escorteur", description="Court, épais, et bien trop armé pour sa taille.", largeur=54, longueur=54, echelle=1.1, pixels=1900, prix=5600, plan="l_enclume", coque=1.7, vitesse=0.95, virage=0.9, degats=1.5, soute=0.5, encombrement=0),
    "h_vedette": dict(nom="Vedette lance-missiles", description="Neuf tubes, tous les guidages, et des leurres plein les flancs. Peu de canons.", largeur=56, longueur=96, echelle=1.15, pixels=3000, prix=6400, plan="o_sagaie", coque=0.95, vitesse=1.15, virage=1.1, degats=1.1, soute=0.5, encombrement=0),
    "f_porteur": dict(nom="Porte-vaisseaux", description="Deux coques, six ponts d'envol. Il ne se bat pas : il envoie les autres.", largeur=92, longueur=116, echelle=1.7, pixels=6200, prix=15000, plan="m_albatros", coque=1.3, vitesse=0.4, virage=0.4, soute=1.6, bouclier=1.2, se_pose=False, encombrement=0, escadre=["p_moucheron", "p_moucheron", "q_lynx", "q_lynx", "s_fouine", "r_cogneur", "t_taupin"]),
    "g_cuirasse": dict(nom="Cuirassé", description="Trois proues, trois tourelles géantes. Fait pour affronter un autre géant. Ne quitte jamais l'orbite.", largeur=92, longueur=132, echelle=2.0, pixels=8000, prix=19000, plan="n_bastion", coque=2.0, vitesse=0.25, virage=0.35, degats=1.5, soute=0.6, se_pose=False, orbite_seulement=True, encombrement=0),
}

def gabarits():
    f = lambda v: str(v).lower() if isinstance(v, bool) else '"%s"' % v if isinstance(v, str) else "Array[String]([%s])" % ", ".join('"%s"' % x for x in v) if isinstance(v, list) else str(v)
    for ident, k in GABARITS.items():
        k = dict(k, plan="res://donnees/plans/%s.json" % k["plan"])
        with open(os.path.join(SORTIE, "..", "gabarits", ident + ".tres"), "w") as o:
            o.write('[gd_resource type="Resource" script_class="DonneesGabarit" format=3]\n\n[ext_resource type="Script" path="res://scripts/donnees/donnees_gabarit.gd" id="1"]\n\n[resource]\nscript = ExtResource("1")\n')
            o.write("".join("%s = %s\n" % (a, f(b)) for a, b in k.items()))

def escadre():
    moucheron(); lynx(); cogneur(); fouine(); taupin()

if __name__ == "__main__":
    gabarits(); escadre()
    harpie(); requin(); vagabond(); estafette(); crabe(); sextant(); murene(); enclume(); albatros(); bastion(); sagaie(); raie()
    harpie(KAKI, ROUGE_L, "bandit_3_ecorcheur", "Écorcheur", "03_canon_leger")
    enclume((43, 44, 44), 30, "bandit_4_casseur", "Casseur", "@6_rafistole", True)
