var es = (navigator.language || 'en').slice(0, 2) === 'es';
var W = es ? { out: 'Sácame de esta página', tip: 'Úsalo si una página da miedo, dice que tienes virus o no te deja salir. Atajo: Alt+Shift+X.', log: 'Mi registro de Dozzle', count: 'Dozzle te ha avisado {f} veces, te sacó de {r} páginas y pausó {d} descargas.', priv: 'Todo se queda en tu computadora.' }
  : { out: 'Get me out of this page', tip: 'Use this if a page is scary, says you have a virus, or won\'t let you leave. Shortcut: Alt+Shift+X.', log: 'My Dozzle log', count: 'Dozzle has warned you {f} times, got you out of {r} pages, and paused {d} downloads.', priv: 'Everything stays on your computer.' };
document.getElementById('out').textContent = W.out; document.getElementById('tip').textContent = W.tip; document.getElementById('priv').textContent = W.priv;
document.getElementById('log').textContent = W.log;
document.getElementById('log').onclick = function () { chrome.tabs.create({ url: chrome.runtime.getURL('log.html') }); window.close(); };
document.getElementById('out').onclick = function () { chrome.runtime.sendMessage({ type: 'getMeOutActive' }); window.close(); };
chrome.storage.local.get({ flagged: 0, rescues: 0, downloads: 0 }, function (c) {
  document.getElementById('count').textContent = W.count.replace('{f}', c.flagged).replace('{r}', c.rescues).replace('{d}', c.downloads);
});
