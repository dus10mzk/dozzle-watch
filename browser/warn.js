var es = (navigator.language || 'en').slice(0, 2) === 'es';
var id = parseInt(new URLSearchParams(location.search).get('id'), 10);
var W = es ? { t: 'Espera. ¿Alguien te pidió descargar esto?', p1: 'Esta descarga es una app de control remoto. Deja que otra persona vea y controle tu computadora.', p2: 'Si alguien te llamó o te escribió por un virus, un reembolso, tu banco o tu cuenta, es una estafa. Cuelga.', c: 'Cancelar y borrar la descarga', r: 'Conozco a esta persona, continuar', dc: 'Descarga cancelada y borrada. Bien hecho.', dr: 'Descarga reanudada.' }
  : { t: 'Wait. Did someone ask you to download this?', p1: 'This download is a remote-control app. It lets another person see and control your computer.', p2: 'If someone called or messaged you about a virus, a refund, your bank or your account, it\'s a scam. Hang up.', c: 'Cancel and delete the download', r: 'I know this person - continue', dc: 'Download cancelled and deleted. Good call.', dr: 'Download resumed.' };
if (es) document.documentElement.lang = 'es';
document.getElementById('t').textContent = W.t; document.getElementById('p1').textContent = W.p1; document.getElementById('p2').textContent = W.p2;
document.getElementById('cancel').textContent = W.c; document.getElementById('resume').textContent = W.r;
document.getElementById('cancel').onclick = function () {
  chrome.downloads.search({ id: id }, function (items) {
    var it = items && items[0];
    var finish = function () { chrome.downloads.erase({ id: id }, function () { document.getElementById('done').textContent = W.dc; }); };
    if (it && it.state === 'complete' && it.exists) { chrome.downloads.removeFile(id, finish); }
    else { chrome.downloads.cancel(id, finish); }
  });
};
document.getElementById('resume').onclick = function () { chrome.downloads.resume(id, function () { document.getElementById('done').textContent = W.dr; }); };
