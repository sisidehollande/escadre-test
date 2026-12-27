## Limite de la zone de jeu, au sol comme dans l'espace. Dehors, un compte à rebours commence : il faut revenir avant la fin.
## Durée : « delai_limite » dans donnees/pilotage.tres.
class_name Limite
extends RefCounted

var dehors := false
var reste := 0.0
## Le côté où revenir.
var vers := Vector3.ZERO

## À appeler à chaque image. « zone » : demi-taille sur chaque axe (INF = pas de limite). Rend vrai quand le temps est écoulé.
func suivre(p: Vector3, zone: Vector3, delta: float) -> bool:
	var trop := Vector3.ZERO
	for k in 3:
		if absf(p[k]) > zone[k]:
			trop[k] = signf(p[k])
	if trop == Vector3.ZERO:
		arreter()
		return false
	if not dehors:
		dehors = true
		reste = CameraTactique.pilotage().delai_limite
		Sons.jouer("alerte", 0.7)
	vers = -trop.normalized()
	var avant := ceili(reste)
	reste = maxf(reste - delta, 0.0)
	if ceili(reste) != avant and reste > 0.0:
		Sons.jouer("alerte_missile", 0.45 if reste > 5.0 else 0.8)
	return reste <= 0.0

func arreter() -> void:
	dehors = false
	reste = 0.0

func dessiner(d: Control, cam: Camera3D, temps: float) -> void:
	if not dehors:
		return
	var rouge := Jeu.ENNEMI if fmod(temps, 0.5) < 0.36 else Color("ffa088")
	var c := Vector2(roundf(d.size.x * 0.5), 62.0)
	var v := cam.global_basis.inverse() * vers
	var texte := "REVIENS DANS LA ZONE"
	if absf(vers.y) > 0.9:
		texte = "TROP HAUT, REDESCENDS" if vers.y < 0.0 else "TROP BAS, REMONTE"
	var l := Jeu.police_texte.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
	d.draw_rect(Rect2(c + Vector2(-roundf(l * 0.5) - 8, -14), Vector2(l + 16, 46)), Color(Jeu.FOND, 0.85))
	d.draw_rect(Rect2(c + Vector2(-roundf(l * 0.5) - 7.5, -13.5), Vector2(l + 15, 45)), rouge, false, 1.0)
	d.draw_string(Jeu.police_texte, c + Vector2(-roundf(l * 0.5), -3), texte, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, rouge)
	var s := str(ceili(reste))
	var w := Jeu.police_texte.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
	d.draw_string(Jeu.police_texte, c + Vector2(-roundf(w * 0.5) - 14, 23), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color.WHITE)
	# la flèche : vers le haut = droit devant
	var dir := Vector2(v.x, v.z)
	if absf(vers.y) > 0.9: # trop haut ou trop bas
		dir = Vector2(0, -signf(vers.y))
	dir = dir.normalized() if dir.length() > 0.05 else Vector2.UP
	var o := c + Vector2(20, 14)
	var cote := dir.orthogonal()
	d.draw_colored_polygon(PackedVector2Array([o + dir * 11.0, o - dir * 3.0 + cote * 8.0, o - dir * 3.0 - cote * 8.0]), rouge)
	d.draw_line(o - dir * 3.0, o - dir * 10.0, rouge, 4.0)
