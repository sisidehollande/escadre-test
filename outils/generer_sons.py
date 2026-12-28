"""Fabrique les sons 8 bits et la musique du dossier sons/.

Tu peux aussi remplacer n'importe quel .wav par le tien, en gardant le même nom.
    python outils/generer_sons.py      (demande : pip install numpy)
"""
import os, wave
import numpy as np

SR = 22050
SORTIE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "sons")
rng = np.random.default_rng(1)

def t(d): return np.arange(int(d * SR)) / SR
def phase(f): return np.cumsum(np.broadcast_to(f, np.shape(f))) / SR
def carre(f, r=.5): return np.where(phase(f) % 1 < r, 1., -1.)
def tri(f): return 4 * np.abs(phase(f) % 1 - .5) - 1
def bruit(n, pas=1): return np.repeat(rng.uniform(-1, 1, n // pas + 1), pas)[:n]
def env(d, a=.004, p=3.): x = t(d); return np.minimum(x / a, 1) * (1 - x / d) ** p
def glisse(a, b, d, c=1.): return a + (b - a) * (t(d) / d) ** c
def grave(x, k): # filtre passe-bas simple
    y = np.convolve(x, np.ones(k) / k, "same"); return y
def ecrire(nom, x, vol=.8):
    x = x / (np.abs(x).max() + 1e-9) * vol
    x = np.round(x * 63) / 63                       # quantification : grain « 8 bits »
    with wave.open(os.path.join(SORTIE, nom + ".wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((x * 32000).astype("<i2").tobytes())

def effets():
    ecrire("canon", carre(glisse(900, 180, .16, .5), .3) * env(.16) + .3 * bruit(int(.16 * SR), 3) * env(.16, p=8), .55)
    ecrire("canon_rapide", carre(glisse(1300, 420, .08, .6), .25) * env(.08), .4)
    ecrire("canon_lourd", tri(glisse(260, 45, .42, .4)) * env(.42, p=2) + .5 * grave(bruit(int(.42 * SR), 4), 5) * env(.42, p=5), .85)
    ecrire("laser", carre(glisse(1900, 1200, .1), .5) * env(.1, p=2) * (.6 + .4 * np.sin(2 * np.pi * 90 * t(.1))), .3)
    ecrire("missile", grave(bruit(int(.5 * SR), 2), 3) * env(.5, .06, 2) + .35 * carre(glisse(140, 420, .5), .3) * env(.5, .05, 2), .5)
    ecrire("dard", carre(glisse(520, 1100, .11, 2), .2) * env(.11, p=2), .4)
    ecrire("plasma", tri(glisse(420, 90, .38, .5)) * env(.38, p=1.6) * (1 + .5 * np.sin(2 * np.pi * 38 * t(.38))), .7)
    d = .75; ecrire("explosion", grave(bruit(int(d * SR), 6), 4) * env(d, p=3) + .7 * tri(glisse(150, 30, d, .4)) * env(d, p=3), .85)
    d = 2.0; ecrire("explosion_grosse", grave(bruit(int(d * SR), 12), 9) * env(d, p=2.2) + .9 * tri(glisse(95, 22, d, .4)) * env(d, p=2) + .25 * bruit(int(d * SR), 3) * env(d, p=9), .95)
    d = .5; ecrire("bouclier", tri(glisse(300, 900, d)) * env(d, .05, 1.5) + .4 * tri(glisse(450, 1350, d)) * env(d, .05, 1.5), .5)
    d = .35; ecrire("bouclier_perdu", carre(glisse(700, 120, d, .7), .5) * env(d, p=1.5) * (np.sin(2 * np.pi * 28 * t(d)) > 0), .45)
    d = .8; ecrire("saut", grave(bruit(int(d * SR), 2), 4) * env(d, .25, 2) + .6 * tri(glisse(70, 700, d, 3)) * env(d, .3, 1.2), .6)
    d = .7; ecrire("charge", carre(glisse(110, 880, d, 2), .5) * np.linspace(.1, 1, int(d * SR)) * (.7 + .3 * np.sign(np.sin(2 * np.pi * 24 * t(d)))), .4)
    d = 1.1; ecrire("lance", (carre(glisse(620, 60, d, .5), .5) + .7 * tri(glisse(310, 30, d, .5)) + .5 * grave(bruit(int(d * SR), 3), 3)) * env(d, p=1.6), .85)
    ecrire("clic", carre(np.full(int(.04 * SR), 880.), .5) * env(.04), .3)
    ecrire("ordre", np.concatenate([carre(np.full(int(.05 * SR), f), .25) * env(.05, p=1.5) for f in (587., 880.)]), .32)
    ecrire("refus", np.concatenate([carre(np.full(int(.08 * SR), f), .5) * env(.08, p=1.) for f in (196., 147.)]), .35)
    ecrire("achat", np.concatenate([carre(np.full(int(.07 * SR), f), .25) * env(.07, p=1.2) for f in (523., 659., 784., 1047.)]), .35)
    ecrire("recolte", np.concatenate([carre(np.full(int(.06 * SR), f), .25) * env(.06, p=1.2) for f in (784., 988., 1319.)]), .35)
    ecrire("alerte", np.concatenate([carre(np.full(int(.22 * SR), f), .5) * env(.22, .01, .7) for f in (440., 330.) * 3]), .4)
    ecrire("victoire", np.concatenate([carre(np.full(int(d * SR), f), .25) * env(d, p=.8) for f, d in ((523., .14), (659., .14), (784., .14), (1047., .3), (784., .14), (1047., .7))]), .45)
    ecrire("defaite", np.concatenate([tri(np.full(int(d * SR), f)) * env(d, p=.8) for f, d in ((440., .3), (392., .3), (330., .3), (220., 1.))]), .6)

def sol():
    d = 1.2; ecrire("sonar", tri(np.full(int(d * SR), 1320.)) * env(d, .003, 4) + .5 * np.roll(tri(np.full(int(d * SR), 1320.)) * env(d, .003, 4), int(.35 * SR)) * (t(d) > .35), .4)
    d = 3.2; ecrire("seisme", grave(bruit(int(d * SR), 30), 60) * env(d, .5, 1.2) + .6 * tri(28 + 6 * np.sin(2 * np.pi * 5 * t(d))) * env(d, .4, 1.2), .9)
    d = .16; ecrire("radio", (carre(np.full(int(d * SR), 1180.), .5) * (t(d) < .05) + carre(np.full(int(d * SR), 1560.), .5) * (t(d) > .08) * (t(d) < .13)) * .6 + bruit(int(d * SR)) * .12, .3)
    d = .45; ecrire("largage", tri(glisse(520, 130, d, .6)) * env(d, .01, 1.6) + .4 * grave(bruit(int(d * SR), 2), 4) * env(d, .02, 2), .5)
    d = .8; ecrire("impact", tri(glisse(110, 32, d, .4)) * env(d, p=2.5) + .6 * grave(bruit(int(d * SR), 8), 6) * env(d, p=4), .8)
    d = 4.2; ecrire("descente", grave(bruit(int(d * SR), 5), 9) * np.sin(np.pi * t(d) / d) ** 1.5 + .4 * tri(glisse(60, 150, d, 1.5)) * np.sin(np.pi * t(d) / d), .8)
    d = .17; ecrire("forage", (carre(95 + 30 * np.sin(2 * np.pi * 31 * t(d)), .4) * .5 + grave(bruit(int(d * SR), 3), 3)) * env(d, .02, .6), .5)
    d = .2; ecrire("pas", tri(glisse(95, 38, d, .5)) * env(d, p=2.5) + .35 * grave(bruit(int(d * SR), 6), 5) * env(d, p=5), .7)
    d = .22; ecrire("propulseur", grave(bruit(int(d * SR), 2), 4) * env(d, .03, 1) + .2 * tri(glisse(180, 260, d)) * env(d, .03, 1), .4)
    n = int(6 * SR); X = np.fft.rfft(rng.standard_normal(n)); f = np.fft.rfftfreq(n, 1 / SR)       # vent : bruit filtré, bouclé sans couture
    b = lambda c, l: np.fft.irfft(X * np.exp(-((f - c) / l) ** 2), n)
    k = 2 * np.pi * np.arange(n) / n; w = b(260, 160) * (1 + .4 * np.sin(k * 2)) + .7 * b(620, 90) * (.5 + .5 * np.sin(k * 3 + 1)) ** 2 + .5 * b(980, 60) * (.5 + .5 * np.sin(k * 5)) ** 3
    ecrire("vent", w, .7)

def vitesse():
    n = int(1.0 * SR); x = np.arange(n) / SR                                    # moteur : des notes entières sur une seconde, donc bouclées sans couture
    m = .5 * np.where((62 * x) % 1 < .35, 1., -1.) + .6 * (4 * np.abs((93 * x) % 1 - .5) - 1) + .25 * np.where((124 * x) % 1 < .5, 1., -1.) * (.6 + .4 * np.sin(2 * np.pi * 8 * x))
    X = np.fft.rfft(np.random.default_rng(4).standard_normal(n)); f = np.fft.rfftfreq(n, 1 / SR); b = np.fft.irfft(X * np.exp(-((f - 900) / 500) ** 2), n)
    ecrire("moteur", np.convolve(np.tile(m, 3), np.ones(5) / 5, "same")[n:2 * n] + .5 * b / b.std() * .5, .6)
    d = .9; ecrire("turbo", grave(bruit(int(d * SR), 2), 3) * env(d, .03, 1.6) + .7 * tri(glisse(90, 620, d, .6)) * env(d, .02, 1.8) + .3 * carre(glisse(180, 1240, d, .6), .3) * env(d, .02, 3), .8)
    d = .38; ecrire("frole", grave(bruit(int(d * SR), 2), 3) * np.sin(np.pi * t(d) / d) ** 3 + .3 * tri(glisse(520, 190, d)) * np.sin(np.pi * t(d) / d) ** 3, .6)

def armement():
    d = 1.3; ecrire("onde", 1.1 * tri(glisse(150, 24, d, .4)) * env(d, .02, 1.7) + .7 * grave(bruit(int(d * SR), 7), 7) * env(d, .03, 2.2) + .25 * carre(glisse(700, 90, d, .3), .5) * env(d, p=5), .9)
    d = .55; ecrire("impulsion", carre(glisse(1100, 70, d, .35), .5) * env(d, p=2.2) * (.55 + .45 * np.sign(np.sin(2 * np.pi * 31 * t(d)))) + .8 * tri(glisse(120, 40, d, .5)) * env(d, p=1.8), .6)
    d = 1.; ecrire("rayon", .6 * carre(np.full(int(d * SR), 88.), .5) + .7 * tri(np.full(int(d * SR), 44.)) + .35 * tri(np.full(int(d * SR), 352.)) * (1 + .5 * np.sin(2 * np.pi * 12 * t(d))) + .2 * carre(np.full(int(d * SR), 176.), .25), .6)
    d = .3; ecrire("grenaille", grave(bruit(int(d * SR), 3), 3) * env(d, p=5) + .6 * tri(glisse(220, 50, d, .4)) * env(d, p=4), .75)
    d = .16; ecrire("flamme", grave(bruit(int(d * SR), 3), 5) * env(d, .03, .8), .4)
    d = .26; ecrire("arc", carre(glisse(1500, 300, d) * (1 + .5 * np.sign(np.sin(2 * np.pi * 67 * t(d)))), .3) * env(d, p=1.6) + .5 * bruit(int(d * SR), 2) * env(d, p=4), .4)
    d = .6; ecrire("rail", carre(glisse(2600, 90, d, .25), .4) * env(d, p=3) + .8 * tri(glisse(180, 34, d, .4)) * env(d, p=2.4) + .4 * bruit(int(d * SR)) * env(d, p=12), .8)

def faune():
    d = .5; f = glisse(150, 70, d, .7) * (1 + .12 * np.sign(np.sin(2 * np.pi * 27 * t(d)))); ecrire("grogne", grave(carre(f, .3), 3) * env(d, .06, 1.2) + .5 * grave(bruit(int(d * SR), 4), 5) * env(d, .08, 1.4), .6)
    d = .15; ecrire("morsure", grave(bruit(int(d * SR), 2), 2) * env(d, .002, 6) + .6 * carre(glisse(420, 90, d, .5), .3) * env(d, p=3), .65)
    d = .5; ecrire("fouille", .5 * carre(glisse(300, 900, d, 2), .25) * env(d, .02, 1.5) + .5 * bruit(int(d * SR), 5) * env(d, .01, 3), .45)

def musique():
    noire = 60 / 84; mesure = 4 * noire
    note = lambda n: 440 * 2 ** ((n - 69) / 12)
    accords = [(45, (57, 60, 64)), (41, (57, 60, 65)), (48, (55, 60, 64)), (43, (55, 59, 62)),
               (45, (57, 60, 64)), (41, (57, 60, 65)), (38, (57, 62, 65)), (40, (56, 59, 64))]
    melodie = [[(76, 2), (74, 1), (72, 1)], [(69, 3), (72, 1)], [(76, 1.5), (79, .5), (76, 2)], [(74, 3), (71, 1)],
               [(72, 2), (76, 1), (81, 1)], [(79, 1), (77, 1), (72, 2)], [(74, 1.5), (77, .5), (81, 2)], [(80, 2), (76, 2)]]
    total = int(16 * mesure * SR); son = np.zeros(total + SR * 3)
    def poser(x, quand): i = int(quand * SR); son[i:i + len(x)] += x
    for m in range(16):
        basse, acc = accords[m % 8]; t0 = m * mesure
        for k, dur in ((0, 1.5), (1.5, .5), (2, 1.5), (3.5, .5)):
            d = dur * noire; poser(.34 * tri(np.full(int(d * SR), note(basse))) * env(d, .01, .8), t0 + k * noire)
        d = mesure                                                           # nappe
        for n in acc: poser(.045 * grave(carre(np.full(int(d * SR), note(n)), .5) + carre(np.full(int(d * SR), note(n) * 1.004), .5), 9) * np.minimum(1, np.minimum(t(d) / .5, (d - t(d)) / .4)), t0)
        gamme = [acc[0], acc[1], acc[2], acc[1] + 12, acc[2], acc[1], acc[0] + 12, acc[2]]
        for k in range(16):                                                  # arpège
            d = noire / 4 * 1.8; poser((.05 + .02 * (k % 4 == 0)) * carre(np.full(int(d * SR), note(gamme[k % 8] + 12)), .125) * env(d, .003, 2.5), t0 + k * noire / 4)
        if m >= 8:
            q = 0.
            for n, dur in melodie[m - 8]:
                d = dur * noire; x = carre(note(n) * (1 + .004 * np.sin(2 * np.pi * 5.5 * t(d)) * np.minimum(1, t(d) / .4)), .25) * env(d, .02, .7)
                poser(.085 * x, t0 + q); poser(.03 * x, t0 + q + noire * .75); q += dur * noire
            for k in (0, 1, 2, 3): poser(.05 * bruit(int(.05 * SR), 2) * env(.05), t0 + (k + .5) * noire)
        for k in (0, 2): poser(.3 * tri(glisse(120, 42, .16, .5)) * env(.16, p=2), t0 + k * noire)
    son[:len(son) - total] += son[total:]                                    # la fin déborde sur le début : boucle propre
    ecrire("musique", son[:total], .7)

def chocs_et_drones():
    d = .55; ecrire("collision", grave(bruit(int(d * SR), 5), 3) * env(d, p=5) + .8 * tri(glisse(120, 34, d, .4)) * env(d, p=3) + .35 * carre(glisse(740, 310, d, .3), .4) * env(d, p=9) + .25 * carre(np.full(int(d * SR), 523.), .3) * env(d, .06, 7), .85)
    d = .7; ecrire("furtif", (tri(glisse(880, 140, d, .6)) + .4 * carre(glisse(1320, 210, d, .6), .2)) * env(d, .04, 1.4) * (.7 + .3 * np.sin(2 * np.pi * 17 * t(d))), .45)
    d = .45; ecrire("furtif_fin", (tri(glisse(160, 940, d, 1.6)) + .3 * bruit(int(d * SR), 3)) * env(d, .02, 1.6), .45)
    d = .4; ecrire("drone", np.concatenate([carre(glisse(f, f * 1.5, .12), .3) * env(.12, p=1.2) for f in (330., 415., 523.)]) + .2 * grave(bruit(3 * int(.12 * SR), 2), 3), .4)

def recolte():
    d = .22; ecrire("prise", .8 * grave(bruit(int(d * SR), 2), 4) * env(d, p=9) + .5 * carre(glisse(420, 260, d, .4), .3) * env(d, p=7), .5)     # pince qui se ferme
    d = .5; ecrire("treuil", (.4 * carre(np.full(int(d * SR), 92.), .3) + .3 * tri(glisse(180, 230, d))) * (.55 + .45 * np.sign(np.sin(2 * np.pi * 22 * t(d)))) * env(d, .05, 1.0), .4)
    d = .3; ecrire("chute", grave(bruit(int(d * SR), 6), 6) * env(d, p=6) + .6 * tri(glisse(110, 50, d, .5)) * env(d, p=5), .6)                 # bloc qui tombe

def missiles():
    d = .09; ecrire("alerte_missile", carre(np.full(int(d * SR), 1480.), .5) * env(d, .002, .5), .3)                     # bip d'alerte
    d = .22; ecrire("verrou", np.concatenate([carre(np.full(int(.07 * SR), f), .25) * env(.07, .003, .8) for f in (988., 1319., 1319.)]), .3)
    d = .4; ecrire("leurre", grave(bruit(int(d * SR), 2), 3) * env(d, .005, 4) + .4 * tri(glisse(700, 160, d, .5)) * env(d, p=4), .5)   # salve de leurres

if __name__ == "__main__":
    os.makedirs(SORTIE, exist_ok=True); effets(); sol(); vitesse(); armement(); musique(); chocs_et_drones(); recolte(); missiles()
    print(len(os.listdir(SORTIE)), "fichiers dans sons/")
