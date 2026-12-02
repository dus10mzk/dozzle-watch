// Dozzle Watch add-on background: closes scam tabs, pauses remote-control downloads,
// and keeps a private count on this computer only.
var REMOTE = /anydesk|teamviewer|ultraviewer|rustdesk|screenconnect|connectwise|quickassist|supremo|awesun|splashtop|logmein|isllight|remotepc|zohoassist|za_connect|aeroadmin|ammyy|litemanager|getscreen|hoptodesk|dwagent|remoteutilities/i;

function bump(key) {
  chrome.storage.local.get({ flagged: 0, rescues: 0, downloads: 0 }, function (c) {
    c[key] = (c[key] || 0) + 1;
    chrome.storage.local.set(c);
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
  if (msg.type === 'flagged') bump('flagged');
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
