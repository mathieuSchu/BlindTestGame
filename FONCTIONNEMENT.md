# BlindTestGame — fonctionnement d’une partie

L’animateur pilote la partie dans Godot 4.4 sur l’écran commun. Les joueurs utilisent le navigateur de leur téléphone comme télécommande. Godot garde les questions, le chronomètre et les scores.

## Lancer une partie en réseau local

1. Ouvrir [le projet Godot](project.godot), lancer la scène principale et passer l’introduction musicale.
2. Sélectionner les thèmes et régler la partie. Valeurs initiales du [script global](Sripts/global.gd) : **5 manches, 10 questions par manche, 30 secondes par question**. Prévoir au moins un thème distinct par manche.
3. Valider la configuration. Godot ouvre alors son serveur WebSocket sur le port **8081**.
4. Sur le même PC, lancer `docker compose up -d --build` à la racine du projet avec Docker Desktop. Le relais sert les joueurs sur le port **3000** et contacte Godot via `host.docker.internal:8081`. Il peut démarrer avant Godot : il réessaie toutes les deux secondes. Pour l’arrêter : `docker compose down`. Alternative sans Docker : depuis [web](web/), lancer `npm ci` puis `npm start` à la place du conteneur.
5. Sur le même Wi-Fi, scanner le QR code ou saisir l’adresse affichée juste dessous. Si le PC possède plusieurs interfaces, « Changer de réseau » fait défiler les adresses et régénère le QR code. Si le PC était hors ligne, le reconnecter puis cliquer sur « Actualiser le réseau ». Vérifier les pseudos dans le salon avant de cliquer sur « Lancer la partie ».

## Interface joueur

La télécommande React est compilée localement depuis [player.jsx](web/player.jsx) par Docker ou par `npm start`. Aucun CDN n’est nécessaire. Après une modification, reconstruire le conteneur ou lancer `npm run build` depuis le dossier web, puis actualiser la page.

Activer **Garder l’écran allumé** sur le téléphone et laisser la page visible. Sur HTTPS ou localhost, le navigateur peut autoriser le verrouillage de veille natif. Sur le réseau local HTTP, si cette API est absente, une courte vidéo silencieuse en boucle tente de maintenir l’écran actif. Le résultat dépend du téléphone, du navigateur et des réglages d’économie d’énergie. Désactiver l’interrupteur après la partie.

## Reconnexion

Le navigateur conserve un identifiant de session. Sans cet identifiant, saisir le même pseudo depuis la même IP pour reprendre une place déconnectée. Le relais compare l’adresse réseau qu’il reçoit, pas une adresse déclarée par le téléphone. Plusieurs joueurs peuvent partager une IP avec des pseudos distincts. Dans le salon, la place est réservée 30 secondes ; en partie, elle reste disponible tant que la même instance de Godot tourne. Après une coupure ou un redémarrage du relais, Godot renvoie les joueurs, la phase, le choix de thème ou la question et les réponses déjà reçues. Le chronomètre continue pendant la coupure. Si la question est encore ouverte et que Godot n’a pas reçu la réponse, le joueur peut répondre à nouveau. Fermer Godot efface les sessions.

Utiliser sur un réseau de confiance : Docker ou un routeur peut masquer plusieurs téléphones derrière une adresse commune. IP et pseudo ne constituent pas une authentification sûre.

## Déroulement

**Accueil → configuration → inscription → choix du thème → manche → classement de manche → nouveau choix ou classement final.**

1. **Inscription.** Godot associe un identifiant, un nom et une icône à chaque joueur. Une boule le représente dans le salon. Ses deux compteurs de points démarrent à zéro.
2. **Choix du thème.** Godot tire un joueur au sort et lui propose jusqu’à trois thèmes distincts parmi ceux qui restent. Le dernier est masqué par des points d’interrogation. Une fois le choix fait, le jeu révèle le thème mystère et souligne la sélection. L’animateur passe à la manche.
3. **Question.** Le fichier du thème détermine le mode : extrait musical en blind test (BT) ou question à choix multiples (QCM). Le jeu tire les questions sans répétition dans la manche. L’animateur fait avancer la présentation et ouvre les réponses chronométrées.
4. **Réponses.** Les joueurs appuient sur le bouton correspondant à leur choix. Godot compare chaque réponse à la solution. Quand toutes les réponses attendues sont reçues ou que le temps expire, le jeu montre la correction. L’animateur passe à la suite.
5. **Fin de manche.** Le classement est trié par points de la manche, bonus inclus. Le total cumulé apparaît à droite. « Précédent » et « Suivant » changent de page (sept joueurs par page) ; « Continuer » quitte les résultats et retire le thème joué.
6. **Fin de partie.** Révéler les places du podium dans l’ordre inverse, ou passer directement à « Classement complet ». Les ex æquo partagent la même place. Le classement final est trié par total cumulé ; « Revoir le podium » revient aux places déjà révélées.

## Nouveaux questionnaires

Dans la configuration, cocher les thèmes voulus. Chaque quiz propose neuf QCM, trois vrai/faux et trois curseurs, sauf Animaux (dix QCM, deux vrai/faux et trois curseurs). Cinq questions par thème reposent sur une image. Régler **15 questions** pour jouer le thème complet. Avec moins de questions, le tirage aléatoire ne garantit pas de voir les cinq images.

Les [illustrations](Question/illustrations/) restent visibles sur l’écran commun pendant la réponse et la correction. Pour utiliser une photo personnelle, placer le fichier dans ce dossier, remplacer la valeur de `question.image` par exemple par `illustrations/ma-photo.jpg`, puis laisser Godot importer le fichier. Les anciennes références sans préfixe restent relatives à `Question/image/`. Voir les [crédits des pictogrammes](Question/illustrations/Crédits.md).

Dans un fichier de type `QCM`, chaque entrée conserve son objet `question` (text, image, audio). Pour les choix, placer la bonne réponse en premier dans le tableau `answer` : les boutons sont ensuite mélangés. Pour un vrai/faux, utiliser `"mode":"vf","answer":true` ou `false`.

Pour un curseur, utiliser par exemple `"mode":"slider","min":4470,"max":4480,"answer":4478`. Les bornes sont incluses, le pas vaut toujours 1 et l’écart maximal est de 10 (11 positions). Sans bornes, la plage reste de 0 à 10. Le jeu ignore les plages invalides et les réponses hors plage. Seule la valeur exacte rapporte des points dans un quiz classique. Échelle secrète conserve son échelle de 0 à 10.

### Blind tests musicaux

Pour chaque piste, le jeu tire un départ entre le début et la durée du morceau moins 20 secondes. Par exemple, un morceau de 3 min peut démarrer entre 0:00 et 2:40. Il ne s’agit pas d’une coupure après 20 secondes : si la piste finit avant la fin de la question, la lecture reprend au même point. Une piste de 20 secondes ou moins commence à 0:00. Les quiz [Chansons](Question/Quiz%20-%20Chansons.json) et [Cinéma](Question/Quiz%20-%20Cinéma.json) réutilisent chacun cinq extraits des anciens blind tests avec ce même départ aléatoire. Garder les MP3 dans le dossier audio même si les anciennes manches ne sont plus sélectionnées.

Les [sept listes de blind test](Question/Blind%20tests.md) servent de répertoire. La manche jouable [Blind test - Mix](Question/Blind%20test%20-%20Mix.json) regroupe neuf MP3 déjà présents sur ce PC et la mélodie de Tetris. Les MP3 personnels ne sont pas versionnés. Chaque titre peut être joué une fois par manche ; il peut réapparaître comme fausse réponse.

**Crédit audio** : [Korobeïniki music sample](https://commons.wikimedia.org/wiki/File:Korobe%C3%AFniki_music_sample.ogg), Maxime Lorant, [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/), fichier Ogg non modifié. C’est une interprétation de l’air traditionnel, et non l’enregistrement Game Boy.

### Échelle secrète — deux joueurs minimum

Cocher une ou plusieurs éditions : [Originale](Question/Échelle%20secrète.json), [Romandie](Question/Échelle%20secrète%20-%20Romandie.json), [Entre amis](Question/Échelle%20secrète%20-%20Entre%20amis.json) et [Improbable](Question/Échelle%20secrète%20-%20Improbable.json). Chacune contient dix consignes et se joue comme une manche distincte de type `INDICES`. Le nombre configuré est le total pour la manche, limité aux consignes disponibles. Le jeu mélange les consignes et les joueurs, puis distribue une consigne par personne à chaque tour de rédaction. Avec dix consignes et quatre joueurs, deux en reçoivent trois et deux en reçoivent deux. Avec douze joueurs, dix écrivent et tous participent aux devinettes. Le temps configuré s’applique à chaque tour de rédaction et à chaque devinette.

1. Chaque auteur reçoit sur son téléphone un sujet, les extrêmes de l’échelle et une valeur privée entre 0 et 10. Il écrit un exemple de 80 caractères maximum. Le tour suivant commence dès que tous les auteurs du tour ont répondu ou à la fin du chrono. Toutes les consignes sont distribuées avant la première devinette. Seuls les exemples reçus à temps sont joués.
2. Le jeu présente les exemples dans un ordre aléatoire. Les autres joueurs estiment la valeur au curseur. L’auteur attend. Le jeu révèle la valeur après toutes les réponses ou à la fin du chrono. L’animateur passe à l’exemple suivant.
3. Le devineur reçoit 1 000 points moins 200 par cran d’écart, avec un minimum de zéro. Pour l’auteur, chaque estimation exacte vaut 1 000, un cran d’écart vaut 500 et deux crans valent 200. Au-delà ou sans réponse, la contribution est nulle. L’auteur reçoit la moyenne arrondie sur tous les autres joueurs. Exemple : une réponse exacte et une à un cran donnent 750 points à l’auteur. Aucun bonus de vitesse dans ce mode.

## Barème classique

Chaque manche vaut **10 000 points maximum avant bonus**, quelle que soit sa longueur. Godot divise les points bruts obtenus par le maximum possible, puis multiplie par 10 000. En Échelle secrète, chaque indice joué vaut au maximum 1 000 points bruts par personne, auteur compris. Sans indice joué, la manche vaut zéro.

En blind test et en quiz, une erreur ou une absence de réponse vaut zéro. Une bonne réponse vaut **1 000 + la partie entière de (2 000 × temps restant / durée prévue)**, soit au maximum 3 000 points bruts par question. Sur 30 secondes, répondre après 3 secondes rapporte 2 800 points bruts, contre 1 200 après 27 secondes.

### Bonus individuels

Après le choix du thème, sauf en Échelle secrète, chaque joueur a 20 secondes pour choisir sur son téléphone. La manche commence dès que tout le monde a choisi. Passer ou laisser le délai expirer conserve les bonus. Chacun est utilisable une fois par partie, jamais les deux dans la même manche, même après reconnexion.

- **Tout juste** : +2 000 points si toutes les réponses sont correctes, sinon −2 000, y compris en cas de réponse manquante. Le score peut être négatif.
- **50/50** : le téléphone affiche la bonne proposition et une mauvaise tirée au hasard pour chaque question à plus de deux choix. Les vrai/faux et curseurs ne changent pas. Le joueur reçoit 60 % du score de toute la manche, soit au maximum 6 000 points.

Godot arrondit le résultat une seule fois après application du bonus et l’ajoute au total en fin de manche.

## Où intervenir dans le code

- [Orchestration](Sripts/main.gd) : étapes de la partie, inscriptions, chargement et retrait des manches.
- [Configuration](Sripts/configuration.gd) et [banque de thèmes](Question/) : réglages et fichiers JSON.
- [Sélection](Sripts/selection.gd) : tirage du joueur et choix mystère.
- [Blind test](Sripts/manche_BT.gd) et [QCM](Sripts/manche_QCM.gd) : questions, chronomètre, correction et points.
- [Classement final](Sripts/resulte.gd) : tri des scores cumulés.
- [Téléphone](web/player.jsx) ↔ [relais Node.js](web/server.js) ↔ [serveur Godot](Sripts/WebSocketClient.gd) : circulation des consignes et réponses.

## Premier test de reprise

Configurer deux manches courtes avec un thème de chaque mode et deux téléphones. Vérifier le choix mystère, une réponse correcte et une erreur, une expiration du chrono, puis le passage à la deuxième manche et le cumul final. La page partagée sur `localhost:8000/test/` n’est pas l’adresse annoncée par le relais du dépôt. Ce parcours reste à valider en conditions réelles.
