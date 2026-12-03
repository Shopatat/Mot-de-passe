// Diagnostic du chargement des sons dans l'appli (simulateur iOS, workflow « Diagnostic iPhone »).
// Injecté seulement dans la copie compilée pour le simulateur, jamais dans le jeu.
(function(){
  const log = (...a) => console.log('DIAG ' + a.map(x => typeof x === 'string' ? x : JSON.stringify(x)).join(' '));
  const fichiers = ['sounds/music-menu.mp3', 'sounds/sfx-pass.wav', 'sounds/music-qualif.mp3'];
  async function essai(nom, faire, ctx){
    try {
      const r = await faire();
      const info = { status: r.status, ok: r.ok, type: r.type, ct: r.headers && r.headers.get && r.headers.get('content-type') };
      const buf = await r.arrayBuffer();
      info.octets = buf.byteLength;
      try { const b = await ctx.decodeAudioData(buf); info.decode = b.duration.toFixed(1) + ' s'; } catch(e){ info.decode = 'ÉCHEC ' + e; }
      log(nom, info);
    } catch(e){ log(nom, 'REJET ' + e); }
  }
  function xhr(u){ return new Promise(ok => { const x = new XMLHttpRequest(); x.open('GET', u); x.responseType = 'arraybuffer';
    x.onload = () => ok({ status: x.status, octets: x.response ? x.response.byteLength : null }); x.onerror = () => ok('ERREUR'); x.send(); }); }
  window.addEventListener('load', async () => {
    const ctx = new (window.AudioContext || window.webkitAudioContext)();
    log('origine', { href: location.href, origin: location.origin, urlOrigin: new URL('sounds/a.mp3', location.href).origin, ctx: ctx.state, fetchRemplace: !/native code/.test(String(window.fetch)) });
    for(const u of fichiers){
      await essai('brut ' + u, () => fetch(new Request(u)), ctx);
      await essai('jeu ' + u, () => fetch(u), ctx);
      await essai('range ' + u, () => fetch(new Request(u, { headers: { Range: 'bytes=0-' } })), ctx);
      log('xhr ' + u, await xhr(u));
    }
    log('FIN');
  });
})();
