var es = (navigator.language || 'en').slice(0, 2) === 'es';
var items = es ? ['Esa página era falsa. No llames a ningún número que mostraba.', 'Si llamaste o les diste acceso a tu computadora, apaga el Wi-Fi y llama a alguien de confianza.', 'Si diste datos del banco o tarjeta, llama a tu banco con el número de tu tarjeta.', 'Cuando abras el navegador otra vez, si ofrece restaurar páginas, elige No.']
  : ['That page was fake. Don\'t call any number it showed.', 'If you called them or let them on your computer, turn off the Wi-Fi and call someone you trust.', 'If you gave bank or card details, call your bank using the number on your card.', 'If your browser offers to restore pages later, choose No.'];
if (es) { document.getElementById('t').textContent = 'Estás a salvo. Esa página se cerró.'; document.documentElement.lang = 'es'; }
document.getElementById('l').innerHTML = items.map(function (x) { return '<li></li>'; }).join('');
document.querySelectorAll('#l li').forEach(function (li, i) { li.textContent = items[i]; });
document.getElementById('f').textContent = '2MRW VRSE · Dozzle Watch';
