// Dozzle Watch add-on background: closes scam tabs, pauses remote-control downloads,
// and keeps a private count and a private log on this computer only.
// The log keeps only the site name (like "bad-site.top"), never the full address or page text.
var REMOTE = /anydesk|teamviewer|ultraviewer|rustdesk|screenconnect|connectwise|quickassist|supremo|awesun|splashtop|logmein|isllight|remotepc|zohoassist|za_connect|aeroadmin|ammyy|litemanager|getscreen|hoptodesk|dwagent|remoteutilities/i;

function bump(key) {
  chrome.storage.local.get({ flagged: 0, rescues: 0, downloads: 0 }, function (c) {
    c[key] = (c[key] || 0) + 1;
    chrome.storage.local.set(c);
  });
}

// ---------- private log: what Dozzle warned about, so you can mark it ----------
var LOG_MAX = 200;
function addLog(entry) {
  chrome.storage.local.get({ log: [] }, function (c) {
    var log = c.log || [];
    var last = log[0];
    // the same warning on the same site within a minute is one entry, not many
    if (last && last.kind === entry.kind && last.host === entry.host && Date.now() - last.t < 60000) return;
    entry.t = Date.now();
    entry.id = entry.t + '-' + Math.random().toString(36).slice(2, 7);
    entry.verdict = entry.kind === 'blocked' ? 'scam' : '';   // you already told Dozzle this one is a scam
    log.unshift(entry);
    if (log.length > LOG_MAX) log.length = LOG_MAX;
    chrome.storage.local.set({ log: log });
  });
}

function getMeOut(tabId) {
  chrome.tabs.create({ url: chrome.runtime.getURL('safe.html') }, function () {
    if (tabId) chrome.tabs.remove(tabId);
  });
  bump('rescues');
}

chrome.runtime.onMessage.addListener(function (msg, sender) {
  if (msg.type === 'getMeOut') getMeOut(sender.tab && sender.tab.id);
  if (msg.type === 'getMeOutActive') {
    chrome.tabs.query({ active: true, currentWindow: true }, function (tabs) { getMeOut(tabs[0] && tabs[0].id); });
  }
  if (msg.type === 'flagged') {
    bump('flagged');
    addLog({ kind: msg.kind || 'page', level: msg.level || 'red', host: String(msg.host || '').slice(0, 253) });
  }
});

chrome.commands.onCommand.addListener(function (cmd) {
  if (cmd === 'get-me-out') {
    chrome.tabs.query({ active: true, currentWindow: true }, function (tabs) { getMeOut(tabs[0] && tabs[0].id); });
  }
});

var warned = {};
function checkDownload(item) {
  if (warned[item.id]) return;
  var name = (item.filename || '') + ' ' + (item.url || '') + ' ' + (item.finalUrl || '');
  if (!REMOTE.test(name)) return;
  warned[item.id] = true;
  var host = '';
  try { host = new URL(item.finalUrl || item.url).hostname; } catch (e) { }
  var app = (name.match(REMOTE) || [''])[0].toLowerCase();
  addLog({ kind: 'download', level: 'red', host: host, app: app });
  chrome.downloads.pause(item.id, function () {
    chrome.tabs.create({ url: chrome.runtime.getURL('warn.html') + '?id=' + item.id });
  });
  bump('downloads');
}
chrome.downloads.onCreated.addListener(checkDownload);
chrome.downloads.onChanged.addListener(function (delta) {
  if (delta.filename && delta.filename.current) {
    chrome.downloads.search({ id: delta.id }, function (items) { if (items && items[0]) checkDownload(items[0]); });
  }
});
