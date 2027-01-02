# Escadre : prototype

Les mondes sont devenus toxiques et leurs bases presque toutes vides. Ce qui reste de l'humanité vit dans des habitats, en orbite autour de l'étoile.

Aventure spatiale en voxels façon 8 bits : monte ton vaisseau pièce par pièce, explore, mine, vends ta récolte, survis.
Le climat de Frimaire s'inspire librement du roman *Helstrid* de Christian Léourier (Le Bélial', 2019). Le reste de l'univers est original.
Fait avec **Godot 4.8** (gratuit : https://godotengine.org/download).

## Lancer le jeu

1. Ouvre Godot, clique sur **Importer** et choisis le fichier `project.godot` de ce dossier.
2. Appuie sur **F5**.

Sous Windows, tu peux aussi lancer directement `Escadre.exe`, sans Godot et sans rien installer. Il s'ouvre en plein écran : **F11** passe en fenêtre, et le jeu retient ton choix. Il lui faut Windows 10 ou 11 en 64 bits. Si le jeu a un souci, envoie le fichier `%APPDATA%\Godot\app_userdata\Escadre\logs\godot.log`. Il n'est pas signé : si Windows affiche un avertissement bleu, clique sur **Informations complémentaires**, puis **Exécuter quand même**.

## Aventure

Tu commences à Port Brumaire avec la Luciole, un petit vaisseau, et 120 crédits. La partie se sauvegarde à chaque escale.

**Pour bien démarrer**
1. Décolle, approche un astéroïde et tiens le clic gauche sur sa **faille brillante** : elle donne trois fois plus de minerai et chauffe moins la foreuse.
2. Les blocs arrachés dérivent. Reste près d'eux, doucement : le bras du vaisseau les attrape et les range en soute.
3. Reviens au port (**F**) et vends. La glace se vend trois fois plus cher à Halte Nivôse.
4. Ouvre l'atelier (**Concevoir le vaisseau**) : une pièce s'achète en la posant, et se revend au même prix. Les pièces livrées avec une coque neuve se revendent à 30 %.

| Commande | Effet |
|---|---|
| Souris | viser |
| Clic droit maintenu, ou Z | pousser vers le viseur, y compris vers le haut ou le bas. Gaz lâchés, l'élan reste |
| S | freiner |
| J, ou S deux fois | arrêt d'urgence |
| Q / D | glisser de côté |
| I | état complet du vaisseau : pièces, armes, munitions, soute |
| Espace / Ctrl | monter / descendre à la verticale, même à l'arrêt |
| C maintenu | regarder autour du vaisseau : le cap et le viseur ne bougent pas |
| Clic gauche maintenu | utiliser la machine choisie |
| Chiffres, ou molette | choisir une arme ou un outil |
| E | turbo |
| R | recycler glace, propergol ou air comprimé |
| F / G | accoster à un habitat / descendre sur une planète (ou fonce dessus) |
| P | payer les bandits (la moitié de ta soute) |
| L / K | lancer ou rappeler un vaisseau du pont / choisir lequel. Tu gardes les commandes du géant |
| Clic molette ou Maj, maintenu | roue d'ordres : pousse la souris vers un ordre, relâche. La molette choisit à qui, clic droit annule |
| Tab, ou V et clic | changer de vaisseau : Tab passe au suivant, V montre tout le monde, clic choisit, V reprend les commandes |
| H | éteindre un feu, réparer les pièces cassées |
| X / T | mode furtif / lancer ou rappeler les drones, si ton vaisseau a la pièce |
| V / Échap | vue d'ensemble / menu |
| A / W | leurres contre la chaleur / paillettes contre les radars |

**Changer les touches :** menu principal ou Échap, puis **Options**, onglet **Touches**. Clique une case et appuie sur la touche voulue, bouton de souris compris. Chaque action peut avoir deux touches. Si la touche servait déjà, les deux actions échangent. Les textes du jeu suivent tes choix, gardés d'une partie à l'autre.

**Partie libre** (menu) : tous les vaisseaux, toutes les pièces et 250 000 crédits, sur une sauvegarde à part. C'est l'endroit pour essayer le Colosse.

**Viser**
- Les tirs partent là où pointe la croix. Un cadre rouge entoure l'ennemi pris pour cible. Un cadre gris veut dire qu'il est trop loin.
- Un rond relié à la cible montre où viser pour que l'obus et elle arrivent ensemble. **Options, Combat, Visée assistée** : les canons tirent alors tout seuls devant la cible.
- Couleur de la croix : **vert**, l'obus percera le blindage ; **orange**, peut-être ; **rouge**, non. Voir « Obus et blindages ».
- Les petits cercles de couleur montrent où regarde chaque arme : une grosse tourelle met du temps à rejoindre la croix, et ne tire qu'une fois alignée.
- Le petit cercle bleu montre où pointe le nez du vaisseau.

**Les planètes** sont de vrais mondes, de tailles différentes : Ventôse est la plus petite, Frimaire la plus grande. On en fait le tour, et si tu continues vers le sol tu entres dans l'atmosphère et tu descends. Un vaisseau trop gros pour se poser glisse autour, sans dégât.
**Croisière :** file tout droit, loin de tout, et le vaisseau va 3,4 fois plus vite. Gaz ouverts, il ralentit de lui-même à l'approche d'une planète, d'un habitat, d'un rocher ou d'un ennemi. Gaz coupés, c'est à toi de freiner.

### Voler : une seule physique partout

Tout ce qui bouge suit les mêmes règles, dans l'espace comme sur les mondes. Les chiffres sont dans `donnees/physique.tres`.

**Dans l'espace, rien ne freine**
- Gaz lâchés, le vaisseau garde sa vitesse et ne brûle plus de carburant. Son nez tourne librement : tu peux fuir en tirant derrière toi.
- Le rond vert montre où l'élan t'emporte, quand ce n'est pas là où tu regardes. La croix orange montre l'opposé.
- **S** freine aux petits propulseurs avant : trois fois moins fort que le moteur.
- **J** arrête d'urgence. Avec des **rétrofusées**, le vaisseau pile. Sans elles, il se retourne et freine au moteur principal : c'est plus long, prévois la place.
- Les vaisseaux à qui tu donnes un ordre lointain font pareil : poussée, retournement à mi-chemin, freinage.
- Moteur coupé, les planètes t'attirent. À la bonne vitesse, tu restes en orbite.

**Les rétrofusées** équipent la Guêpe, le Cyclone, la Luciole, le Faucon, la Harpie, le Requin, le Lynx, la Fouine, la Sagaie, l'Estafette, la Murène, l'Enclume et le Sextant. Elles se vendent en deux tailles, se montent au garage, et se remplissent en 14 secondes. Sur un monde, l'air les étouffe : elles freinent trois fois moins.

**La masse compte :** une soute pleine alourdit le vaisseau, qui pousse, tourne et freine moins bien. Les obus gardent l'élan du tireur, et les gros canons repoussent les petits vaisseaux.

**Les g :** au-delà de 6 g, la vue se voile. Un arrêt brutal ou un long turbo suffisent.

**Sur un monde,** l'air freine et le poids tire. Lâcher les gaz ralentit tout de suite, piquer accélère. L'air épais de Thermidor bride la vitesse, l'air mince de Ventôse la libère. La pesanteur change les sauts, les chutes et les tirs en cloche.

**Trop dur ?** Options, Touches, Piloter : « Freiner tout seul sans les gaz ».

**Les alertes** disent quelle touche presser : leurres ou paillettes contre un missile, arrêt d'urgence devant un astéroïde, réparation pour un feu, monter près du sol. Un missile brûle son moteur les deux premiers tiers de son vol ; ensuite, il ne vire presque plus.

**Limite de la zone :** quand tu en sors, au sol ou dans l'espace, tu as 15 secondes pour revenir. La flèche montre le chemin. Ensuite, ton vaisseau est détruit dans l'espace, une machine au sol est perdue, et un vaisseau en vol au-dessus d'une planète est ramené en orbite.

**Retrouver ses bases :** une balise lumineuse et une petite maison marquent chaque planète où tu as bâti, sur la carte aussi. Au sol, la balise se voit de loin et tu arrives au-dessus de ta base.
**S'amarrer avec un petit vaisseau :** le grand reste au large, et tu repars avec le petit.

**Récolter**
- Rien n'est aspiré. Les blocs tournent, rebondissent sur la roche et sur ta coque, et se perdent si tu les laisses filer.
- **Bras articulé :** tous les vaisseaux en ont un, les grands jusqu'à quatre. Il prend un bloc à la fois, à moins de 75 unités de la coque, et seulement si tu ne vas pas trop vite.
- **Grappin :** un harpon à câble. Clic pour le lancer sur un bloc ou une épave, clic maintenu pour enrouler. Changer de poste décroche. Une épave pèse lourd : un petit vaisseau est tiré vers elle.
- **Épave :** approche-toi, ou treuille-la. Le bras la découpe et ses morceaux se dispersent.
- **Au sol :** les blocs tombent et roulent. Le mécha les ramasse, les met dans sa hotte et les vide dans la benne que ton vaisseau descend au bout d'un câble. Un mécha détruit répand son chargement.

**Survivre**
- Le **support de vie** fabrique l'air du bord : tant qu'il marche, tu n'as rien à surveiller. Critique ou détruit, l'équipage vit sur la réserve, qui baisse. Répare-le avant la fin (**H**).
- Le carburant baisse quand tu accélères. À sec, il reste des moteurs auxiliaires très lents.
- **Éruption solaire :** passe derrière une planète ou un astéroïde, ou cache-toi dans une nébuleuse ou près d'un habitat.
- **Orage ionique :** plus de bouclier, plus de carte, et les canons ne suivent plus ton viseur.
- **Bandits :** paie, fuis au turbo ou combats. Plus ta soute vaut cher, plus ils sont nombreux.
- Vaisseau détruit : tu repars du port sans la cargaison et avec 20 % de crédits en moins.

### Jouer à plusieurs

Un joueur héberge, jusqu'à sept autres le rejoignent. Tout le monde doit avoir la même version du jeu.

**Héberger :** menu **Jouer à plusieurs**, choisis ton nom et ton équipe, puis **Héberger**. *Aventure* : chacun commence petit. *Partie libre* : tous les vaisseaux tout de suite. Les autres modes sont juste en dessous. L'adresse à donner s'affiche dans le hangar, bouton **Joueurs en ligne**, et dans le menu Échap. La première fois, Windows demande si le jeu peut utiliser le réseau : accepte.

**Les modes en équipe**

| Mode | Règle |
|---|---|
| Duel, 2 contre 2, 3 contre 3, 4 contre 4 | deux manches gagnantes, quatre minutes au plus par manche. Un vaisseau détruit attend la manche suivante. Au bout du temps, l'équipe la moins abîmée gagne |
| Coop : survie | de 1 à 4 pilotes contre dix vagues, puis un Léviathan. Tout est réparé et rechargé entre deux vagues, et un allié tombé revient. Ses ennemis passent à ceux qui restent |

- L'hôte choisit le mode et la **taille des vaisseaux** : légers, moyens, lourds ou toutes tailles.
- Au **salon**, chacun choisit et prépare son vaisseau, change d'équipe s'il reste une place, puis clique **Prêt**. Équipes complètes : le départ est automatique. Sinon, l'hôte clique **Lancer**.
- On peut arriver en cours de route : tu entres à la manche ou à la vague suivante.
- Éliminé, tu suis un allié : la souris tourne autour de lui, **Tab** passe au suivant.
- Un seul vaisseau par pilote dans les modes en équipe. La rencontre ne change rien à ta soute ni à tes vaisseaux.
- Réglages : une fiche par mode dans `donnees/modes/`, l'arène dans `donnees/secteurs/arene_01.tres`.

**Ping aux alliés : touche N**, ou le bouton du côté de la souris
- Appui court : « Attaquez Colin » si tu vises un ennemi, sinon « Par ici ».
- Maintenu : une roue propose Attaquez, Danger, Par ici, J'arrive, À l'aide et Repli.
- Les alliés voient le repère dans l'espace et sur la carte, avec ton nom et la distance. Il suit le vaisseau montré. Les adversaires ne voient rien.
- Il marche aussi dans l'aventure à plusieurs, entre joueurs de la même équipe.

**Rejoindre**
- **Dans la même maison :** la partie apparaît toute seule dans la liste.
- **Par internet :** tape l'adresse que l'hôte te donne.

**Si personne n'arrive à te rejoindre par internet**
1. Vérifiez que vous avez la même version : elle s'affiche à côté de **Ton nom**, dans **Jouer à plusieurs**.
2. Le jeu demande à ta box d'ouvrir le port. Si elle refuse, ouvre toi-même le port **UDP 24567** vers ton ordinateur, dans les réglages de la box.
3. Certaines connexions (4G, et des box qui partagent leur adresse) ne le permettent pas. Installez alors tous un réseau privé gratuit comme Tailscale ou Radmin VPN, et donne l'adresse qu'il t'attribue.

**Sur une planète, ensemble**
- Posez-vous sur la même planète : vous voyez le vaisseau, les machines, les bâtiments, les drones et les tirs des autres. Leur nom s'affiche au-dessus de ce qu'ils pilotent, et une flèche montre où ils sont quand ils sont hors de vue.
- Les ennemis, les bêtes, le minerai, les coffres, les rochers cassés et la météo sont les mêmes pour tous. La prime va à celui qui abat, un camp rasé paie tout le monde.
- Les ennemis vivent chez le premier arrivé. S'il repart, le suivant prend la relève sans que rien ne disparaisse.
- Sans équipe commune, vos tirs vous blessent, sauf près d'une base habitée. Choisissez la même équipe pour explorer tranquilles.
- **À chacun son terrain :** chaque joueur se pose et bâtit sur son propre terrain, loin des autres, avec autant de minerai autour. Une balise et une flèche montrent la base des autres : verte pour un allié, rouge pour un adversaire. Des pistes relient les terrains, même pour les chars.
- Chacun garde sa base et son argent. L'abri et le vaisseau d'un autre joueur protègent aussi tes machines.

**Discuter :** **Entrée** ouvre la ligne, **Entrée** envoie, **Échap** ferme. **Tab** passe de tous à ton équipe. Ça marche partout : au port, dans l'espace et au sol. Ton vaisseau continue pendant que tu écris.

**Échanger et vendre : touche F2**
1. Choisis un joueur et propose. Il accepte avec F2.
2. Chacun ajoute ce qu'il donne : matières de la soute, pièces libres, machines à bord et crédits. Pour vendre, l'un met la marchandise et l'autre les crédits. La valeur habituelle de chaque offre s'affiche.
3. Quand les deux acceptent, l'échange se fait d'un coup. Si une offre change, l'accord de l'autre tombe.

- Il faut être au même endroit : tous les deux au port, sur la même planète, ou à moins de 1500 dans l'espace.
- Ce qui est monté sur un vaisseau ou posé au sol ne s'échange pas. Ta soute doit pouvoir tout recevoir.
- Si l'un des deux quitte la partie en plein échange, chacun garde ses affaires.

**Les règles**
- À moins de 900 unités d'un habitat, personne ne peut blesser un autre joueur. Partout ailleurs, si.
- Même équipe : pas de tir ami, et on se voit sur la carte. Les coups abîment les pièces des vaisseaux, comme face aux bandits.
- **Vaisseau détruit :** tu le gardes, réparé, avec tes crédits. Mais 80 % de ta soute part à la dérive, et le premier qui ramasse un bloc l'emporte.
- Un vaisseau camouflé disparaît aussi pour les autres joueurs.
- Tes tourelles automatiques ne visent un joueur que s'il s'est battu avec toi.
- Les bases se détruisent aussi entre joueurs, sauf entre alliés. Une balle perdue d'une tourelle ne compte pas : il faut tirer soi-même.
- Échap n'arrête pas le jeu : ton vaisseau reste sur place, et il peut être attaqué.

**Ce qui est commun :** la carte, les astéroïdes et leur minerai, les épaves, la météo, le marchand, les bandits qui t'attaquent (un ami peut les abattre, et il touche la prime). **Ce qui est à toi :** vaisseaux, crédits, contrats et bases, dans une sauvegarde à part de tes parties en solo.

**Pas encore à plusieurs :** le nid vorash, qui n'existe qu'en solo.

Si l'hôte quitte, chacun continue seul là où il est.

### Habitats, contrats et marchand

Il n'y a plus de villes habitées au sol : on vend, on achète et on travaille dans l'espace.

| Lieu | Particularité |
|---|---|
| Port Brumaire | ton port d'attache, avec un atelier |
| Halte Nivôse | manque d'eau : glace, air et biomasse s'y vendent cher |
| Relais Messidor | or, cristal, composants et reliques |
| Arche Vendémiaire | serres et atelier, achète la biomasse au meilleur prix |
| La Caravane | marchand itinérant, repère orange sur la carte : pièces de marque à -30 % |

**Contrats** : livrer une matière, raser un camp, chasser, fouiller des bases abandonnées, abattre des bandits, transporter des passagers (ils prennent de la place en soute). Quatre à la fois. Chaque contrat rempli augmente ta **réputation** dans l'habitat : meilleures primes et meilleurs prix de vente.

### Concevoir son vaisseau

L'atelier a deux modes, et **Tab** passe de l'un à l'autre. On peut tout mélanger.

**Pièces.** Choisis une pièce à droite et pose-la : elle s'aimante au vaisseau.

| Commande | Effet |
|---|---|
| Clic gauche | poser, ou reprendre une pièce posée |
| Clic droit | lâcher la pièce tenue, ou enlever une pièce |
| R | retourner la pièce |
| Miroir | poser, reprendre et enlever des deux côtés à la fois |
| Exemple suivant | charger un vaisseau tout monté |

- Les postes, fuselages, ailes et pylônes portent d'autres pièces.
- Le disque jaune est le centre de masse, la flèche bleue la poussée. S'ils ne sont pas alignés, le vaisseau tourne moins bien.

**Monter un moteur.** Les moteurs complets se posent tels quels. Un moteur monté est plus performant :

| Pièce | Où | Effet |
|---|---|---|
| Chambre (S, M, XL) | au cœur | donne la poussée |
| Tuyère | derrière la chambre, avec du vide après | conique, longue (sobre), vectorielle (manœuvre), aérospike (puissance), large |
| Turbopompe | collée à la chambre, deux au plus | +25 % de poussée, plus de chaleur et de consommation |
| Réservoir | collé à la chambre | 15 % de carburant économisé |
| Radiateur | n'importe où | évacue la chaleur |

Si la chaleur dépasse ce que le vaisseau évacue, la poussée est bridée.

**Les marques.** La même pièce change de chiffres et de couleurs selon son fabricant.

| Marque | Caractère |
|---|---|
| Arsenal | pièces d'origine |
| Ferrand | très solide, pas cher, lourd |
| Voltane | puissant, cher, chauffe |
| Plume | ultraléger et sobre, fragile |
| Cerbère | armes, blindages, boucliers |
| Nébula | boucliers, oxygène, réacteurs froids |
| Rafistole | moitié prix, un peu moins bien |

**Pixels.** Tu dessines ou repeins la coque vue de dessus. L'épaisseur se calcule seule, et **Bomber** ou **Creuser** la retouchent. Plus de pixels = plus solide mais plus lourd.
- **Image PNG...** reprend un dessin fait dans un autre logiciel, comme Aseprite.

| Gabarit | Prix | Grille | Particularité |
|---|---|---|---|
| Chasseur | 450 | 26 x 34 | rapide et nerveux |
| Polyvalent | 500 | 40 x 56 | un peu de tout |
| Bombardier | 1100 | 48 x 46 | moitié plus de dégâts |
| Cargo | 1300 | 44 x 56 | moitié plus de soute |
| Vaisseau amiral | 6000 | 60 x 92, agrandi | transporte des vaisseaux, ne se pose pas sans astroport |
| Colosse | 24 000 | 96 x 140, agrandi | le plus grand et le mieux armé, très lent, ne quitte jamais l'espace |

**Les dix navires de la version 16**, à acheter au même endroit, ou déjà là en partie libre :

| Navire | Type | Prix | Ce qui le distingue |
|---|---|---|---|
| Harpie | Intercepteur | 950 | le plus rapide de tous, sans bouclier, peu de carburant |
| Requin | Chasseur lourd | 2100 | bouclier, torpilles, drone de secours |
| Vagabond | Contrebandier | 2600 | grande soute, et rapide pour un cargo |
| Crabe | Navette d'assaut | 3400 | débarque quatre méchas et un speeder, très solide |
| Estafette | Corvette | 4200 | six moteurs, six canons, scanner |
| Murène | Raider | 4600 | deux camouflages, torpilles et plasma, aucun bouclier |
| Sextant | Explorateur | 4800 | réserves et scanner doublés, fort bouclier, drones mineurs |
| Raie | Bombardier d'altitude | 6200 | quatre soutes à bombes, deux râteliers de bombes planantes, deux lasers et deux canons rapides |
| Enclume | Escorteur | 5600 | sept armes, blindage partout, presque pas de soute |
| Albatros | Porte-vaisseaux | 15 000 | douze places de pont, ne se pose pas sans astroport |
| Moucheron | Chasseur de bord | 420 | minuscule, une place de pont |
| Lynx | Intercepteur de bord | 1100 | deux missiles infrarouges |
| Cogneur | Bombardier de bord | 1900 | torpilles, lent et solide, deux places de pont |
| Fouine | Éclaireur de bord | 1500 | camouflé, voit loin |
| Taupin | Ouvrier de bord | 1600 | foreuse, grappin et grande soute, deux places de pont |
| Bastion | Cuirassé | 19 000 | vingt-neuf armes dont trois tourelles géantes, ne quitte jamais l'espace |

La **Sagaie** (vedette lance-missiles, 6400 crédits) porte les cinq sortes de missiles, seize salves de chaque leurre et deux lasers de défense.

Les raids ont eux aussi deux nouveaux navires : l'**Écorcheur**, rapide, et le **Casseur**, blindé, qui ne vient que dans les plus gros raids.

**Le Colosse** mesure plus de deux fois l'amiral. Il porte 40 tourelles (canons titan, lance solaire, batteries lourdes, torpilles, lasers de défense), huit places de pont et huit drones. Il broie les petits astéroïdes sur son passage.
**Roue d'ordres**, pendant que tu pilotes. Hors multijoueur, le temps ralentit quand elle est ouverte.

| Ordre | Dans l'espace | Au sol |
|---|---|---|
| Attaquer | l'ennemi que tu vises, sinon le plus proche | pareil |
| Attaque libre | ils cherchent l'ennemi autour de toi et reviennent | pareil |
| M'escorter, me suivre | formation autour de toi | pareil |
| Tenir ici | ils gardent le point que tu vises | pareil |
| Miner | l'astéroïde visé, avec livraison au géant (foreuse obligatoire) | le minerai visé (méchas) |
| Patrouiller / Explorer | ils tournent autour du point et attaquent ce qui approche | sonde les environs (sonar obligatoire) |
| Rentrer / Au vaisseau | retour au pont | recharger et attendre |
| Tout lancer / Appeler le vaisseau | toute l'escadre décolle | il vient au-dessus de toi |

**Escadre de bord :** chaque géant est livré avec ses propres petits vaisseaux, en plus des tiens. L'amiral : deux Moucherons et une Fouine. Le Colosse : deux Moucherons, un Lynx, un Cogneur. L'Albatros : deux Moucherons, deux Lynx, une Fouine, un Cogneur, un Taupin. Un vaisseau lancé t'escorte. Sur la vue d'ensemble, un clic droit l'envoie où tu veux.
**L'amiral** a quatre places de pont : un chasseur en prend une, un polyvalent ou un bombardier deux. Un pont d'envol de plus = deux places de plus.
Les vaisseaux lancés que tu ne pilotes pas t'escortent. L'air, le carburant et la soute sont communs.
Pour descendre : lance un petit vaisseau, ou finance l'astroport de la planète (1500 crédits).

### Les bases des colons et la faune

Les colons ont laissé des bases derrière eux. De loin, elles s'affichent comme un **signal inconnu**.

| Base | Où | Ce qui t'attend |
|---|---|---|
| Abandonnée | Forage 7 et Relais du Col (Frimaire), Serre Valverte et Pépinière 4 (Floréal), Ocrebourg et Tour Sèche (Ventôse) | des cachettes à fouiller, parfois une tanière |
| Tenue par des parias | Fosse Blanche (Frimaire), Les Racines et Quai Mort (Floréal), Puits 31 (Ventôse) | ils tirent. Chasse-les et la base est à toi, avec son butin |
| Encore habitée | Station Givre (Frimaire), Dispensaire 12 (Floréal), Halte Simoun (Ventôse) | recharge, réparations, commerce et carte de la planète (**F**) |

- Les bases sont loin les unes des autres : prends un speeder ou ton vaisseau.
- Thermidor n'a aucune base : trop chaud.
- **Cachettes** : approche et ralentis, la fouille se fait seule.
- **Faune** : une seule meute chasse à la fois, trois bêtes au plus, puis tu as 40 secondes de répit. Elles laissent de la biomasse.
- **Air toxique**, de 1 à 3 : l'énergie des speeders et l'oxygène des méchas baissent plus vite. Le plein se refait près du vaisseau, d'un abri ou d'une base habitée.

### Armement au clavier

Les chiffres (rangée du haut ou pavé numérique) choisissent l'arme, sur tous les véhicules. La molette marche aussi.

| Véhicule | Chiffres |
|---|---|
| Speeder, mécha | 1 à 3 : ses armes, puis foreuse et capacité |
| Vaisseau dans l'espace | 1 : toutes les armes, puis chaque type d'arme, la foreuse et le grappin |
| Vaisseau au-dessus du sol (V) | chaque type d'arme |

- Chaque machine arrive déjà armée : deux armes de série pour le Cabri et les speeders, trois pour le Bélier et le Golem. Un mécha les porte toutes, bien visibles, sur ses épaules et à son bras.
- Il reste une place par machine : une arme achetée s'y monte toute seule. Tu changes tout dans l'Armurerie.
- Dans l'espace, les armes que tu ne tiens pas en main tirent toutes seules.

### Chocs

Plus tu vas vite, plus ça fait mal. Doucement, tu rebondis sans dégât.

- **Vaisseau contre le sol :** tout dépend de la vitesse, de l'angle et de la façon de toucher. Se poser doucement ne casse rien, racler le sol arrache des morceaux, piquer dedans détruit le vaisseau. « REMONTE » s'affiche quand un choc grave approche.
- **Vent :** en l'air, il te fait dériver, tourne ton nez et te secoue. Les petits vaisseaux y sont plus sensibles, un canyon abrite. La flèche des instruments montre où il pousse.
- **Au sol :** parois, rochers, bâtiments, machines et ennemis. Un speeder lancé percute les bandits et les bêtes, mais il y laisse de la coque. Frotter une pente coûte moins que taper un mur.
- **Dans l'espace :** astéroïdes, épaves, habitats et vaisseaux. Le bouclier encaisse d'abord. Le plus lourd s'en sort mieux.
- **Ton vaisseau ne meurt jamais d'un choc.** Le côté qui tape perd des pièces (voir juste après), et la coque garde toujours au moins 8 %. Un speeder ou un mécha peut encore y rester s'il est déjà abîmé.
- Tes bâtiments s'abîment aussi si tu fonces dedans.

### Pièces vitales et pannes

Chaque vaisseau, ennemis compris, porte des pièces vitales à leur vraie place dans la coque. Un tir traverse et abîme ce qu'il rencontre, un choc casse le côté touché. Le blindage arrête les tirs avant le reste.

| Pièce cassée | Ce qui se passe |
|---|---|
| Moteur | moins de poussée ; un seul côté mort fait dévier |
| Poste de pilotage, commandes de vol | il tourne mal |
| Optique | image brouillée, plus d'aide à la visée |
| Radar | plus de carte ni de repères |
| Réacteur | plus de bouclier, canons plus lents |
| Réservoir, réserve d'air | ça fuit, et le réservoir peut brûler |
| Soute à munitions | elle explose et souffle ce qui l'entoure |
| Canon, foreuse, grappin | il ne marche plus |
| Soute | une partie du chargement part à la dérive |
| Pont, baies | rien ne peut plus en sortir |

- **Le schéma en bas à droite** montre ton vaisseau vu de dessus : jaune fragile, orange critique, rouge hors service. Les blessures se voient aussi sur la coque.
- **H** lance la réparation, une pièce après l'autre, presque à l'arrêt. Un feu s'éteint même en vol. Sans ferraille, la pièce remarche à moitié ; avec une ferraille, presque à neuf. Un habitat répare tout.
- **Au sol :** sans moteur, le vaisseau descend tout seul et se pose. Il ne remonte en orbite qu'une fois les moteurs réparés.
- **Viser une pièce :** tire dans les moteurs d'un bandit pour le ralentir, dans ses canons pour le désarmer. Ses pièces mortes s'affichent à côté du cadre rouge.
- **Au hangar,** « Voir l'armature » montre l'intérieur : place les pièces fragiles au milieu et le blindage devant.

### Missiles et leurres

| Missile | Ce qu'il suit | Pour tirer | Comment s'en défaire |
|---|---|---|---|
| Chaleur | les moteurs | verrouiller 1 s, plus vite de dos ou en turbo | leurres (**A**), et couper les gaz |
| Infrarouge | l'image de la coque | verrouiller 1,7 s | se cacher derrière un astéroïde, ou le camouflage |
| Radar | son propre radar, très loin | verrouiller 1,8 s, puis il se débrouille | paillettes (**W**), de flanc |
| Lourd | le radar du tireur | verrouiller 2,4 s et garder la cible dans le viseur jusqu'à l'impact | paillettes (**W**), ou semer le tireur |
| Filoguidé | ton viseur | rien à verrouiller, tu le conduis | esquiver |

- **Verrouiller :** choisis le missile avec son chiffre, garde la cible dans le cercle. Le losange vert « Verrouillé » dit que tu peux tirer. Au volant, un missile ne part jamais tout seul.
- **Alerte :** « MISSILE EN APPROCHE » s'affiche au-dessus du viseur, avec son type, son côté, le temps avant l'impact et la touche qui le trompe. Il clignote aussi sur la carte. Si ton radar est détruit, plus rien ne te prévient. Les flèches rouges montrent d'où il vient, vu de dessus. « Radar ennemi » prévient avant même le tir.
- **Leurres :** chaque vaisseau emporte six salves de chaque sorte. Elles ne se refont pas en vol : on les recharge au port. Les pièces **Lance-leurres** et **Lance-paillettes** en ajoutent six.
- **Virer sec** sème un missile : au-delà d'un certain angle, il ne te voit plus.
- Les **lasers de défense** abattent les missiles qui passent à leur portée.
- Les torpilles se trompent avec des paillettes, l'essaim et les roquettes avec des leurres.
- Pendant une tempête ionique, plus aucun radar n'accroche.
- Les bandits ont aussi des missiles et des leurres. Au sol, les camps éloignés ont une **batterie sol-air** qui tire sur ton vaisseau en vol.

Réglages : `donnees/missiles.tres` (chances des leurres, recharge, portée) et le groupe « Missile » de chaque fiche de `donnees/armes/`.

### Les deux factions

Les habitats et les mondes portent les noms du calendrier. Les mois froids forment un camp, les mois chauds l'autre.

| | Habitats | Mondes | Arme |
|---|---|---|---|
| **Le Givre** | Port Brumaire, Halte Nivôse | Frimaire, Ventôse | charges ioniques |
| **La Moisson** | Relais Messidor, Arche Vendémiaire | Floréal, Thermidor | grenades magnétiques |

La Caravane n'est à personne.

- **Relations** : de ennemi à héros. Un contrat rempli plaît à la faction de l'habitat, et un peu moins à l'autre. Une faction qui t'apprécie paie mieux ; fâchée, elle ne te confie plus de contrats et ses patrouilles t'attaquent.
- **S'engager** : bouton de la faction, à quai. Ses patrouilles t'aident, ses habitats paient 10 % de plus, et l'autre faction t'attaque à vue. On peut la quitter.
- **Escarmouches** : les deux factions se croisent et se battent. Sans engagement, tire sur un camp pour aider l'autre, ou appuie sur P pour changer de camp. Le vainqueur que tu as aidé te paie.
- **À plusieurs** : les deux équipes sont le Givre et la Moisson. Il n'y a pas de patrouilles.

### Couper les armes ennemies

| Arme | Effet | Durée |
|---|---|---|
| Roquettes à impulsion (ioniques) | coupent lasers, arcs et plasma, vident les boucliers | 4 s |
| Grenades magnétiques | bloquent canons et lance-missiles, affolent les missiles en vol | 5 s |

Un bouclier levé réduit la durée de moitié. Sur un grand vaisseau, seules les armes proches de l'impact se taisent. Une arme qui revient ne peut pas être coupée de nouveau pendant 3 secondes. Les méchas et les speeders ont leurs versions : l'ionique grille tourelles et drones, le magnétique bloque les armes à feu. Les bêtes s'en moquent.

### Onde de choc

Touche **B**, sur un vaisseau d'au moins 250 tonnes équipé d'un générateur d'onde. Le Colosse, le Bastion, l'Albatros, le Souverain et l'Enclume l'ont d'origine ; les autres le montent au garage, rayon Armes.

- Elle repousse tous les vaisseaux autour, alliés compris. Les légers partent le plus loin. Les missiles perdent leur cible, les obus sont balayés, les petits cailloux éclatent. Elle ne fait pas de dégâts.
- Elle a besoin du réacteur : à pleins gaz, elle ne part pas. Moteurs à l'arrêt, elle pousse deux fois plus fort qu'en marche. Remettre les gaz pendant la charge l'annule.
- Recharge : 16 s. Les géants pilotés par l'IA s'en servent quand on les serre de trop près.
- Réglages : `donnees/physique.tres`, groupe « Onde de choc ».

### Éviter les autres vaisseaux

Les vaisseaux de l'IA prévoient les croisements quelques secondes à l'avance et passent au-dessus, au-dessous ou à côté. Le plus petit s'écarte, et l'IA cède toujours le passage au joueur. En combat, ils gardent leurs distances selon la taille des deux coques. Code : `esquive` et `decoller` dans `scripts/partie.gd`.

### Gros lasers

Garde le clic enfoncé : l'arme se charge et l'anneau du viseur se remplit. Une fois pleine, elle tient un gros rayon qui suit ton viseur, puis refroidit. Lâcher le clic annule la charge ou coupe le rayon.

| Arme | Charge | Rayon | Un tir complet | Va sur |
|---|---|---|---|---|
| Laser d'assaut | 1 s | 1,2 s | 204 : un chasseur sans bouclier | tous les vaisseaux |
| Laser lourd | 2 s | 2,2 s | 924 : un vaisseau moyen | les vaisseaux moyens et grands |
| Lance solaire | 3,2 s | 3,5 s | 5250 : presque tout | Colosse, Bastion, Albatros, Sagaie |
| Laser de siège | 0,9 s | 1,6 s | 152 | méchas et speeders |

Un bouclier levé arrête le rayon net, et n'en prend qu'une petite part : plein, il tient en général un tir entier de sa catégorie. Un astéroïde l'arrête aussi. Le Casseur des bandits porte un laser : « Laser en charge » te prévient quand il te vise. Le laser de défense, lui aussi, fait deux fois moins mal aux boucliers.

### Radar, sonar et verrouillage

Le radar de chaque vaisseau balaie un secteur et montre ce qu'il trouve sur l'écran rond, à côté de la carte. Sa force dépend du vaisseau : 159 pour la Guêpe, qui ne voit que devant elle, 518 et tout autour pour le Colosse. Un gros vaisseau s'accroche de plus loin qu'un petit, et de flanc mieux que de face. Un astéroïde cache ce qui est derrière lui.

| Touche | Effet |
|---|---|
| Y | verrouille la cible visée ; un second appui la lâche |
| O | éteint le radar et écoute : on ne se fait plus entendre, mais on ne perçoit que les moteurs et les radars allumés |
| U | impulsion : montre d'un coup tout ce qui est autour, plus loin que le radar, mais trahit ta position |

Une fois la cible verrouillée, un cadre donne son nom, sa distance, sa vitesse et son état. Tire dans le rond : c'est là que l'obus la croisera. Gris et « Trop loin » : le canon ne porte pas jusque-là. Les missiles à radar s'accrochent plus vite sur une cible verrouillée. Elle se perd si elle sort du secteur, passe derrière un astéroïde ou lâche des paillettes.

Le détecteur prévient quand un ennemi te verrouille. En équipe, les alliés partagent ce que voit leur radar. Au sol, les vaisseaux gardent leur radar, plus faible, et les méchas et speeders ont un sonar.

Deux pièces à monter : la grande antenne (portée) et l'antenne d'écoute (écoute). Radar détruit, plus d'écran ni de verrouillage.

### Mode furtif et drones

Ce sont des pièces de l'atelier : seuls les vaisseaux qui les portent en profitent. L'atelier propose deux exemples, **Spectre** (chasseur furtif) et **Ruche** (porte-drones).

**Camouflage (X)**, rayon Outils
- Les ennemis te perdent de vue, sauf de très près. Des bandits qui ne te trouvent plus repartent sans être payés.
- Tirer, forer, lancer un drone ou te cogner te trahit. Le premier tir en sortant du camouflage fait 60 % de dégâts en plus.
- La réserve se vide moins vite à faible allure. Plus le vaisseau est lourd, moins elle dure.
- Il ne sert que dans l'espace.

**Drones (T)**, rayon Baies

| Drone | Travail |
|---|---|
| Combat (par deux) | défend ce que tu pilotes, ou attaque ta cible |
| Mineur (par deux) | fore, puis rapporte le minerai en soute tout seul |
| Secours | ressoude la coque, contre de la ferraille |

- T les lance ou les rappelle. Au sol, T marche aussi depuis un speeder ou un mécha : ils viennent te couvrir.
- Prends le poste **Drones** avec son chiffre, puis clique sur un ennemi ou un minerai pour leur donner un ordre.
- Batterie vide, un drone rentre se recharger. Détruit, la baie en reconstruit un.

### Bases et production

Une base se paie en **matières**, prises dans ta soute ou dans son stock. Elle continue de produire quand tu es ailleurs.

1. Ramène du **fer** des astéroïdes (18 pour commencer).
2. Descends sur une planète, onglet **Bâtir** : pose un générateur, puis une foreuse sur un gisement.
3. **B** ouvre la base : échanges avec le vaisseau, choix des recettes, plein d'air et de carburant.

| Bâtiment | Coût | Rôle |
|---|---|---|
| Générateur / Centrale | 8 fer / 8 alliage, 4 cristal | courant (10 / 32) |
| Foreuse | 10 fer | extrait la matière de la planète. Elle a son propre moteur : pose-la sur n'importe quel gisement, même loin de la base. Un gisement vide donne encore un filet |
| Relais | 5 fer | prolonge le courant, révèle les gisements |
| Abri | 12 fer | recharge et répare |
| Entrepôt | 14 fer | 150 places. Les méchas y déposent leur minerai |
| Raffinerie | 18 fer, 4 cobalt | transforme les matières |
| Garage | 16 fer, 4 alliage | deux machines y restent et travaillent sans toi |
| Tourelle | 10 fer, 3 cobalt | défend la base, même en ton absence |
| Dôme | 6 alliage, 3 cristal | arrête les bombes et les tirs venus de dehors (14 courant) |
| Antiaérien | 12 fer, 5 cobalt | tire sur ce qui vole, missiles et bombes compris (4 courant) |
| Plateforme | 20 fer, 8 alliage | une navette vend 30 unités toutes les 75 s, à 80 % du prix |

| Recette | Entrée | Prix de base |
|---|---|---|
| Propergol (carburant) | 3 glace | 24 |
| Explosif | 3 soufre | 44 |
| Air comprimé (oxygène) | 3 spores | 45 |
| Verre blindé | 3 silice | 40 |
| Alliage | 3 fer, 1 cobalt | 42 |
| Noyau | 2 cristal, 1 alliage | 125 |
| Composants | 1 verre, 1 alliage, 1 or | 165 |

**Pillards.** À partir de trois bâtiments, une base finit par être attaquée. Le compte à rebours s'affiche dans l'espace : tu as 100 secondes pour revenir. Sinon, chaque tourelle ou dôme en bon état en arrête un ou deux et s'y abîme. Ceux qui passent volent une bonne part du stock, cassent des bâtiments et arrêtent la production un moment. Quand ils attaquent sous tes yeux, ils visent le bâtiment le plus proche et repartent une fois tout rasé.

### Bombarder et se protéger
- **La Raie** est un bombardier : quatre soutes à bombes, deux râteliers de bombes planantes, une bombe lourde, des leurres, et de quoi se défendre. Les soutes se montent aussi sur tes propres vaisseaux (garage, rayon Armes). Elles ne servent qu'au-dessus d'une planète.
- **Bombes :** choisis-les, la vue plonge vers le sol. Les cercles montrent où tombe le tapis ; ils passent au rouge quand un bâtiment est dessous.
- **Bombe lourde :** une seule par passage, trois à bord. Elle rase une base et souffle tout autour.
- **Cratères :** chaque bombe creuse vraiment le sol, selon sa taille. Les machines y descendent et en ressortent. Ils restent dans ta sauvegarde, et tous les joueurs d'un même monde voient les mêmes. Sous un bâtiment ou un gisement, le sol noircit sans se creuser.
- **Souffle :** l'explosion pousse les vaisseaux et les machines proches, et abîme ceux qui sont trop près. Le tien aussi : le repère dit **Trop bas** quand tu seras pris dans ta propre bombe. Un dôme levé en protège.
- **Bombe planante :** garde un bâtiment ou une tourelle dans le viseur le temps du verrouillage, puis lâche. Elle ne verrouille ni les bêtes, ni les motards, ni les vaisseaux.
- Les ennemis du jeu n'ont pas de bombes. Ta base ne craint que celles des autres joueurs.
- **Dôme :** il laisse sortir tes tirs et ceux de tes alliés. Vide, il tombe pour 20 secondes. Sans courant aussi. Les machines, elles, peuvent entrer : garde une tourelle dedans. Il arrête aussi les pierres qui tombent du ciel.
- **Antiaérien :** il vise d'abord les missiles et les bombes, puis les drones et les appareils ennemis. Il ne tire jamais sur un joueur qui ne t'a pas attaqué.
- Réglages : `rayon_effet`, `bouclier`, `bouclier_regen` et `bouclier_attente` dans `donnees/batiments/b_dome.tres`, `contre_batiment` dans les fiches d'armes. Cratère et souffle : `cratere`, `souffle` et `poussee` dans celles des bombes.

### Réglages vidéo et son
- Menu **Options** (écran titre, ou Échap en jeu), pages **Vidéo**, **Son** et **Touches**.
- **Qualité automatique :** le jeu mesure sa vitesse et s'allège tout seul s'il ralentit. Tu peux aussi choisir Minimale, Basse, Moyenne ou Haute, et limiter les images par seconde.
- **Couper tout le son :** page Son, ou touche **M**.
- Pour changer ce que fait chaque niveau : `NIVEAUX`, en haut de `scripts/video.gd`.

### Garage
- Toute arme achetée propose de s'installer tout de suite. Le jeu trouve la place, et la suivante se met en face.
- S'il n'y a plus de place, il propose de remplacer une pièce du même genre.
- Une arme trop grosse reste en stockage : « Ne fonctionne pas sur Guêpe : trop grosse ». Elle pourra servir sur un autre vaisseau (flèches **<** et **>**).
- Le garage est dans tous les habitats et chez le marchand. Réglages des tailles : haut de `scripts/garage.gd`.

### Chargeurs
- Missiles, obus, plasma et flammes ont des munitions, comptées sur chaque case d'arme. Lasers, lance solaire et arc ionique fabriquent leurs tirs et ne s'épuisent pas.
- Le plein se fait au port (**Carburant et munitions**), la moitié est offerte à chaque escale. Une escale sur le pont d'un géant recharge les petits vaisseaux, et un vaisseau d'escorte à sec y rentre tout seul.
- Au sol, les machines se rechargent près de ton vaisseau, et le vaisseau près d'une de tes bases.
- Réglage : `chargeur` dans chaque fiche de `donnees/armes/` (0 = énergie). Prix : haut de `scripts/chargeurs.gd`.

### Obus et blindages
Un obus ne fait tous ses dégâts que s'il perce la tôle.

- **Épaisseur :** plus un vaisseau est solide, plus il est épais. L'avant est le plus épais, l'arrière et le dessus les plus minces. La fiche technique (**I**) donne l'épaisseur des flancs.
- **Angle :** de biais, il y a plus de tôle à traverser. Au-delà de 70°, l'obus ricoche.
- **Vitesse :** un obus plus rapide perce plus. C'est la vitesse entre toi et la cible qui compte : foncer sur elle aide, la poursuivre dessert.
- **Non pénétré :** presque rien pour la coque, mais les tourelles, les moteurs et les radars touchés s'abîment quand même.
- **Boucliers :** tant qu'il en reste un, le blindage ne joue pas.

| Lieu | Ce que fait l'obus |
|---|---|
| Dans l'espace | file tout droit, ne ralentit jamais, garde l'élan du tireur |
| Sur une planète | tombe avec la pesanteur et ralentit dans l'air : de loin, il perce moins. La hausse se règle toute seule sur la distance |

| Arme | Perce |
|---|---|
| Canon rapide | 45 mm |
| Canon à impulsion | 80 mm |
| Canon lourd | 190 mm |
| Canon à rail | 300 mm |
| Canon titan | 330 mm |
| Canon de char | 200 mm |

- Les **explosifs** (grenades, obus antiaériens) ne dépendent ni de l'angle ni de la vitesse. Lasers, plasma, flammes et missiles ignorent le blindage.
- **Canon rapide et fusil à impulsion** tirent sans s'arrêter, puis surchauffent au bout de 8 secondes environ. Leur case se vide à mesure qu'ils chauffent. Tire par rafales.
- Les canonniers de l'ordinateur mettent un instant à suivre un changement de cap : zigzague.
- Réglages : `donnees/balistique.tres`, `obus`, `penetration`, `trainee` et `echauffe` dans les fiches de `donnees/armes/`, `blindage` dans celles des machines et des ennemis.

### Armurerie

- **Seize armes de vaisseau** : mitrailleur, dispersion, canon, fournaise, laser, arc ionique, torpilles, plasma, essaim, batterie lourde, canon à rail, et cinq missiles. Elles se montent au garage, ou à la main dans l'atelier.
- **Sept armes au sol** pour les speeders et les méchas : fusil à impulsion et chevrotine (offerts), lance-flammes, roquettes, arc électrique, lance-grenades, canon à rail.
- **Munitions** : standard, perforante, incendiaire, ionique, explosive. Tu les paies une fois, pour toutes tes armes.
- **Améliorations** : puissance, cadence et portée, trois niveaux chacune.

### Sur les planètes

Il faut une **rampe** (un speeder) ou une **baie** (un mécha, un char, un giravion, ou deux speeders) sur le vaisseau qui descend. En partie libre, prends le **Percheron** : il a deux baies et deux rampes.

| Machine | Prix | Rôle |
|---|---|---|
| Libellule, speeder | 150 | très rapide, passe sur les lacs, sonar |
| Bourdon, speeder | 275 | dépôt mobile : les méchas y vident leur minerai |
| Cabri, mécha | 225 | éclaireur, sonar |
| Bélier, mécha | 300 | fore le plus vite, petit bouclier |
| Golem, mécha | 375 | grosse soute, réparations, bouclier |
| Auroch, char | 550 | obusier à plasma, très blindé, lent. Q et D tournent la caisse, la souris tourne la tourelle |
| Hérisson, antiaérien | 450 | quadritube dont les obus éclatent près de leur cible, missiles à verrouillage rapide |
| Martinet, giravion | 600 | tient l'air sur place. Espace et Ctrl : monter, descendre. E : turbo. A et W : leurres |

**Voler au-dessus du sol** (V, vaisseau sélectionné)

| Commande | Effet |
|---|---|
| Souris | montrer où aller : le vaisseau s'incline, tourne et suit |
| Clic droit ou Z / S | pousser / réduire les gaz. Ils restent où tu les laisses |
| E maintenu | turbo |
| Espace / Ctrl | monter / descendre. À l'arrêt, il tient en l'air tout seul |
| Q / D | glisser sur le côté |
| J, ou S deux fois | arrêt d'urgence : aérofreins, et rétrofusées si tu en as |
| I | état du vaisseau |
| C maintenu | regarder autour |
| G | remonter en orbite |

Un piqué fait gagner de la vitesse, une chandelle en fait perdre. Le vaisseau redresse tout seul près du sol, sauf si tu insistes.

| Commande au sol | Effet |
|---|---|
| Clic droit maintenu | avancer |
| Chiffres, ou molette | choisir une arme, la foreuse ou la capacité |
| F | parler aux habitants d'une base |
| Clic gauche | utiliser l'outil choisi |
| Espace | speeder : turbo. Mécha : sauter |
| Clic molette ou Maj, maintenu | roue d'ordres pour les autres machines et le vaisseau |
| E | capacité, sans changer d'outil |
| B | ouvrir la base |

- **Speeder :** il a de l'élan. Il dérape dans les virages, décolle sur les bosses, et le turbo se recharge quand tu le lâches.
- **Bouclier de mécha :** plus faible que celui d'un vaisseau. Il arrête les tirs, les morsures et les pierres, pas le froid ni le manque d'air. Il se recharge après cinq secondes sans coup. Réglage : `bouclier` et `bouclier_regen` dans `donnees/machines/`.
- **Compteurs :** au-dessus d'une planète, tous les véhicules ont la même échelle (`kmh_sol` dans `donnees/pilotage.tres`).
- **Giravion :** les bêtes ne l'attrapent pas en vol, mais les batteries antiaériennes le visent. Descendu au ras du sol, il se cache derrière le relief.
- **Camps de bandits :** quatre à six par planète, gardés par des tourelles, des drones et des motards. En raser un rapporte des crédits, de la ferraille, et parfois une arme.
- **Motards :** ils attaquent de temps en temps. Les canons de ton vaisseau protègent les machines proches de lui, et les machines armées se défendent seules.

**Plaines :** chaque monde a de grandes étendues plates, surtout près de l'arrivée et des bases : champs en parcelles sur Floréal et Frimaire, cercles d'arrosage et salines sur Ventôse, dalles de basalte sur Thermidor. C'est là qu'on bâtit et qu'on roule le mieux.

Chaque planète a sa matière : glace, soufre, spores ou silice. Les filons violets donnent du cristal, le plus cher.

# Les autres modes

Ce sont les prototypes précédents. Ils servent de banc d'essai pour l'aventure.

## Mission en orbite

Détruis les 3 nids vorash, puis le Léviathan qui arrive après. L'ennemi envoie des assauts de plus en plus gros.
La ferraille (ennemis détruits, épaves orange sur la mini-carte) paie renforts et améliorations.
La station verte répare les vaisseaux qui restent près d'elle.

**Altitude.** R fait monter la sélection, A la fait descendre, de -300 à +300. La tige sous chaque vaisseau montre sa hauteur.
- Tirer d'en haut fait 20 % de dégâts en plus.
- On peut passer au-dessus ou au-dessous des astéroïdes et des nébuleuses.
- Les nids sont à des altitudes différentes. Un ordre d'attaque met tes vaisseaux à la hauteur de la cible, puis tu peux corriger.

| Commande | Effet |
|---|---|
| Clic gauche, ou glisser | sélectionner un vaisseau, ou plusieurs avec un cadre |
| Double-clic | tous les vaisseaux du même type |
| Clic droit | déplacer, ou attaquer un ennemi |
| Clic droit maintenu et glissé | choisir aussi l'orientation de la formation |
| R / A | monter / descendre |
| V | conduire le vaisseau sélectionné |
| G | plonger vers la planète |
| Molette / clic molette glissé | zoomer / tourner et incliner la vue |
| ZQSD, flèches ou bords de l'écran | déplacer la vue |
| E | capacité spéciale, vers la souris |
| Espace | pause tactique (tu peux donner des ordres) |
| Tab | toute la flotte |
| Ctrl + 1 à 9, puis 1 à 9 | créer un groupe, puis le rappeler |
| F / X / M | suivre / arrêter / couper le son |
| F11 / Échap | plein écran / menu |

Bon à savoir : les astéroïdes arrêtent les tirs. Dans une nébuleuse, la portée baisse et les boucliers ne se rechargent plus.

## Conduire à la souris (touche V)

Tous les engins se conduisent directement : vaisseaux en orbite, vaisseau au-dessus du sol, méchas, camions.
Sélectionne-en un, puis appuie sur **V** ou clique sur **[V] Conduire**. V ou Échap te rend la vue d'ensemble.

| Commande | Effet |
|---|---|
| Souris | regarder et viser : l'engin tourne vers le viseur |
| Clic droit maintenu | avancer (ZQSD marche aussi) |
| Clic gauche | tirer ou forer |
| E | capacité spéciale, turbo |
| Espace | sauter avec les propulseurs (méchas) |
| Espace / Ctrl | monter / descendre (vaisseaux) |
| C maintenu | regarder autour sans changer de cap |

En orbite, le vaisseau suit aussi la visée vers le haut et le bas, et ses tourelles tirent toutes seules.

## Descendre sur une planète et bâtir

| Planète | Climat | Particularité |
|---|---|---|
| Frimaire | glace, -150 °C | blizzards et crevasses, la plus facile pour commencer |
| Thermidor | volcans, 340 °C | lacs de lave, minerai abondant |
| Floréal | spores géantes, 38 °C | lacs d'acide |
| Ventôse | désert de mesas, -40 °C | faible pesanteur : les méchas sautent plus haut |

1. En orbite, amène un vaisseau dans le cercle blanc d'une planète et sélectionne-le (la flotte commence au-dessus de Frimaire).
2. Appuie sur **G** : il plonge à travers les nuages et arrive au-dessus du sol.
3. Déplace-le au clic droit, choisis un bâtiment, un mécha ou un speeder à droite, puis clique sur le sol pour larguer. Maj permet d'en poser plusieurs.
4. **G** à nouveau : retour en orbite. La base reste en place et tu peux y revenir quand tu veux. Tu peux avoir une base sur chaque planète.

Le temps s'arrête en orbite pendant que tu es au sol. La ferraille est commune à toutes les planètes et à l'orbite.

### Les méchas

| Mécha | Prix | Points forts | Capacité (E) |
|---|---|---|---|
| Bélier | 60 | fore deux fois plus vite que le Cabri | aucune |
| Cabri | 45 | le plus rapide, le meilleur sauteur | sonar : trouve le minerai caché |
| Golem | 75 | soute de 180, le plus solide | répare machines et bâtiments autour de lui |

- **Clic droit sur un gisement** : le mécha y va, fore, livre au dépôt et recommence tout seul.
- **Cristaux violets (filons)** : seuls les méchas peuvent les exploiter.
- **Dépôts** : la benne que le vaisseau descend, un abri ou une plateforme.
- **Oxygène** : le pilote en consomme. Il se refait près du vaisseau ou d'un abri.
- Cinq machines au sol au plus par planète, avec autant de méchas du même type que tu veux.

### Les bâtiments

| Bâtiment | Rôle |
|---|---|
| Générateur | donne du courant aux bâtiments proches |
| Foreuse | se pose sur un gisement et le change en ferraille, jusqu'à épuisement |
| Relais | prolonge le réseau électrique et trouve les gisements cachés |
| Abri | recharge et répare machines et bâtiments proches |
| Plateforme | envoie le minerai en orbite, même quand tu n'es plus au sol |

- **Objectif :** 3 foreuses et une plateforme en marche. La Compagnie verse alors une prime.
- **Largage :** impossible pendant la tempête, ou si le vaisseau est trop haut (R et A changent son altitude).
- On ne peut pas descendre pendant le combat contre le Léviathan.

Pour essayer sans passer par l'orbite : menu **Au sol : choisir une planète**.

## Mission au sol : le convoi

Amène Diane (la machine où se trouve le superviseur) jusqu'à l'avant-poste, avec le plus de machines possible. Il n'y a pas d'ennemi : le danger, c'est la planète.

| Machine | Rôle | Capacité (E) |
|---|---|---|
| Diane, tracteur de tête | porte le superviseur | sonar : révèle les crevasses |
| Élise, citerne | grandes réserves d'énergie | en donne aux machines proches |
| Flore, cargo-atelier | transporte le ravitaillement | répare autour d'elle, à l'arrêt |

- **Relief :** monter consomme plus et ralentit. Les crêtes sont exposées au vent, les creux protègent.
- **Blizzard :** il abîme les machines exposées et vide les batteries.
- **Orage magnétique :** une machine trop loin de Diane n'entend plus tes ordres.
- **Séisme :** des blocs tombent dans les cercles rouges.
- **Lac gelé :** direct, mais plein de crevasses invisibles.
- **Caches vertes :** énergie et oxygène, une seule fois chacune.

Clic droit : rouler en colonne. Touches 1 à 3 : choisir une machine. Le reste est identique à l'orbite.

## Modifier le jeu

### Changer des chiffres (aucun code)

Dans Godot, double-clique sur une fiche : ses valeurs s'affichent à droite, dans l'inspecteur.

| Dossier | Contenu |
|---|---|
| `donnees/vaisseaux/` | coque, bouclier, vitesse, armes, prix, capacité de chaque vaisseau |
| `donnees/armes/` | dégâts, cadence, portée, couleur, son |
| `donnees/ameliorations/` | améliorations vendues en jeu |
| `donnees/secteurs/` | taille de la carte, astéroïdes, nids, assauts, flottes de départ |
| `donnees/machines/` | méchas et camions : prix, vitesse, minage, soute, propulseurs, énergie, coque, capacité |
| `donnees/batiments/` | bâtiments : matières nécessaires, énergie, production, portée |
| `donnees/planetes/` | planètes : couleurs, relief, météo, pesanteur, minerai, objectif, prime |
| `donnees/trajets/` | trajet au sol : relief, oxygène, météo, crevasses, dégâts, machines du convoi |
| `donnees/repliques.json` | toutes les phrases des IA, à modifier avec un éditeur de texte |

### Régler l'aventure

| Fichier ou dossier | Contenu |
|---|---|
| `donnees/gabarits/` | tailles de vaisseaux : grille, prix, bonus, place sur un pont, `escadre` livrée avec |
| `donnees/modules/` | pièces de vaisseau : dessin lettre par lettre, hauteurs, puissance, masse, prix |
| `donnees/marques/` | fabricants : couleurs, genres de pièces vendus, multiplicateurs |
| `donnees/recettes/` | recettes des raffineries : entrées, sortie, durée |
| `donnees/munitions/` | munitions : prix, multiplicateurs, effets |
| `donnees/hostiles/` | bandits au sol : coque, vitesse, arme, prime. Aussi la faune et les parias : pattes, morsure, taille des meutes |
| `donnees/ressources/` | matières : couleur, prix, fréquence dans les astéroïdes |
| `donnees/comptoirs/` | habitats et marchand : position, prix, besoins, population, répliques |
| `donnees/contrats/` | genres de contrats : texte, quantités, primes |
| `donnees/postes/` | bases des colons : plan en lettres, état, habitants, butin, journaux |
| `donnees/collisions.tres` | chocs : vitesse sans dégât, vitesse mortelle, rebond, aide au pilotage. `ecrasement_…` : vaisseau contre le sol |
| `donnees/armature.tres` | pannes : force des tirs et des chocs sur les pièces, fuites, feu, réparation |
| `donnees/organes/` | pièces vitales : solidité, feu, explosion, durée et prix de réparation |
| `donnees/essai.tres` | aides pour tester : `credits_illimites` (tout s'achète sans payer) et `construction_libre` (au sol : bâtiments et machines libres, achats sur place avec la touche **P**). Mets `false` pour jouer normalement |
| `donnees/pilotage.tres` | sensibilité, aide à la visée, portée des tirs, vol dans l'espace et dans l'air, vent (`vent_derive`, `vent_rafales`), km/h affichés (`kmh`) et force des effets de vitesse (`vitesse_pleine`) |
| `donnees/factions/` | nom, couleur, emblème, habitats, mondes, vaisseaux et arme de chaque faction |
| `donnees/radar.tres` | portées, échos, impulsion, écoute, temps de verrouillage ; la force de chaque vaisseau est dans sa fiche de gabarit, groupe Radar |
| `donnees/physique.tres` | les lois du jeu : pesanteur, propulseurs, rétrofusées, masse de la cargaison, recul, g supportés, moteur des missiles |
| `donnees/reseau.tres` | à plusieurs : port, nombre de joueurs, combat entre joueurs, zones protégées, équipes, part de la soute perdue |
| `donnees/recolte.tres` | récolte : bras, harpon, treuil, masse des épaves, benne |
| `donnees/sons.tres` | volume de chaque bruitage, et sons étouffés quand ils se répètent |
| `donnees/drones/` | drones : vitesse, batterie, arme, rendement |
| `donnees/plans/` | vaisseaux de départ et bandits, au même format que l'atelier |
| `donnees/secteurs/aventure_01.tres` | `taille` et `hauteur` de la carte, `bordure` (espace au-delà de la limite), champs d'astéroïdes, bandits |
| `donnees/planetes/` | `rayon_monde`, `place_monde` : taille et place dans l'espace. `longueur`, `largeur` : taille du sol, en cases de 8 (un multiple de 96). `bordure` : terrain au-delà de la limite. Aussi camps, faune, gisements, rochers |
| haut de `scripts/aventure.gd` | consommation, fréquence des événements et des attaques |
| haut de `scripts/colonie.gd` | rendement des bases, navette, fréquence des pillages |
| haut de `scripts/speeder.gd` | élan, adhérence, turbo, sauts |
| haut de `scripts/giravion.gd` | montée, plafond, glisse du giravion |
| haut de `scripts/armurerie.gd` | gain et prix des améliorations d'armes |
| haut de `scripts/profil.gd` | chantier naval, prix des méchas et des astroports |

Une nouvelle fiche de **marque** décline d'un coup toutes les pièces des genres qu'elle vend.
Pour une arme au sol, duplique une fiche `donnees/armes/sol_...` en gardant ce début de nom.
Duplique une fiche de pièce, de gabarit, de matière ou de comptoir : elle apparaît toute seule dans le jeu.

### Ajouter une planète

1. Duplique une fiche de `donnees/planetes/`.
2. Change son nom, sa **place** (position autour de Brumaire), ses couleurs, son relief et sa météo.
3. Lance le jeu : elle apparaît toute seule en orbite et dans le menu.

La faune, la toxicité et les bases des colons se règlent dans le groupe **Vie et ruines**. Une base est une fiche de `donnees/postes/` : son plan se dessine avec des lettres, comme une pièce de vaisseau.
Les volcans, terrasses et dunes se règlent dans le groupe **Relief particulier**, les plaines et les champs dans le groupe **Plaines** (nombre, taille, part cultivée, forme, couleurs et hauteur des cultures). L'épaisseur de l'air est `densite_air`, dans **Climat**.

### Ajouter un mécha

Duplique `donnees/machines/mecha_belier.tres`, change ses chiffres et son modèle : il apparaît tout seul dans le menu de largage.
Le modèle contient le torse. Les bras se choisissent dans la fiche, les jambes communes sont `mecha_cuisse`, `mecha_tibia` et `mecha_pied`. `mecha.gd` les anime.

### Ajouter un char ou un giravion

Duplique une fiche de `donnees/machines/` : `genre = 3` pour un char (avec un modèle de `tourelle`), `4` pour un giravion. Dans le modèle, un voxel magenta (255) marque le pied de la tourelle, ou l'axe de chaque rotor.

### Ajouter un drone

1. Duplique une fiche de `donnees/drones/` et change ses chiffres.
2. Duplique une pièce `donnees/modules/28_drones_combat.tres` et écris le nom de ta fiche dans **Drone**. **Valeur** est le nombre de drones.

La durée du camouflage est la **Valeur** de `donnees/modules/27_camouflage.tres`. La distance à laquelle un ennemi te voit quand même est en haut de la partie « furtif » de `scripts/vaisseau.gd`.

### Ajouter un vaisseau

1. Clic droit sur `donnees/vaisseaux/corvette.tres`, puis **Dupliquer**.
2. Change son nom, son modèle, ses armes, son prix.
3. Lance le jeu : si son prix est supérieur à 0, il apparaît tout seul dans les renforts.

Pour l'avoir dès le départ, ajoute-le à `flotte_flottille` dans `donnees/secteurs/secteur_01.tres`.

### Ajouter un bâtiment

Duplique un fichier de `donnees/batiments/`, change son modèle, son rôle et son prix : il apparaît tout seul dans le menu de largage.

### Redessiner un vaisseau

Ouvre un fichier de `modeles/` avec **MagicaVoxel** (gratuit), modifie-le, enregistre au format `.vox`.
Certaines couleurs de la palette ont un rôle :

| N° de couleur | Rôle |
|---|---|
| 255 (magenta) | une tourelle apparaît ici ; les armes de la fiche sont posées du nez vers l'arrière |
| 254 | sortie de réacteur, avec sa flamme |
| 253 | roue, qui tourne et suit le relief (machines au sol) |
| 252 | phare (machines au sol) |
| 241 à 248 | lumières qui brillent |

Le nez du vaisseau est vers l'arrière-plan (axe Y positif). Garde un seul objet par fichier.

### Changer l'ambiance

- `donnees/palette.png` : une ligne de pixels, toutes les couleurs du jeu. Remplace-la et tout change (64 couleurs au plus).
- Nœud **Rendu** dans `scenes/partie.tscn` : force de la palette, tramage, contours, soleil, ombres.
- `sons/` : remplace un `.wav` par le tien en gardant le même nom.

### Où est quoi dans le code (`scripts/`)

| Fichier | Rôle |
|---|---|
| `aventure.gd` | l'aventure dans l'espace : forage, survie, météo, bandits, escorte |
| `hangar.gd`, `editeur.gd` | comptoirs, marché, boutique, armurerie, flotte, conception du vaisseau |
| `armurerie.gd` | munitions et améliorations appliquées aux armes |
| `arme_sol.gd`, `tirs_sol.gd`, `hostile.gd` | armes des machines, tirs au sol, bandits |
| `defilement.gd` | cailloux, cultures et traits d'air qui donnent la vitesse |
| `plan.gd` | un vaisseau dessiné : pièces, pixels, moteurs montés, modèle 3D et caractéristiques |
| `profil.gd` | tout ce que possède le joueur, et la sauvegarde |
| `partie.gd` | mission en orbite : flottes, assauts, boss, achats, victoire |
| `vaisseau.gd` | déplacement, ordres, intelligence des ennemis, capacités, dégâts |
| `touches.gd`, `options.gd` | les touches (liste ACTIONS) et la fenêtre Options |
| `tourelle.gd`, `projectiles.gd` | visée et tirs |
| `physique.gd` | les calculs communs à tout ce qui bouge |
| `factions.gd`, `patrouilles.gd` | relations, engagement, prix ; territoires, patrouilles et escarmouches |
| `onde_de_choc.gd` | le front qui repousse tout autour d'un gros vaisseau |
| `radar.gd`, `radar_sol.gd`, `hud_radar.gd` | radar et verrouillage dans l'espace ; radar et sonar au sol ; écran et cadre de la cible |
| `hud_vol.gd`, `fiche_vaisseau.gd` | touche à presser, élan et voile des g ; état complet du vaisseau |
| `rencontre.gd`, `panneau_rencontre.gd` | modes en équipe et coop : salon, manches, vagues, score |
| `pings.gd` | repères envoyés aux alliés |
| `garage.gd`, `chargeurs.gd` | où se monte une pièce achetée, et les munitions |
| `autodirecteur.gd`, `leurres.gd`, `hud_missiles.gd` | ce que voit un missile, les leurres, et l'alerte à l'écran |
| `chocs.gd` | calcul des dégâts de collision, au sol et dans l'espace |
| `armature.gd`, `schema.gd` | pièces vitales, pannes et réparation, et leur schéma à l'écran |
| `causerie.gd` | la discussion entre joueurs |
| `echanges.gd`, `panneau_echange.gd` | échanges entre joueurs : la logique, et sa fenêtre |
| `sol_partage.gd`, `jumeau_sol.gd` | les joueurs posés sur la même planète : machines, tirs, ennemis et terrain partagés |
| `reseau.gd` | à plusieurs : connexion, échanges entre joueurs, arbitrage de l'hôte |
| `jumeau.gd`, `drone_distant.gd` | copie, chez toi, du vaisseau et des drones d'un autre joueur |
| `salon.gd` | fenêtres pour héberger, rejoindre, et liste des joueurs |
| `recolte.gd`, `bras.gd` | blocs qui dérivent, bras articulé, harpon et treuil |
| `eboulis.gd` | au sol : blocs qui roulent, benne au bout du câble |
| `drone.gd`, `escadrille.gd`, `escadrille_sol.gd` | drones : vol, métiers, ordres |
| `commandes.gd`, `camera_tactique.gd` | souris, clavier, caméra |
| `terrain.gd` | création de la carte spatiale |
| `roue_ordres.gd` | la roue d'ordres : dessin et choix à la souris |
| `consignes_vol.gd`, `consignes_sol.gd` | ce que fait chaque ordre, dans l'espace et au sol |
| `limite.gd` | limite de la zone et compte à rebours (durée : `delai_limite` dans `donnees/pilotage.tres`) |
| `convoi.gd` | mission au sol : météo, séismes, caches, victoire |
| `surface.gd` | colonie : largage, réseau électrique, minerai, départ et arrivée |
| `poste.gd`, `panneau_poste.gd` | bases des colons : bâtiments, cachettes, habitants, et leur fenêtre |
| `contrats.gd` | offres, avancement et réputation |
| `colonie.gd`, `panneau_base.gd` | base du joueur : stock, production, attaques, et sa fenêtre |
| `porteur.gd`, `batiment.gd` | vaisseau au-dessus du sol, bâtiments |
| `commandes_surface.gd`, `interface_surface.gd`, `voile.gd` | commandes, affichage et nuages de la descente |
| `machine.gd` | conduite, énergie, suspension et capacités des machines |
| `speeder.gd` | speeders en lévitation |
| `char.gd`, `giravion.gd` | chars à tourelle, giravions (réglages de vol en haut du fichier) |
| `souffle.gd` | onde de choc des bombes au sol ; les cratères sont dans `relief.gd` |
| `dome.gd` | la bulle du dôme, son dessin (`shaders/dome.gdshader`) |
| `balise.gd` | balise lumineuse et icône des bases |
| `mecha.gd` | marche, sauts, forage, soute et oxygène des méchas |
| `relief.gd` | sol de la planète et recherche de chemin |
| `commandes_convoi.gd`, `interface_convoi.gd` | commandes et affichage au sol |
| `rendu.gd` et `shaders/` | style 8 bits |
| `interface.gd`, `surcouche.gd`, `minicarte.gd`, `menu.gd` | affichage |
| `effets.gd`, `sons.gd` | explosions, sons |

`outils/` contient les scripts Python qui ont fabriqué les modèles et les sons. Le jeu n'en a pas besoin, et les relancer écrase les fichiers existants. `generer_pieces.py` écrit les pièces à assembler, les marques et les vaisseaux d'exemple. `generer_navires.py` dessine la Sagaie, les dix navires de la version 16 et leurs fiches.

### Créer un .exe

Menu **Projet > Exporter**, préréglage **Windows**. Godot propose de télécharger les modèles d'exportation la première fois.

## Licences

Polices : dérivée de Jersey 10 et Silkscreen (licence OFL, voir `polices/LICENCE-OFL.txt`). Modèles, sons, musique et code ont été créés pour ce projet.
