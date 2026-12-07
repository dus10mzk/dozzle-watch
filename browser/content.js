// Dozzle Watch browser add-on: looks at the page you're on, right on your computer.
// Nothing about the page is sent anywhere.
(function () {
  if (window.__dozzleChecked) return;
  window.__dozzleChecked = true;

  var es = (navigator.language || 'en').slice(0, 2) === 'es';
  var W = es ? {
    fakeT: 'Esta página es FALSA.', fakeP: 'Dice que tu computadora tiene virus y que llames a un número. Microsoft y Apple nunca hacen eso. No llames.',
    lookT: 'Este NO es el sitio real de {b}.', lookP: 'La dirección se parece, pero no es. No escribas tu contraseña ni tu tarjeta aquí.',
    supT: 'Cuidado: puede que este no sea el soporte real de {b}.', supP: 'Los estafadores compran anuncios con números de "soporte" falsos. Usa el número del sitio oficial, la app o tu tarjeta.',
    blockT: 'Marcaste este sitio como estafa.', blockP: 'Le dijiste a Dozzle que este sitio intentó engañarte antes. No escribas nada aquí.',
    out: 'Sácame de aquí', stay: 'Entiendo, quedarme', brand: '2MRW VRSE · Dozzle Watch'
  } : {
    fakeT: 'This page is FAKE.', fakeP: 'It says your computer has a virus and to call a number. Microsoft and Apple never do that. Don\'t call.',
    lookT: 'This is NOT the real {b} website.', lookP: 'The address looks close, but it isn\'t theirs. Don\'t type your password or card here.',
    supT: 'Careful: this may not be the real {b} support.', supP: 'Scammers buy ads with fake "support" numbers. Use the number on the official website, app or your card.',
    blockT: 'You marked this site as a scam.', blockP: 'You told Dozzle this site tried to trick you before. Don\'t type anything here.',
    out: 'Get me out', stay: 'I understand, stay', brand: '2MRW VRSE · Dozzle Watch'
  };

  var host = location.hostname.toLowerCase();
  var BRANDS = {
    paypal: ['paypal.com'], amazon: ['amazon.com', 'amazon.co.uk', 'amazon.ca', 'amzn.to'], apple: ['apple.com', 'icloud.com'],
    microsoft: ['microsoft.com', 'live.com', 'office.com', 'outlook.com', 'windows.com', 'bing.com'], netflix: ['netflix.com'],
    usps: ['usps.com'], ups: ['ups.com'], fedex: ['fedex.com'], dhl: ['dhl.com'], irs: ['irs.gov'],
    chase: ['chase.com'], wellsfargo: ['wellsfargo.com'], bankofamerica: ['bankofamerica.com'], citi: ['citi.com', 'citibank.com'],
    coinbase: ['coinbase.com'], robinhood: ['robinhood.com'], venmo: ['venmo.com'], cashapp: ['cash.app'], walmart: ['walmart.com'],
    costco: ['costco.com'], target: ['target.com'], bestbuy: ['bestbuy.com'], ebay: ['ebay.com'], norton: ['norton.com'],
    mcafee: ['mcafee.com'], geeksquad: ['geeksquad.com', 'bestbuy.com'], roku: ['roku.com'], hp: ['hp.com'], canon: ['canon.com', 'usa.canon.com'],
    turbotax: ['turbotax.com', 'intuit.com'], verizon: ['verizon.com'], att: ['att.com'], tmobile: ['t-mobile.com'],
    facebook: ['facebook.com'], instagram: ['instagram.com'], google: ['google.com'], youtube: ['youtube.com'], usaa: ['usaa.com'], navyfederal: ['navyfederal.org']
  };
  function isHost(d) { return host === d || host.slice(-(d.length + 1)) === '.' + d; }
  var legitAny = false;
  for (var b in BRANDS) { if (BRANDS[b].some(isHost)) legitAny = true; }
  if (legitAny) return;   // the real sites themselves are left alone

  function show(level, title, body, kind) {
    if (document.getElementById('dozzle-watch-alert')) return;
    try { if (document.fullscreenElement) document.exitFullscreen(); } catch (e) { }
    var wrap = document.createElement('div');
    wrap.id = 'dozzle-watch-alert';
    var shadow = wrap.attachShadow({ mode: 'closed' });
    var red = level === 'red';
    var style = document.createElement('style');
    style.textContent =
      ':host{all:initial}' +
      '.bg{position:fixed;inset:0;z-index:2147483647;background:' + (red ? 'rgba(20,10,20,.86)' : 'rgba(20,20,30,.55)') + ';display:flex;align-items:center;justify-content:center;font-family:"Segoe UI",system-ui,sans-serif}' +
      '.box{background:#fff;color:#1d2433;max-width:560px;width:calc(100% - 32px);border-radius:24px;overflow:hidden;box-shadow:0 20px 60px rgba(0,0,0,.4)}' +
      '.top{background:' + (red ? '#E5394F' : '#F2B705') + ';color:' + (red ? '#fff' : '#1d2433') + ';display:flex;gap:14px;align-items:center;padding:16px 20px}' +
      '.top img{width:84px;height:84px;background:#fff;border-radius:50%;padding:6px;flex:none}' +
      'h1{font-size:26px;line-height:1.15;margin:0}' +
      'p{font-size:19px;line-height:1.45;margin:18px 20px}' +
      '.btns{display:flex;gap:12px;padding:0 20px 20px;flex-wrap:wrap}' +
      'button{flex:1 1 200px;min-height:60px;border:0;border-radius:16px;font:inherit;font-size:18px;font-weight:800;cursor:pointer}' +
      '.go{background:#E5394F;color:#fff}.stay{background:#eef1f6;color:#1d2433}' +
      '.brand{font-size:12px;color:#5b6472;padding:0 20px 14px}';
    var bg = document.createElement('div'); bg.className = 'bg';
    var box = document.createElement('div'); box.className = 'box'; box.setAttribute('role', 'alertdialog');
    var top = document.createElement('div'); top.className = 'top';
    var img = document.createElement('img'); img.alt = ''; img.src = chrome.runtime.getURL('dozzle.png');
    var h = document.createElement('h1'); h.textContent = title;
    top.appendChild(img); top.appendChild(h);
    var p = document.createElement('p'); p.textContent = body;
    var btns = document.createElement('div'); btns.className = 'btns';
    var go = document.createElement('button'); go.className = 'go'; go.textContent = W.out;
    var stay = document.createElement('button'); stay.className = 'stay'; stay.textContent = W.stay;
    btns.appendChild(go); btns.appendChild(stay);
    var brand = document.createElement('div'); brand.className = 'brand'; brand.textContent = W.brand;
    box.appendChild(top); box.appendChild(p); box.appendChild(btns); box.appendChild(brand);
    bg.appendChild(box); shadow.appendChild(style); shadow.appendChild(bg);
    document.documentElement.appendChild(wrap);
    go.addEventListener('click', function () { chrome.runtime.sendMessage({ type: 'getMeOut' }); });
    stay.addEventListener('click', function () { wrap.remove(); });
    go.focus();
    chrome.runtime.sendMessage({ type: 'flagged', level: level, kind: kind, host: host });
  }

  // What you taught Dozzle in "My Dozzle log": sites you said are safe are left alone,
  // sites you said are scams get a warning right away. Both lists stay on this computer.
  function onList(list) { return (list || []).indexOf(host) >= 0; }
  chrome.storage.local.get({ allowSites: [], blockSites: [] }, function (taught) {
    if (onList(taught.allowSites)) return;
    if (onList(taught.blockSites)) { show('red', W.blockT, W.blockP, 'blocked'); return; }
    check();
  });

  function check() {
    // 1. Look-alike addresses (paypal-secure-login.com, xn-- tricks)
    var tokens = host.split(/[.-]/);
    if (host.indexOf('xn--') >= 0) {
      show('red', W.lookT.replace('{b}', es ? 'esta empresa' : 'this company'), W.lookP, 'lookalike'); return;
    }
    var risky = /login|log-in|signin|sign-in|secure|verify|verification|account|update|billing|refund|wallet|recover|support|unlock|confirm|redeliver|tracking|claim|reward/i.test(host) ||
      /\.(top|xyz|zip|mov|click|icu|buzz|rest|cam|sbs|cfd|live|info|online|site|support|vip|lol|monster|quest|cyou|bond|win|loan)$/i.test(host);
    for (var brand in BRANDS) {
      if (tokens.indexOf(brand) >= 0 && risky) { show('red', W.lookT.replace('{b}', brand.toUpperCase()), W.lookP, 'lookalike'); return; }
    }

    // 2. Fake virus / tech-support pages
    function scan() {
      var text = ((document.title || '') + ' ' + (document.body ? document.body.innerText : '')).slice(0, 30000);
      var phone = /(\+?1[\s.-]?)?\(?\b(8(00|33|44|55|66|77|88))\)?[\s.-]?\d{3}[\s.-]?\d{4}\b|\(?\b\d{3}\)?[\s.-]\d{3}[\s.-]\d{4}\b/.test(text);
      var scare = 0;
      [/virus|trojan|spyware|malware|zeus/i, /infected|compromised|hacked/i, /do not (shut ?down|restart|close|turn off)|don'?t (shut ?down|restart|close)/i,
       /(call|contact) (microsoft|apple|windows|support|technician|help ?desk)|windows (defender )?(security|support)|microsoft support/i,
       /(computer|pc|device|system|access) (has been |is )?(locked|blocked|suspended)/i, /error (code|#)\s*[a-z0-9#-]+/i, /firewall|security alert|critical alert/i,
       /no ?tocar|virus|infectad|llame? (a|al) (soporte|microsoft)/i].forEach(function (re) { if (re.test(text)) scare++; });
      if (phone && scare >= 3) { show('red', W.fakeT, W.fakeP, 'fake'); return true; }
      // fake brand support pages ("Canon printer support - call 1-8xx")
      var supportBrand = null;
      if (phone && /support|help ?line|customer service|technical|driver|setup|activate|activation|soporte/i.test(text)) {
        for (var b2 in BRANDS) {
          if (new RegExp('\\b' + b2 + '\\b', 'i').test(text) && /support|setup|driver|activation|soporte/i.test(document.title + ' ' + text.slice(0, 2000))) { supportBrand = b2; break; }
        }
        if (supportBrand && /(call|dial|llame|llama)/i.test(text)) { show('yellow', W.supT.replace('{b}', supportBrand.toUpperCase()), W.supP, 'support'); return true; }
      }
      return false;
    }
    if (!scan()) { setTimeout(scan, 2500); }
  }
})();
