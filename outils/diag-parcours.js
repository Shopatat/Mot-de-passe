// Parcours automatique du jeu dans le simulateur : trace les sons joués et les erreurs.
// Injecté seulement dans la copie compilée pour le simulateur (workflow « Diagnostic iPhone »).
(function(){
  const t0 = Date.now();
  const log = (...a) => console.log('DIAG ' + ((Date.now() - t0) / 1000).toFixed(1) + 's ' + a.map(x => typeof x === 'string' ? x : JSON.stringify(x)).join(' '));
  const court = u => String(u || '').split('/').pop().slice(0, 40);
  window.addEventListener('error', e => log('ERREUR', e.message, court(e.filename) + ':' + e.lineno));
  window.addEventListener('unhandledrejection', e => log('PROMESSE REJETÉE', String(e.reason && (e.reason.stack || e.reason))));
  ['error', 'warn'].forEach(k => { const o = console[k].bind(console); console[k] = (...a) => { log('console.' + k, a.map(String).join(' ')); o(...a); }; });
  const AC = window.AudioContext || window.webkitAudioContext;
  if(AC){
    const dec = AC.prototype.decodeAudioData;
    AC.prototype.decodeAudioData = function(buf, ...r){
      const n = buf && buf.byteLength;
      return dec.call(this, buf, ...r).then(b => { log('décodé', n + ' o →', b.duration.toFixed(1) + ' s'); return b; }, e => { log('DÉCODAGE RATÉ', n + ' o', String(e)); throw e; });
    };
    const res = AC.prototype.resume;
    AC.prototype.resume = function(){ const p = res.call(this); p.then(() => log('contexte', this.state), e => log('RESUME RATÉ', String(e))); return p; };
  }
  const start = AudioBufferSourceNode.prototype.start;
  AudioBufferSourceNode.prototype.start = function(...a){ log('▶ buffer', (this.buffer ? this.buffer.duration.toFixed(1) + ' s' : '?'), 'boucle=' + this.loop, 'ctx=' + this.context.state); return start.apply(this, a); };
  const play = HTMLMediaElement.prototype.play;
  HTMLMediaElement.prototype.play = function(){ const src = court(this.currentSrc || this.src); const p = play.call(this); log('▶ <audio>', src); if(p) p.catch(e => log('<audio> REFUSÉ', src, String(e))); return p; };
  const nf = window.fetch;
  window.fetch = function(u, o){ const nom = court(u && u.url || u); return nf.call(this, u, o).then(r => { if(!r.ok) log('fetch pas ok', nom, r.status, r.type); return r; }, e => { log('FETCH REJETÉ', nom, String(e)); throw e; }); };

  const attendre = ms => new Promise(r => setTimeout(r, ms));
  const toucher = async (sel, nom) => {
    const el = document.querySelector(sel);
    if(!el){ log('introuvable', sel); return false; }
    const vis = visible(el);
    log('touche', nom || sel, vis ? '' : '(caché)');
    ['pointerdown', 'touchstart', 'pointerup', 'touchend'].forEach(t => { try { el.dispatchEvent(new Event(t, { bubbles: true })); } catch(e){} });
    el.click();
    await attendre(1500);
    return true;
  };
  const visible = el => !!el && el.getClientRects().length > 0 && getComputedStyle(el).visibility !== 'hidden';
  const ecran = () => { const s = document.querySelector('.screen.active'); return s ? s.id : '?'; };
  window.addEventListener('load', async () => {
    for(let i = 0; i < 40 && !document.querySelector('#boot-play.shown'); i++) await attendre(500);
    log('écran de chargement fini, bouton Jouer visible :', !!document.querySelector('#boot-play.shown'));
    await toucher('#boot-play', 'Jouer');
    await attendre(4000);
    log('écran', ecran());
    await toucher('#btn-start-game', 'Lancer la partie');
    log('écran', ecran());
    const visibles = [...document.querySelectorAll('button')].filter(b => visible(b)).map(b => b.id || b.textContent.trim().slice(0, 20));
    log('boutons visibles', visibles.slice(0, 25));
    for(const id of ['#btn-first-giver-random', '#btn-ready', '#btn-first-giver-random', '#btn-ready', '#btn-correct', '#btn-correct', '#btn-not-found', '#btn-next-turn']){
      if(visible(document.querySelector(id))){ await toucher(id); await attendre(2500); log('écran', ecran()); }
    }
    await attendre(5000);
    log('écran écoute allumé (iOS) :', JSON.stringify(window.__ecranAllume || null), 'wakeLock remplacé :', !!(navigator.wakeLock && !String(navigator.wakeLock.request).includes('native')), 'sélection :', getComputedStyle(document.body).webkitUserSelect);
    log('FIN PARCOURS');
  });
})();
