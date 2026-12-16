# Blind test web

Le projet Godot d’origine reste disponible. La version web utilise Django, SQLite et Docker. Un écran maître pilote une partie ; les joueurs rejoignent celle-ci depuis leur navigateur. Les réponses sont mélangées, une bonne réponse vaut un point et le maître décide quand révéler la solution et passer à la question suivante. Les extraits audio et vidéo se lancent sur l’écran maître.

## Démarrage

Installer Docker Desktop, puis à la racine :

```sh
docker compose up --build
```

Ouvrir http://localhost:8000/ sur l’ordinateur maître. Les joueurs sur le même réseau ouvrent `http://ADRESSE_IP_DE_L_ORDINATEUR:8000/play/` (autoriser le port 8000 dans le pare-feu si nécessaire), puis saisissent le code et leur prénom. Le maître peut créer une nouvelle partie en ouvrant un nouvel onglet ou en effaçant les données de session de son navigateur.

Les fichiers JSON existants sont importés automatiquement au premier démarrage ; les fichiers audio et images correspondants sont copiés dans le volume persistant `game_data`. Les collections déjà présentes ne sont pas réimportées afin de préserver les modifications. Les blind tests obtiennent des propositions à partir des autres réponses de la même collection. Pour ajouter ou modifier des questions, créer un compte administrateur :

```sh
docker compose exec web python manage.py createsuperuser
```

Puis ouvrir http://localhost:8000/admin/. La première réponse de chaque liste JSON est la bonne. L’administration permet aussi de téléverser des fichiers audio, vidéo et image. Les médias et la base de données restent dans le volume Docker après un redémarrage.

Pour une mise en ligne, définir `DJANGO_SECRET_KEY`, `DJANGO_ALLOWED_HOSTS` et `DJANGO_CSRF_TRUSTED_ORIGINS` (par exemple `https://jeu.example.com`), et placer l’application derrière un serveur HTTPS. La configuration fournie vise avant tout un usage sur réseau local. Les commandes et les réponses transitent par des jetons propres à chaque partie, conservés dans la session du navigateur.

## Préparation des manches

Le maître active les collections à utiliser, puis indique le nombre de manches et le nombre maximal de questions par manche. Une collection ne peut apparaître qu’une fois dans une partie. Avant chaque manche, le serveur désigne aléatoirement un joueur parmi ceux ayant choisi le moins de fois. Ce joueur tourne la roulette et choisit une collection parmi trois propositions visibles et une surprise. Quand moins de quatre collections restent, le nombre de propositions visibles diminue afin de conserver un choix surprise. Les questions sont aussi tirées au sort ; si une collection contient moins de questions que demandé, toutes ses questions sont utilisées. Le score est conservé d’une manche à l’autre.


## Jouer seul en mode test

Depuis l’accueil, ouvrez « Tester le jeu », choisissez les collections et créez une partie. Un joueur fictif est inscrit automatiquement. Les écrans du meneur et du joueur apparaissent sur la même page : lancez la partie côté meneur, puis utilisez l’écran joueur pour tourner la roulette et répondre. Sur un écran étroit, les deux vues sont placées l’une sous l’autre.
