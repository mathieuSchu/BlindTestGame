let ws;
let questionId;
let clientId = localStorage.getItem("clientId");
let hasAnsweredCurrentQuestion = false;
const availableAvatars = ['🐮', '🎸', '🍉', '❄️', '🎷', '🏎️', '🦖', '🥝'];
let currentAvatarIndex = 0;

function login(message, disabled = false) {
  document.getElementById("header-display").style.display = "none";
  document.querySelector("#login h2").textContent = message;
  document.getElementById("joinBtn").disabled = disabled;
  showState("login");
}

function connect() {
  login("Connexion au jeu…", true);
  ws = new WebSocket((location.protocol === "https:" ? "wss://" : "ws://") + location.host);
  ws.onopen = () => ws.send(JSON.stringify({ type: "identify", clientId }));
  ws.onclose = event => {
    if (event.code === 4001) return login("Partie ouverte dans un autre onglet.", true);
    login("Connexion perdue. Nouvelle tentative…", true);
    setTimeout(connect, 1500);
  };
  ws.onmessage = event => {
    const data = JSON.parse(event.data);
    switch (data.type) {
      case "offline": return login("En attente de Godot…", true);
      case "needLogin": return login(data.locked ? "Reprends la partie avec ton pseudo" : "Rejoins la partie !");
      case "nameTaken": return login("Ce pseudo est déjà connecté sur cette IP.");
      case "cantJoin": return login("Partie en cours. Vérifie ton pseudo et ton réseau.");
      case "restore":
        questionId = data.player.personal_state.questionId;
        clientId = data.clientId;
        localStorage.setItem("clientId", clientId);
        updateHeaderDispay(data.player.name, data.player.icone);
        return displayRound(data.player.personal_state.type, data.player.personal_state.value);
      default: questionId = data.questionId; displayRound(data.type, data.numChoices);
    }
  };
}

function displayRound(type, count) {
  if (type === "wait") return showState("wait");
  showState("game3");
  initializeNewRound(count, type === "selection" ? "Sélection de la manche" : "Répondez vite");
}

document.addEventListener("DOMContentLoaded", () => {
  setupAvatarChooser();
  document.getElementById("joinBtn").addEventListener("click", () => {
    const player = document.getElementById("name").value.trim() || "Anonyme";
    if (ws.readyState === WebSocket.OPEN)
      ws.send(JSON.stringify({ type: "join", player, icone: currentAvatarIndex }));
  });
  connect();
});

function updateHeaderDispay(playerName,iconeid){
        const selectedIconText = availableAvatars[iconeid];
        const headerAvatarDisplay = document.getElementById('avatar-display');
        const headerDisplay = document.getElementById('header-display'); // Référence au header complet
        const pseudoDisplay = document.getElementById('pseudo-display');
        // Mettre à jour l'affichage de l'avatar dans le header (pour quand l'état "wait" s'active)
        pseudoDisplay.textContent = playerName;
        // L'icône est déjà mise à jour via updateAvatarDisplay()
        headerDisplay.style.display = 'flex';
        headerAvatarDisplay.textContent = selectedIconText; 
}


function showState(state) {
    // Cache tous les conteneurs d'état de jeu
    document.getElementById("login").style.display = "none";
    document.getElementById("wait").style.display = "none";
    
    // Si votre HTML utilise d'autres IDs pour les jeux, ajustez ici
    // document.getElementById("game1").style.display = "none"; 
    // document.getElementById("game2").style.display = "none"; 
    document.getElementById("game3").style.display = "none";

    // Affiche l'état demandé
    document.getElementById(state).style.display = "block";
}

/**
 * Envoie la réponse au serveur si le joueur n'a pas déjà répondu.
 * @param {string} choice - Le texte de l'option de réponse choisie.
 */

function sendAnswer(choice) {
  if (ws && ws.readyState === WebSocket.OPEN && !hasAnsweredCurrentQuestion) 
  {

    ws.send(JSON.stringify({ type: "answer", answer: choice, questionId}));
  }
}

function initializeNewRound(numChoices,text_question) {
    // 1. Réinitialise le temps de réponse et le drapeau de blocage
    enableAllAnswers();

    // 2. Met à jour le texte de la question (si vous voulez juste un message générique)
    document.getElementById("question").textContent = text_question;

    const answersContainer = document.getElementById("answers");
    answersContainer.innerHTML = ''; 
    
    // Déterminer les lettres de A à D
    const choices = ['A', 'B', 'C', 'D'];

    // 3. Créer dynamiquement les boutons A, B, C, D
    for (let i = 0; i < numChoices && i < 4; i++) {
        const choiceLetter = choices[i];
        const choiceId = i; // 0 (A), 1 (B), 2 (C), etc.

        const button = document.createElement('button');
        button.textContent = choiceLetter; // Affiche la lettre
        
        // Ajouter l'événement de clic
        button.addEventListener('click', (e) => {
            // 1. Envoi au serveur (avec l'ID et le temps)
            sendAnswer(choiceId);
            // 2. Blocage local
            blockAnswers(e.currentTarget);
        });
        answersContainer.appendChild(button);
    }
}


function blockAnswers(chosenButton) {
    if (hasAnsweredCurrentQuestion) return;
    hasAnsweredCurrentQuestion = true;
    
    document.querySelectorAll("#answers button").forEach(btn => {
        btn.disabled = true; 
    });

    // Marque le bouton choisi pour le style (nécessite le CSS 'chosen')
    chosenButton.classList.add('chosen');
}

function enableAllAnswers() {
    hasAnsweredCurrentQuestion = false;

    document.querySelectorAll("#answers button").forEach(btn => {
        btn.disabled = false;
        btn.classList.remove('chosen'); 
    });
}

function setupAvatarChooser() {
    const prevButton = document.getElementById('avatar-prev');
    const nextButton = document.getElementById('avatar-next');
    const iconDisplay = document.getElementById('current-avatar-icon');
    const headerAvatarDisplay = document.getElementById('avatar-display');

    function updateAvatarDisplay() {
        const selectedIconText = availableAvatars[currentAvatarIndex];
        iconDisplay.textContent = selectedIconText;
        // Met à jour l'icône dans la zone d'affichage supérieure
        headerAvatarDisplay.textContent = selectedIconText; 
    }
    // Initialiser l'affichage
    updateAvatarDisplay();

    // Gérer l'icône suivante
    nextButton.addEventListener('click', () => {
        currentAvatarIndex = (currentAvatarIndex + 1) % availableAvatars.length;
        updateAvatarDisplay();
    });

    // Gérer l'icône précédente
    prevButton.addEventListener('click', () => {
        currentAvatarIndex = (currentAvatarIndex - 1 + availableAvatars.length) % availableAvatars.length;
        updateAvatarDisplay();
    });
}
