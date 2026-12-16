# BlindTestGame — fonctionnement d’une partie

L’animateur pilote la partie dans Godot 4.4 sur l’écran commun. Les joueurs utilisent le navigateur de leur téléphone comme télécommande. Godot garde les questions, le chronomètre et les scores.

## Lancer une partie en réseau local

1. Ouvrir [le projet Godot](project.godot), lancer la scène principale et passer l’introduction musicale.
2. Sélectionner les thèmes et régler la partie. Valeurs initiales du [script global](Sripts/global.gd) : **5 manches, 10 questions par manche, 30 secondes par question**. Prévoir au moins un thème distinct par manche.
3. Valider la configuration. Godot ouvre alors son serveur WebSocket sur le port **8081**.
4. Sur le même PC, lancer `docker compose up -d --build` à la racine du projet avec Docker Desktop. Le relais sert les joueurs sur le port **3000** et contacte Godot via `host.docker.internal:8081`. Il peut démarrer avant Godot : il réessaie toutes les deux secondes. Pour l’arrêter : `docker compose down`. Alternative sans Docker : depuis [web](web/), lancer `npm ci` puis `npm start` à la place du conteneur.
5. Sur le même réseau, scanner le QR code ou ouvrir `http://IP_DU_PC:3000/`. Vérifier que les joueurs apparaissent à l’écran avant de démarrer : la sélection tire un joueur au hasard.

## Reconnexion

Le navigateur conserve un identifiant de session. Sans cet identifiant, saisir le même pseudo depuis la même IP pour reprendre une place déconnectée. Le relais compare l’adresse réseau qu’il reçoit, pas une adresse déclarée par le téléphone. Plusieurs joueurs peuvent partager une IP avec des pseudos distincts. Dans le salon, la place est réservée 30 secondes ; en partie, elle reste disponible tant que la même instance de Godot tourne. Après une coupure ou un redémarrage du relais, Godot renvoie les joueurs, la phase, le choix de thème ou la question et les réponses déjà reçues. Le chronomètre continue pendant la coupure. Si la question est encore ouverte et que Godot n’a pas reçu la réponse, le joueur peut répondre à nouveau. Fermer Godot efface les sessions.

Utiliser sur un réseau de confiance : Docker ou un routeur peut masquer plusieurs téléphones derrière une adresse commune. IP et pseudo ne constituent pas une authentification sûre.

## Déroulement

**Accueil → configuration → inscription → choix du thème → manche → classement de manche → nouveau choix ou classement final.**

1. **Inscription.** Godot associe un identifiant, un nom et une icône à chaque joueur. Une boule le représente dans le salon. Ses deux compteurs de points démarrent à zéro.
2. **Choix du thème.** Godot tire un joueur au sort et lui propose jusqu’à trois thèmes distincts parmi ceux qui restent. Le dernier est masqué par des points d’interrogation. Une fois le choix fait, le jeu révèle le thème mystère et souligne la sélection. L’animateur passe à la manche.
3. **Question.** Le fichier du thème détermine le mode : extrait musical en blind test (BT) ou question à choix multiples (QCM). Le jeu tire les questions sans répétition dans la manche. L’animateur fait avancer la présentation et ouvre les réponses chronométrées.
4. **Réponses.** Les joueurs appuient sur le bouton correspondant à leur choix. Godot compare chaque réponse à la solution. Quand toutes les réponses attendues sont reçues ou que le temps expire, le jeu montre la correction. L’animateur passe à la suite.
5. **Fin de manche.** Le jeu présente les scores de la manche et retire le thème joué. Le score de manche repart à zéro au début de la suivante ; le total de chaque joueur est conservé.
6. **Fin de partie.** Après la dernière manche, Godot classe les joueurs par score cumulé décroissant.

## Barème actuel

En blind test comme en QCM, une erreur ne rapporte rien. Une bonne réponse ajoute aux deux scores **1 000 + la partie entière de (2 000 × temps restant / durée prévue)**. Plus la réponse est rapide, plus le bonus est élevé. Sur 30 secondes, répondre après 3 secondes rapporte 2 800 points, contre 1 200 après 27 secondes.

## Où intervenir dans le code

- [Orchestration](Sripts/main.gd) : étapes de la partie, inscriptions, chargement et retrait des manches.
- [Configuration](Sripts/configuration.gd) et [banque de thèmes](Question/) : réglages et fichiers JSON.
- [Sélection](Sripts/selection.gd) : tirage du joueur et choix mystère.
- [Blind test](Sripts/manche_BT.gd) et [QCM](Sripts/manche_QCM.gd) : questions, chronomètre, correction et points.
- [Classement final](Sripts/resulte.gd) : tri des scores cumulés.
- [Téléphone](web/public/script.js) ↔ [relais Node.js](web/server.js) ↔ [serveur Godot](Sripts/WebSocketClient.gd) : circulation des consignes et réponses.

## Premier test de reprise

Configurer deux manches courtes avec un thème de chaque mode et deux téléphones. Vérifier le choix mystère, une réponse correcte et une erreur, une expiration du chrono, puis le passage à la deuxième manche et le cumul final. La page partagée sur `localhost:8000/test/` n’est pas l’adresse annoncée par le relais du dépôt. Ce parcours reste à valider en conditions réelles.
