import React, {useState, useEffect, useRef} from "react";
import {createRoot} from "react-dom/client";
import NoSleep from "nosleep.js";

const avatars = ["🐮","🎸","🍉","❄️","🎷","🏎️","🦖","🥝"];

function useGame() {
  const socket = useRef(null);
  const [player, setPlayer] = useState(null);
  const [screen, setScreen] = useState({message:"Connexion…"});
  useEffect(() => {
    let retry, stopped = false;
    function connect() {
      const ws = new WebSocket((location.protocol === "https:" ? "wss://" : "ws://") + location.host);
      socket.current = ws;
      ws.onopen = () => ws.send(JSON.stringify({type:"identify", clientId:localStorage.getItem("clientId")}));
      ws.onclose = event => {
        if (stopped) return;
        if (event.code === 4001) return setScreen({message:"Partie ouverte dans un autre onglet."});
        setScreen({message:"Reconnexion…"});
        retry = setTimeout(connect, 1500);
      };
      ws.onmessage = event => {
        const data = JSON.parse(event.data);
        switch (data.type) {
          case "offline": return setScreen({message:"En attente de l’hôte…"});
          case "needLogin":
            setPlayer(null);
            return setScreen({login:true, message:data.locked ? "Reprends la partie avec ton pseudo" : ""});
          case "nameTaken": return setScreen({login:true, message:"Ce pseudo est déjà connecté."});
          case "cantJoin": return setScreen({login:true, message:"Vérifie ton pseudo et ton réseau."});
          case "restore":
            localStorage.setItem("clientId", data.clientId);
            setPlayer(data.player);
            return setScreen(data.player.personal_state);
          case "wait": case "question": case "selection": setScreen(data);
        }
      };
    }
    connect();
    return () => { stopped = true; clearTimeout(retry); socket.current?.close(); };
  }, []);
  function send(data) {
    if (socket.current?.readyState !== WebSocket.OPEN) return false;
    socket.current.send(JSON.stringify(data));
    return true;
  }
  return {player, screen, send};
}

function KeepAwake() {
  const [enabled, setEnabled] = useState(false);
  const [failed, setFailed] = useState(false);
  const active = useRef(null);
  const requested = useRef(false);
  async function enable() {
    requested.current = true;
    setFailed(false);
    try {
      let lock;
      if (navigator.wakeLock) {
        lock = await navigator.wakeLock.request("screen");
        lock.addEventListener("release", () => {
          if (active.current !== lock) return;
          active.current = null;
          setEnabled(false);
          if (!document.hidden && requested.current) setFailed(true);
        });
      } else {
        const video = new NoSleep();
        await video.enable();
        lock = {release: () => video.disable()};
      }
      if (!requested.current || document.hidden) return lock.release();
      active.current?.release();
      active.current = lock;
      setEnabled(true);
    } catch {
      setEnabled(false);
      setFailed(true);
    }
  }
  function release() {
    const lock = active.current;
    active.current = null;
    lock?.release();
    setEnabled(false);
  }
  useEffect(() => {
    function visibility() {
      if (document.hidden) release();
      else if (requested.current) enable();
    }
    document.addEventListener("visibilitychange", visibility);
    return () => {
      requested.current = false;
      release();
      document.removeEventListener("visibilitychange", visibility);
    };
  }, []);
  return <footer>
    <button role="switch" aria-checked={enabled} onClick={() => {
      if (enabled) { requested.current = false; release(); }
      else enable();
    }}>Garder l’écran allumé <i/></button>
    {failed && <small role="status">Maintien de l’écran indisponible. Réessaie.</small>}
  </footer>;
}

function Logo() {
  return <header>
    <svg viewBox="0 0 160 115" aria-hidden="true">
      <g fill="#ffd688"><path d="M18 46l3 10 9 3-9 3-3 10-3-10-9-3 9-3zM132 11l2 7 7 2-7 2-2 7-2-7-7-2 7-2z"/>
      <path d="M129 64v21a6 5 0 1 1-4-5V60l20-5v22a6 5 0 1 1-4-5V61z"/></g>
      <g transform="rotate(-12 78 65)">
      <path d="M43 66C43 3 113 9 113 66" stroke="#fff1d6" strokeWidth="9" fill="none"/>
      <path d="M41 46Q43 10 70 6Q93 2 115 32L97 26L104 46Z" fill="#ea4949"/>
      <path d="M65 31Q79 10 98 22L105 39Z" fill="#bb283b"/>
      <rect x="36" y="33" width="78" height="17" rx="8" fill="#fff7e4"/>
      <circle cx="116" cy="33" r="10" fill="#fff7e4"/>
      <path d="M43 83V64Q43 43 78 43Q113 43 113 64V83" fill="none" stroke="#f7ca76" strokeWidth="6"/>
      {[34,99].map(x=><g key={x}><rect x={x} y="66" width="23" height="36" rx="11" fill="#f9c269"/><rect x={x+5} y="63" width="14" height="42" rx="7" fill="#fff7e4"/></g>)}
      <path d="M81 63v20a8 6 0 1 1-5-6V59l15 4v6z" fill="#fff7e4"/>
      </g>
    </svg>
    <h1>Blind Test</h1><div>Édition de Noël</div>
  </header>;
}

function Join({screen,send}) {
  const [avatar, choose] = useState(3);
  const [name, rename] = useState("");
  return <form onSubmit={event=>{
    event.preventDefault();
    if (screen.login) send({type:"join", player:name.trim() || "Anonyme", icone:avatar});
  }}>
    <div className="picker">
      {[-1,1].map(step=><button key={step} type="button" aria-label={step<0?"Avatar précédent":"Avatar suivant"}
        onClick={()=>choose((avatar+step+avatars.length)%avatars.length)}>{step<0?"‹":"›"}</button>)}
      <span aria-live="polite">{avatars[avatar]}</span>
    </div>
    <input aria-label="Ton pseudo" placeholder="Ton pseudo" autoComplete="nickname" maxLength={24}
      value={name} onChange={e=>rename(e.target.value)}/>
    <button className="join" disabled={!screen.login}>{screen.login?"Rejoindre la partie":screen.message}</button>
    {screen.login && screen.message && <small role="status">{screen.message}</small>}
  </form>;
}

function Round({screen,send}) {
  const [choice, select] = useState(null);
  const min = screen.min ?? 0;
  const max = screen.mode === "slider" ? min + (screen.numChoices ?? screen.value) - 1 : 10;
  const [value, change] = useState(Math.floor((min + max) / 2));
  const [text, edit] = useState("");
  const submit = answer => {
    if (choice === null && send({type:"answer", questionId:screen.questionId, answer})) select(answer);
  };
  const writing = screen.mode === "write";
  const detail = screen.detail;
  if (screen.mode === "bonus") {
    const labels = ["Sans bonus", "Tout juste", "50/50"];
    const rules = ["Garde tes bonus pour plus tard", "Tout correct : +2 000 pts. Une erreur ou un oubli : −2 000 pts.",
      "Deux choix sur les QCM. Tu gagnes 60 % des points de la manche."];
    if (choice !== null) return <h2 role="status">Choix enregistré : {labels[choice]}</h2>;
    return <div className="bonus">
      <h2>{detail.theme}</h2>
      {labels.map((label,i) => <button key={i} disabled={!detail.allowed.includes(i)} onClick={()=>submit(i)}>
        {label}<small>{detail.allowed.includes(i) ? rules[i] : "Déjà utilisé"}</small>
      </button>)}
    </div>;
  }
  if (writing || screen.mode === "slider") {
    if (choice !== null) return <h2 role="status">{writing ? "Indice envoyé !" : "Réponse envoyée !"}</h2>;
    return <form className="scale" onSubmit={e=>{
      e.preventDefault();
      submit(writing ? text.trim() : value);
    }}>
      <strong>{writing && detail?.total ? `Indice ${detail.number}/${detail.total} · ` : ""}{detail?.subject ?? "Choisis un nombre"}</strong>
      {detail?.clue && <div>{detail.author} : « {detail.clue} »</div>}
      <div className="limits"><span>{min} {detail?.low}</span><span>{detail?.high} {max}</span></div>
      {writing ? <>
        <b>Ta valeur secrète : {detail.target}/10</b>
        <input aria-label="Ton indice" placeholder="Ton exemple, sans le nombre" autoComplete="off"
          maxLength={80} value={text} onChange={e=>edit(e.target.value)}/>
      </> : <>
        <output>{value}</output>
        <input type="range" min={min} max={max} step="1" aria-label="Valeur estimée"
          value={value} onChange={e=>change(Number(e.target.value))}/>
      </>}
      <button className="join" disabled={writing && !text.trim()}>{writing ? "Envoyer mon indice" : "Valider"}</button>
    </form>;
  }
  const count = screen.numChoices ?? screen.value;
  return <>
    <h2>{screen.type==="selection"?"Choisis le thème":"À toi de jouer !"}</h2>
    <div className="answers">{(detail?.allowed ?? Array.from({length:count},(_,i)=>i)).map(index=>
      <button key={index} data-index={index} disabled={choice!==null} aria-pressed={choice===index}
        onClick={()=>submit(index)}>{screen.mode==="vf" ? ["Vrai","Faux"][index] : "ABCD"[index]}</button>)}</div>
  </>;
}

function App() {
  const {screen, player, send} = useGame();
  const playing = ["question","selection"].includes(screen.type);
  return <main>
    <div className="snow" aria-hidden="true">{Array.from({length:65},(_,i)=>
      <b key={i} style={{left:(i*83.7)%100+"%",top:(i*i*3.73)%100+"%",fontSize: i%9? 9+i%10:22}}>{i%9?"·":"✧"}</b>)}</div>
    <section className={playing?"playing":""}>
      {!playing && <Logo/>}
      {!player ? <Join screen={screen} send={send}/> : <>
        <div className="identity">{avatars[player.icone]} {player.name}</div>
        {playing ? <Round key={screen.questionId} screen={screen} send={send}/> :
          <h2 role="status">{screen.message || "En attente de la suite…"}</h2>}
      </>}
      <KeepAwake/>
    </section>
  </main>;
}
createRoot(document.getElementById("root")).render(<App/>);
