// My Dozzle log: everything the add-on warned about, kept only on this computer.
// You mark each one "Real scam" or "False alarm", and Dozzle learns from it:
// false alarms go on your "sites I trust" list, real scams go on your "scam sites" list.
var es = (navigator.language || 'en').slice(0, 2) === 'es';
var W = es ? {
  t: 'Mi registro de Dozzle',
  intro: 'Aquí está todo lo que Dozzle te avisó. Dile a Dozzle si cada uno fue una estafa de verdad o una falsa alarma. Así aprende. Esta lista se queda en tu computadora.',
  warn: 'Solo toca "Falsa alarma" si TÚ sabes que el sitio es seguro. Si alguien por teléfono te dice que lo toques, es una estafa. Cuelga.',
  read: '🔊 Léemelo', sum: 'Dozzle te avisó {n} veces. Marcaste {s} como estafa y {o} como falsa alarma. Faltan {q} por marcar.',
  empty: 'Todavía no hay nada aquí. Cuando Dozzle te avise de algo, lo verás en esta lista.',
  kinds: { fake: 'Una página falsa de virus', lookalike: 'Un sitio que imita a otro', support: 'Un posible número de soporte falso', download: 'Una descarga de control remoto', blocked: 'Un sitio que marcaste como estafa', page: 'Una página peligrosa' },
  site: 'Sitio: ', noSite: 'sitio desconocido', scam: 'Estafa de verdad', ok: 'Falsa alarma', change: 'Cambiar mi respuesta',
  saidScam: 'Dijiste: estafa de verdad. Dozzle te avisará si vuelves a este sitio.', saidOk: 'Dijiste: falsa alarma. Dozzle ya no te avisará en este sitio.',
  saidScamDl: 'Dijiste: estafa de verdad.', saidOkDl: 'Dijiste: falsa alarma. (Las descargas de control remoto siempre se pausan, para cuidarte.)',
  learnT: 'Lo que Dozzle aprendió', learnP: 'Puedes quitar cualquier sitio de estas listas cuando quieras.',
  trustT: 'Sitios en los que confío (sin avisos)', blockT: 'Sitios que marqué como estafa', none: 'Ninguno todavía.', remove: 'Quitar',
  keepT: 'Tu registro', save: 'Guardar una copia', clear: 'Borrar mi registro', clear2: 'Toca otra vez para borrar todo', cleared: 'Tu registro está borrado.',
  priv: 'Dozzle guarda solo el nombre del sitio y la hora. Nada se envía a ningún lado. Tú decides si compartes una copia y con quién.',
  file: 'mi-registro-dozzle.txt'
} : {
  t: 'My Dozzle log',
  intro: 'Here is everything Dozzle warned you about. Tell Dozzle if each one was a real scam or a false alarm. That is how it learns. This list stays on your computer.',
  warn: 'Only press "False alarm" if YOU know the site is safe. If someone on the phone tells you to press it, that is a scam. Hang up.',
  read: '🔊 Read it to me', sum: 'Dozzle warned you {n} times. You marked {s} as real scams and {o} as false alarms. {q} still need an answer.',
  empty: 'Nothing here yet. When Dozzle warns you about something, you will see it in this list.',
  kinds: { fake: 'A fake virus page', lookalike: 'A look-alike website', support: 'A possible fake support number', download: 'A remote-control download', blocked: 'A site you marked as a scam', page: 'A risky page' },
  site: 'Site: ', noSite: 'unknown site', scam: 'Real scam', ok: 'False alarm', change: 'Change my answer',
  saidScam: 'You said: real scam. Dozzle will warn you if you go back to this site.', saidOk: 'You said: false alarm. Dozzle will not warn you on this site anymore.',
  saidScamDl: 'You said: real scam.', saidOkDl: 'You said: false alarm. (Remote-control downloads always get paused, to keep you safe.)',
  learnT: 'What Dozzle learned', learnP: 'You can take any site off these lists at any time.',
  trustT: 'Sites I trust (no warnings)', blockT: 'Sites I marked as scams', none: 'None yet.', remove: 'Remove',
  keepT: 'Your log', save: 'Save a copy', clear: 'Clear my log', clear2: 'Press again to clear everything', cleared: 'Your log is cleared.',
  priv: 'Dozzle keeps only the site name and the time. Nothing is sent anywhere. You decide if you share a copy, and with whom.',
  file: 'my-dozzle-log.txt'
};
if (es) document.documentElement.lang = 'es';
['t', 'intro', 'warn', 'read', 'learnT', 'learnP', 'trustT', 'blockT', 'keepT', 'save', 'clear', 'priv'].forEach(function (k) { document.getElementById(k).textContent = W[k]; });

var data = { log: [], allowSites: [], blockSites: [] };
function el(tag, cls, text) { var e = document.createElement(tag); if (cls) e.className = cls; if (text != null) e.textContent = text; return e; }
function when(t) { return new Date(t).toLocaleString(es ? 'es' : undefined, { dateStyle: 'medium', timeStyle: 'short' }); }
function what(e) { var w = W.kinds[e.kind] || W.kinds.page; return e.app ? w + ' (' + e.app + ')' : w; }
function without(list, x) { return (list || []).filter(function (y) { return y !== x; }); }
function save() { chrome.storage.local.set({ log: data.log, allowSites: data.allowSites, blockSites: data.blockSites }, render); }

function mark(id, verdict) {
  data.log.forEach(function (e) {
    if (e.id !== id) return;
    e.verdict = verdict;
    if (!e.host || e.kind === 'download') return;   // downloads are always paused; only sites are learned
    data.allowSites = without(data.allowSites, e.host);
    data.blockSites = without(data.blockSites, e.host);
    if (verdict === 'ok') data.allowSites.push(e.host);
    if (verdict === 'scam') data.blockSites.push(e.host);
  });
  save();
}

function render() {
  var list = document.getElementById('list'); list.textContent = '';
  var s = 0, o = 0, q = 0;
  data.log.forEach(function (e) { if (e.verdict === 'scam') s++; else if (e.verdict === 'ok') o++; else q++; });
  document.getElementById('sum').textContent = W.sum.replace('{n}', data.log.length).replace('{s}', s).replace('{o}', o).replace('{q}', q);
  if (!data.log.length) list.appendChild(el('p', '', W.empty));
  data.log.forEach(function (e) {
    var box = el('div', 'entry');
    box.appendChild(el('div', 'small', when(e.t)));
    box.appendChild(el('div', 'what', what(e)));
    box.appendChild(el('div', 'site', W.site + (e.host || W.noSite)));
    var dl = e.kind === 'download' || !e.host;
    if (e.verdict) {
      var said = e.verdict === 'scam' ? (dl ? W.saidScamDl : W.saidScam) : (dl ? W.saidOkDl : W.saidOk);
      box.appendChild(el('div', 'ans ' + e.verdict, said));
      var ch = el('button', 'gray-b', W.change);
      ch.onclick = function () { mark(e.id, ''); };
      box.appendChild(ch);
    } else {
      var two = el('div', 'two');
      var b1 = el('button', 'red-b', W.scam); b1.onclick = function () { mark(e.id, 'scam'); };
      var b2 = el('button', 'gray-b', W.ok); b2.onclick = function () { mark(e.id, 'ok'); };
      two.appendChild(b1); two.appendChild(b2); box.appendChild(two);
    }
    list.appendChild(box);
  });
  siteList('trust', 'allowSites');
  siteList('block', 'blockSites');
}

function siteList(id, key) {
  var box = document.getElementById(id); box.textContent = '';
  if (!data[key].length) { box.appendChild(el('p', 'small', W.none)); return; }
  data[key].forEach(function (h) {
    var row = el('div', 'site-row'); row.appendChild(el('span', '', h));
    var b = el('button', 'gray-b', W.remove);
    b.onclick = function () { data[key] = without(data[key], h); save(); };
    row.appendChild(b); box.appendChild(row);
  });
}

document.getElementById('read').onclick = function () {
  try {
    speechSynthesis.cancel();
    var text = [W.t, W.intro, W.warn, document.getElementById('sum').textContent];
    data.log.slice(0, 5).forEach(function (e) { text.push(what(e) + '. ' + W.site + (e.host || W.noSite) + '.'); });
    var u = new SpeechSynthesisUtterance(text.join(' '));
    u.lang = es ? 'es-ES' : 'en-US'; u.rate = 0.9;
    speechSynthesis.speak(u);
  } catch (err) { }
};

document.getElementById('save').onclick = function () {
  var lines = [W.t, ''];
  data.log.forEach(function (e) {
    var ans = e.verdict === 'scam' ? W.scam : e.verdict === 'ok' ? W.ok : '-';
    lines.push(when(e.t) + ' | ' + what(e) + ' | ' + (e.host || W.noSite) + ' | ' + ans);
  });
  lines.push('', W.trustT + ': ' + (data.allowSites.join(', ') || W.none), W.blockT + ': ' + (data.blockSites.join(', ') || W.none));
  var a = document.createElement('a');
  a.href = URL.createObjectURL(new Blob([lines.join('\r\n')], { type: 'text/plain' }));
  a.download = W.file; document.body.appendChild(a); a.click(); a.remove();
};

var armed = false;
document.getElementById('clear').onclick = function () {
  var b = document.getElementById('clear');
  if (!armed) { armed = true; b.textContent = W.clear2; setTimeout(function () { armed = false; b.textContent = W.clear; }, 5000); return; }
  armed = false; b.textContent = W.cleared; setTimeout(function () { b.textContent = W.clear; }, 4000);
  data.log = []; save();   // the trusted and scam site lists stay, so Dozzle keeps what it learned
};

chrome.storage.local.get(data, function (c) { data = c; render(); });
chrome.storage.onChanged.addListener(function (ch, area) {
  if (area !== 'local' || !(ch.log || ch.allowSites || ch.blockSites)) return;
  chrome.storage.local.get(data, function (c) { data = c; render(); });
});
