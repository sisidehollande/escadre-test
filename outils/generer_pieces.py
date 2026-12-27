#!/usr/bin/env python3
"""Fabrique les pièces du concepteur et les marques (donnees/modules/3x à 6x, donnees/marques/).
Lancer depuis la racine du projet : python3 outils/generer_pieces.py
Les fiches produites restent modifiables dans Godot : ne relance l'outil que si tu veux repartir d'ici.

Dessin : le nez en haut, une lettre par pixel (liste dans scripts/plan.gd).
A = couleur claire de la marque, a = couleur sombre, S = accent. # = sortie de tuyère, . = rien.
mir() complète une moitié gauche. Les pièces centrales ont ainsi une largeur paire, comme la grille : elles tombent pile sur l'axe.
"""
import os
G = dict(zip("MOTEUR CANON FOREUSE GRAPPIN SOUTE BOUCLIER RESERVOIR OXYGENE BAIE SCANNER PONT POSTE COQUE AILE CHAMBRE TUYERE POMPE RADIATEUR BLINDAGE FURTIF DRONES".split(), range(21)))

def ecrire(chemin, classe, script, vals):
    def f(v):
        if isinstance(v, bool): return str(v).lower()
        if isinstance(v, str): return '"%s"' % v
        if isinstance(v, list): return 'Array[%s]([%s])' % ('int' if v and isinstance(v[0], int) else 'String', ', '.join(f(x) for x in v))
        return str(v)
    os.makedirs(os.path.dirname(chemin), exist_ok=True)
    with open(chemin, 'w') as o:
        o.write('[gd_resource type="Resource" script_class="%s" format=3]\n\n[ext_resource type="Script" path="res://scripts/donnees/%s.gd" id="1"]\n\n[resource]\nscript = ExtResource("1")\n' % (classe, script))
        o.write(''.join('%s = %s\n' % (k, f(v)) for k, v in vals.items()))

def marque(ident, nom, logo, devise, desc, genres, livree, **k):
    ecrire('donnees/marques/%s.tres' % ident, 'DonneesMarque', 'donnees_marque', dict(nom=nom, logo=logo, devise=devise, description=desc, genres=[G[g] for g in genres.split()], claire=livree[0], sombre=livree[1], accent=livree[2], **k))

def mir(l): return [r + r[::-1] for r in l]
m = mir

def piece(ident, nom, desc, genre, d, h, **k):
    assert len(d) == len(h) and all(len(a) == len(b) == len(d[0]) for a, b in zip(d, h)), (ident, [len(a) for a in d], [len(a) for a in h])
    v = dict(valeur=0.0, masse=3.0, prix=60); v.update(k)
    ecrire('donnees/modules/%s.tres' % ident, 'DonneesModule', 'donnees_module', dict(nom=nom, description=desc, genre=G[genre], **v, dessin=d, hauteurs=h))

def arme_piece(ident, nom, desc, arme, d, h, **k):
    """Une pièce CANON, avec le lien vers la fiche de son arme."""
    piece(ident, nom, desc, 'CANON', d, h, **k)
    p = 'donnees/modules/%s.tres' % ident; t = open(p).read()
    t = t.replace('\n[resource]', '[ext_resource type="Resource" path="res://donnees/armes/%s.tres" id="2"]\n\n[resource]' % arme, 1).replace('\ngenre = ', '\narme = ExtResource("2")\ngenre = ', 1)
    open(p, 'w').write(t)

# ------------------------------------------------------------------ marques
marque('1_ferrand', 'Ferrand', 'FF', "Lourd, donc solide", "Matériel de chantier. Très solide et peu cher, mais lourd.", 'MOTEUR FOREUSE GRAPPIN SOUTE RESERVOIR BAIE COQUE BLINDAGE CHAMBRE TUYERE', (26, 25, 11), prix=0.8, masse=1.35, valeur=1.05, solidite=1.5, conso=1.1, chaleur=0.8)
marque('2_voltane', 'Voltane', 'V', "La vitesse d'abord", "Écurie de course. Puissant, cher, et ça chauffe.", 'MOTEUR AILE CHAMBRE TUYERE POMPE RADIATEUR CANON POSTE', (18, 16, 31), prix=1.6, valeur=1.28, solidite=0.8, chaleur=1.5, conso=1.15, cadence=1.2)
marque('3_plume', 'Plume', 'P', "Chaque gramme compte", "Alliages ultralégers et moteurs sobres. Fragile.", 'MOTEUR SOUTE RESERVOIR OXYGENE POSTE COQUE AILE CHAMBRE TUYERE POMPE GRAPPIN SCANNER', (22, 21, 20), prix=1.3, masse=0.6, valeur=0.95, solidite=0.7, conso=0.8)
marque('4_cerbere', 'Cerbère', 'C3', "Trois têtes, zéro excuse", "Fournisseur des armées. Armes, blindages et boucliers.", 'CANON BOUCLIER BLINDAGE COQUE POSTE AILE RADIATEUR DRONES', (38, 37, 31), prix=1.45, masse=1.15, valeur=1.2, solidite=1.35, degats=1.25)
marque('5_nebula', 'Nébula', 'N', "La science voit loin", "Laboratoire. Boucliers, air, détection et réacteurs froids.", 'BOUCLIER OXYGENE SCANNER POSTE RADIATEUR CHAMBRE POMPE FOREUSE CANON FURTIF DRONES', (47, 46, 22), prix=1.5, masse=0.9, valeur=1.3, chaleur=0.6, cadence=1.1, degats=0.95)
marque('6_rafistole', 'Rafistole', 'R', "Presque comme neuf", "Pièces de casse. À moitié prix, et ça se sent un peu.", 'MOTEUR CANON FOREUSE GRAPPIN SOUTE BOUCLIER RESERVOIR OXYGENE BAIE SCANNER POSTE COQUE AILE CHAMBRE TUYERE POMPE RADIATEUR BLINDAGE FURTIF DRONES', (45, 43, 24), prix=0.5, masse=1.1, valeur=0.85, solidite=0.85, chaleur=1.15, conso=1.15, degats=0.85, cadence=0.95)

# ------------------------------------------------------------------ postes de pilotage
piece('30_poste_bulle', 'Bulle', "Petit poste vitré. Vue dégagée, manœuvre vive.", 'POSTE', m(["...3", "..3a", "..Ac", ".aAC", ".aCc", ".aAA", "SaaA", "SaAA", "2333"]), m(["0002", "0023", "0034", "0245", "0245", "0244", "2344", "2344", "2333"]), valeur=20.0, masse=3.0, prix=70, porteuse=True, solidite=22.0, manoeuvre=5.0)
piece('31_poste_fleche', 'Flèche', "Nez effilé de chasseur. Rapide à tourner.", 'POSTE', m(["...S", "...A", "..aA", "..aA", "..Ac", ".aAC", ".aCc", ".aCC", ".aAc", "SaaA", "SaAA", "aaAA", "2333"]), m(["0001", "0002", "0023", "0023", "0034", "0245", "0245", "0245", "0245", "2344", "2344", "2344", "2333"]), valeur=10.0, masse=4.0, prix=130, porteuse=True, solidite=28.0, manoeuvre=9.0)
piece('32_passerelle', 'Passerelle', "Grand poste pour équipage nombreux. Beaucoup d'air.", 'POSTE', m(["....aAA", "..aaAAA", ".aAcCcC", ".aCcCcC", "aaAAAAA", "aA*AAaa", "SaAAa55", "SaAAa5w", "aaAAa55", "2233333"]), m(["0000222", "0022333", "0234444", "0234444", "2345555", "2345566", "2345577", "2345577", "2345566", "2333333"]), valeur=90.0, masse=12.0, prix=290, porteuse=True, solidite=70.0)

# ------------------------------------------------------------------ coques
piece('33_fuselage_court', 'Fuselage court', "Section de coque. D'autres pièces se posent dessus.", 'COQUE', m(["233a", "2aAA", "2aAA", "SaA5", "2aAA", "2aAA", "233a"]), m(["2333", "2344", "2344", "3344", "2344", "2344", "2333"]), masse=4.0, prix=35, porteuse=True, solidite=45.0)
piece('34_fuselage_long', 'Fuselage long', "Longue section, avec de la place pour les armes et les soutes.", 'COQUE', m(["2333a", "2aAAA", "2aAAA", "SaA55", "SaA5w", "2aAAA", "2aAAA", "2aAAA", "SaA5w", "SaA55", "2aAAA", "2aAAA", "2333a"]), m(["23333", "23444", "23455", "33455", "33455", "23455", "23455", "23455", "33455", "33455", "23455", "23444", "23333"]), masse=8.0, prix=75, porteuse=True, solidite=95.0)
piece('35_carrefour', 'Carrefour', "Nœud large : on y accroche des pièces sur les quatre côtés.", 'COQUE', m([".233a", "2aAAA", "3AA5S", "3A55*", "aAS*w", "3A55*", "3AA5S", "2aAAA", ".233a"]), m(["02333", "23444", "34455", "34556", "34566", "34556", "34455", "23444", "02333"]), masse=6.0, prix=60, porteuse=True, solidite=70.0)
piece('36_nez', 'Nez pointu', "Ferme l'avant. Fend la poussière et les ennuis.", 'COQUE', m(["...S", "...A", "..aA", "..aA", ".aAA", ".aAA", "2aAA"]), m(["0001", "0002", "0023", "0023", "0234", "0234", "2344"]), masse=2.0, prix=30, porteuse=True, solidite=22.0, manoeuvre=2.0)
piece('37_pylone', 'Pylône', "Bras qui écarte un moteur ou une arme du fuselage.", 'COQUE', ["2aaaaaa2", "SAAAAAAS", "SAAAAAAS", "2aaaaaa2"], ["11222211", "22333322", "22333322", "11222211"], masse=1.5, prix=20, porteuse=True, solidite=14.0)
piece('38_blindage', 'Blindage', "Plaque à boulonner sur la coque.", 'BLINDAGE', ["5AAA5", "A5a5A", "AaSaA", "A5a5A", "5AAA5"], ["11111", "12221", "12221", "12221", "11111"], masse=5.0, prix=70, solidite=60.0)

# ------------------------------------------------------------------ ailes, dessinées pour la gauche (l'atelier les retourne à droite)
piece('40_aileron', 'Aileron', "Petite dérive.", 'AILE', ["....a", "...aA", "..aAA", ".SaAA", "SAaAA", "SAAaA", "S.2aa"], ["00001", "00012", "00122", "01122", "11222", "11222", "10122"], valeur=5.0, masse=1.0, prix=30, porteuse=True, solidite=8.0)
piece('41_aile_delta', 'Aile delta', "Grande aile en flèche, avec un point d'emport.", 'AILE', ["..........a", "........aaA", "......aaAAA", ".....aAAAAA", "....aAAA5AA", "...aAAA5w5A", "..aAAAAA5AA", ".aAAAAAAAAA", "SSaaaAAAAAA", "SS..SSaaaAA", "S.....SSSaa"], ["00000000001", "00000000112", "00000011222", "00000112222", "00001122233", "00011222333", "00112222233", "01122222222", "11112222222", "11001111222", "10000011112"], valeur=14.0, masse=5.0, prix=110, porteuse=True, solidite=30.0)
piece('42_aile_droite', 'Aile droite', "Aile longue et fine : le plus de manœuvre.", 'AILE', ["SSaaaaaaaaaaa", "SAAAAAAAAAAAA", "SAAA5AAAA5AAA", "SaaaaaaaaaaAA", "S.........aaa"], ["1111111112222", "1122222222233", "1122322223233", "1111111111222", "1000000000111"], valeur=18.0, masse=6.0, prix=160, porteuse=True, solidite=26.0)
piece('43_canard', 'Plan canard', "Petite aile à mettre à l'avant.", 'AILE', ["....aaA", "..aaAAA", "SaAAAAA", "SS.aaaa"], ["0000112", "0011222", "1122222", "1101111"], valeur=8.0, masse=1.5, prix=55, porteuse=True, solidite=8.0)

# ------------------------------------------------------------------ moteurs à monter : réservoir, pompe, chambre, tuyère, radiateur
piece('50_chambre_s', 'Chambre S', "Cœur de petit moteur. Colle une tuyère derrière.", 'CHAMBRE', m(["2aA", "aS*", "a*+", "aS*", "2aA"]), m(["233", "344", "344", "344", "233"]), valeur=110.0, masse=3.0, prix=80, chaleur=2.0)
piece('51_chambre_m', 'Chambre M', "Cœur de moteur moyen. Colle une tuyère derrière.", 'CHAMBRE', m(["22aA", "2aAS", "aS**", "aS*+", "aS**", "2aAS", "22aA"]), m(["2333", "3444", "4555", "4555", "4555", "3444", "2333"]), valeur=290.0, masse=9.0, prix=230, chaleur=5.0)
piece('52_chambre_xl', 'Chambre XL', "Cœur de moteur géant, pour les gros tonnages.", 'CHAMBRE', m(["222aAA", "22aAAS", "2aAS**", "aAS***", "aS**++", "aS**++", "aS**++", "aAS***", "2aAS**", "22aAAS", "222aAA"]), m(["233333", "344444", "455555", "456666", "456666", "456666", "456666", "456666", "455555", "344444", "233333"]), valeur=1050.0, masse=36.0, prix=820, chaleur=14.0)
piece('54_tuyere_conique', 'Tuyère conique', "Simple et légère.", 'TUYERE', m([".2a", ".3a", "2aa", "###"]), m(["022", "023", "233", "333"]), valeur=1.0, masse=1.0, prix=30)
piece('55_tuyere_longue', 'Tuyère longue', "Détente complète : plus de poussée, moins de carburant.", 'TUYERE', m([".2a", ".SA", ".3a", ".SA", "2aa", "2SA", "###"]), m(["022", "023", "023", "023", "233", "233", "333"]), valeur=1.18, masse=2.5, prix=90, conso=0.8)
piece('56_tuyere_vectorielle', 'Tuyère vectorielle', "Elle s'oriente : le vaisseau tourne beaucoup mieux.", 'TUYERE', m([".2S", ".Sa", "SaA", "S3S", "###"]), m(["022", "033", "233", "233", "333"]), valeur=1.0, masse=2.0, prix=120, manoeuvre=14.0)
piece('57_aerospike', 'Aérospike', "Tuyère sans paroi. La plus puissante, et la plus chaude.", 'TUYERE', m(["22aA", "2SaA", "S#aS", "##S*", "####"]), m(["2233", "2334", "3344", "3334", "3333"]), valeur=1.38, masse=3.5, prix=210, chaleur=2.0, conso=1.05)
piece('58_tuyere_large', 'Tuyère large', "Pour les chambres M et XL.", 'TUYERE', m(["..22aA", "..2SaA", ".22aaA", ".2SaaA", "22aaAA", "######"]), m(["002233", "002333", "022333", "023333", "233333", "333333"]), valeur=1.12, masse=5.0, prix=150)
piece('60_turbopompe', 'Turbopompe', "Collée à une chambre : +25 % de poussée, plus de chaleur.", 'POMPE', m(["2S2", "SA*", "2S2"]), m(["122", "233", "122"]), valeur=0.25, masse=1.5, prix=90, chaleur=2.0, conso=1.2)
piece('61_radiateur', 'Radiateur', "Évacue la chaleur des moteurs.", 'RADIATEUR', ["2a2", "SrS", "aSa", "SrS", "aSa", "SrS", "2a2"], ["111", "222", "222", "222", "222", "222", "111"], valeur=4.0, masse=1.0, prix=45)
piece('62_reservoir_long', 'Réservoir long', "Collé à une chambre, il l'alimente en direct : 15 % de carburant économisé.", 'RESERVOIR', m([".2a", "2aA", "SSS", "aA5", "aA5", "aA5", "aA5", "SSS", "2aA", ".2a"]), m(["022", "233", "344", "344", "344", "344", "344", "344", "233", "022"]), valeur=110.0, masse=6.0, prix=140)
piece('63_cuve', 'Cuve sphérique', "Beaucoup de carburant dans une grosse boule.", 'RESERVOIR', m(["..2aa", ".2aAA", "2aAAA", "aAA55", "SSSSS", "aAA55", "2aAAA", ".2aAA", "..2aa"]), m(["00233", "02455", "24566", "35677", "35677", "35677", "24566", "02455", "00233"]), valeur=230.0, masse=13.0, prix=290)
# ------------------------------------------------------------------ vaisseaux tout montés, proposés en exemple dans l'atelier
def vaisseau(fichier, nom, gabarit, large, long, pieces):
    """pieces : (id, x, y) ou (id, x, y, "2") pour poser aussi la jumelle retournée de l'autre côté."""
    import json, re
    mods = []
    for p in pieces:
        mods.append({"id": p[0], "x": p[1], "y": p[2]})
        if len(p) > 3:
            t = open('donnees/modules/%s.tres' % p[0].split('@')[0]).read()
            w = len(re.search(r'dessin = Array\[String\]\(\["([^"]+)"', t).group(1))
            mods.append({"id": p[0], "x": large - p[1] - w, "y": p[2], "m": True})
    json.dump({"nom": nom, "gabarit": gabarit, "couleur": ["00" * large] * long, "relief": ["3" * large] * long, "modules": mods}, open('donnees/plans/%s.json' % fichier, 'w'), ensure_ascii=False, indent=1)

vaisseau('7_bricole', 'Bricole', '2_polyvalent', 40, 56, [
    ('30_poste_bulle@6_rafistole', 16, 10), ('33_fuselage_court@6_rafistole', 16, 19), ('33_fuselage_court@1_ferrand', 16, 26), ('50_chambre_s@6_rafistole', 17, 33), ('54_tuyere_conique@6_rafistole', 17, 38),
    ('40_aileron@6_rafistole', 11, 26, 2), ('03_canon_leger@6_rafistole', 12, 29, 2), ('06_foreuse_taupe', 18, 20), ('09_soute', 17, 27)])
vaisseau('8_cyclone', 'Cyclone', '2_polyvalent', 40, 56, [
    ('30_poste_bulle@3_plume', 16, 4), ('35_carrefour@3_plume', 15, 13), ('34_fuselage_long@3_plume', 15, 22), ('41_aile_delta@2_voltane', 4, 24, 2), ('51_chambre_m@5_nebula', 16, 35), ('58_tuyere_large@2_voltane', 14, 42),
    ('60_turbopompe', 10, 36, 2), ('61_radiateur@4_cerbere', 11, 39, 2), ('21_dispersion@4_cerbere', 7, 30, 2), ('09_soute@3_plume', 17, 23), ('12_reservoir@3_plume', 18, 28), ('06_foreuse_taupe', 18, 15)])
vaisseau('9_guepe', 'Guêpe', '1_chasseur', 26, 34, [
    ('31_poste_fleche@2_voltane', 9, 2), ('62_reservoir_long@3_plume', 10, 15), ('50_chambre_s@2_voltane', 10, 25), ('54_tuyere_conique@2_voltane', 10, 30),
    ('43_canard@2_voltane', 3, 19, 2), ('40_aileron@4_cerbere', 5, 25, 2), ('03_canon_leger@4_cerbere', 6, 20, 2)])
# ------------------------------------------------------------------ camouflage et drones
piece('27_camouflage', 'Camouflage', "Cache le vaisseau (touche X). Tirer, forer ou te cogner te trahit.", 'FURTIF', m(["AkS", "k*k", "S*k", "k*k", "AkS"]), m(["122", "233", "244", "233", "122"]), valeur=11.0, masse=5.0, prix=780)
piece('28_drones_combat', 'Drones de combat', "Baie de deux drones armés. Ils défendent le vaisseau ou attaquent ta cible.", 'DRONES', m(["2aAA", "a1bb", "a*b1", "a1bb", "a111", "2aaa"]), m(["1222", "2011", "2012", "2011", "2000", "1222"]), valeur=2.0, masse=8.0, prix=720, drone="combat")
piece('29_drones_mineurs', 'Drones mineurs', "Baie de deux drones qui forent et rapportent le minerai tout seuls.", 'DRONES', m(["2aAA", "a1oo", "a+oO", "a1oo", "a111", "2aaa"]), m(["1222", "2011", "2012", "2011", "2000", "1222"]), valeur=2.0, masse=8.0, prix=540, drone="mineur")
piece('2a_drone_secours', 'Drone de secours', "Un drone qui ressoude la coque en vol. Il lui faut de la ferraille en soute.", 'DRONES', m(["2aA", "a1w", "a~w", "a1w", "2aa"]), m(["122", "201", "202", "201", "122"]), valeur=1.0, masse=4.0, prix=420, drone="secours")
vaisseau('a_spectre', 'Spectre', '1_chasseur', 26, 34, [
    ('31_poste_fleche@4_cerbere', 9, 2), ('33_fuselage_court@4_cerbere', 9, 15), ('27_camouflage@5_nebula', 10, 16), ('50_chambre_s@5_nebula', 10, 22), ('54_tuyere_conique@2_voltane', 10, 27),
    ('43_canard@4_cerbere', 2, 17, 2), ('03_canon_leger@4_cerbere', 5, 18, 2)])
vaisseau('b_ruche', 'Ruche', '2_polyvalent', 40, 56, [
    ('30_poste_bulle@5_nebula', 16, 4), ('35_carrefour@1_ferrand', 15, 13), ('34_fuselage_long@1_ferrand', 15, 22), ('41_aile_delta@4_cerbere', 4, 24, 2), ('51_chambre_m@1_ferrand', 16, 35), ('58_tuyere_large@1_ferrand', 14, 42),
    ('03_canon_leger@4_cerbere', 8, 29, 2), ('2a_drone_secours', 17, 15), ('28_drones_combat@4_cerbere', 16, 23), ('29_drones_mineurs@5_nebula', 16, 29)])
# ------------------------------------------------------------------ pièces du vaisseau colossal
def grille(w, h, f):
    """f(x, y) -> (lettre, hauteur). Renvoie le dessin et les hauteurs."""
    l = [[f(x, y) for x in range(w)] for y in range(h)]
    return ["".join(c[0] for c in r) for r in l], ["".join(str(c[1]) for c in r) for r in l]

def _socle(w, h, bandes="r"):
    def f(x, y):
        a, b = abs(x - (w - 1) / 2), abs(y - (h - 1) / 2)
        if a + b > (w + h) / 2 - 3.5: return (".", 0)
        d = max(a / (w / 2), b / (h / 2))
        if x == w // 2 and y == h // 2: return ("T", 4)
        if d > .84: return ("2" if (x + y) % 4 else bandes, 2)
        return ("3" if d > .6 else "4", 3 if d > .6 else 4)
    return grille(w, h, f)

def _colosse_moteur(x, y):
    a = abs(x - 7.5)
    if y == 13: return ("#", 4)
    if y < 3 and a > 4.6 + y: return (".", 0)
    if a < 1.6 and 3 < y < 10: return ("*" if y % 3 else "2", 5)
    if y in (4, 8, 11): return ("2", 5 if a < 6 else 3)
    if a > 6.4: return ("o" if y % 5 == 1 else "3", 3)
    return ("5" if a > 3.5 else "4", 5 if a > 2.5 else 4)

def _forteresse(x, y):
    r = ((x - 4.5) ** 2 + (y - 4.5) ** 2) ** .5
    if r > 5.2: return (".", 0)
    return ("*", 6) if r < 1.6 else (("c", 5) if r < 2.6 else (("5", 4) if r < 3.8 else ("2" if (x + y) % 3 else "*", 2)))

def _citadelle(x, y):
    a = abs(x - 7.5)
    if a > 5.5 and (y < 3 or y > 15): return (".", 0)
    if a < 2.6 and 4 <= y <= 9: return ("@" if y == 4 else ("*" if y == 5 else ("2" if a < 1 and y == 8 else "6")), 9)
    if a < 4.6 and 3 <= y <= 12: return ("+" if y == 3 and a % 2 < 1 else "5", 7)
    if a < 5.6 and 2 <= y <= 15: return ("*" if (y % 3 == 0 and a > 4.6) else "4", 5)
    if a < .6 and y > 15: return ("!", 6)
    return ("3" if (x + y) % 5 else "2", 3)

d, h = _socle(14, 14); arme_piece('1a_tourelle_titan', 'Tourelle Titan', "Trois canons géants. Une salve efface une frégate. Réservée aux très grands vaisseaux.", 'canon_titan', d, h, masse=52.0, prix=2600)
d, h = _socle(12, 18, "+"); arme_piece('1b_lance_solaire', 'Lance solaire', "Un rayon qui traverse tout sur son passage. Lente à pointer, longue à recharger.", 'lance_solaire', d, h, masse=78.0, prix=4200)
d, h = grille(16, 14, _colosse_moteur); piece('1d_moteur_colosse', 'Colosse', "Le plus gros propulseur du système. Il pousse une montagne, doucement.", 'MOTEUR', d, h, valeur=2700.0, masse=92.0, prix=2400)
d, h = grille(10, 10, _forteresse); piece('1e_bouclier_forteresse', 'Forteresse', "Bouclier de très grand vaisseau.", 'BOUCLIER', d, h, valeur=520.0, masse=38.0, prix=2200)
d, h = grille(16, 18, _citadelle); piece('1f_citadelle', 'Citadelle', "Le château du vaisseau : passerelle, quartiers et serres. Beaucoup d'air.", 'OXYGENE', d, h, valeur=260.0, masse=34.0, prix=1500, solidite=300.0)
print("Marques et pièces écrites")
