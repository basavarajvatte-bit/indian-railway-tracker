/// The JavaScript injected into the official IRCTC charts page to record what
/// the page itself sends, so we can learn the real request shape instead of
/// guessing it.
///
/// Redaction happens inside the page, before anything reaches Dart:
///   * only allowlisted chart paths are recorded
///   * query and body FIELD NAMES are kept; values only for train number, date
///     and station codes
///   * header NAMES only, never header values, cookies or tokens
///   * response FIELD NAMES and array counts only, never response values
class CaptureScript {
  const CaptureScript._();

  static const String source = r'''
(function () {
  if (window.__railpathCaptureInstalled) { return 'already installed'; }
  window.__railpathCaptureInstalled = true;
  window.__railpathCapture = [];

  var ALLOWED = ['/online-charts', '/bin/traincomposition', '/bin/coachcomposition',
                 '/bin/vacantberth', '/bin/gett rainschedule'.replace(' ', '')];
  var FORBIDDEN = ['booking', 'payment', 'captcha', 'otp', 'login', 'signin',
                   'refund', 'cancel', 'wallet', 'upi'];
  var KEEP_VALUES = ['trainno', 'trainnumber', 'train', 'journeydate', 'date',
                     'from', 'to', 'fromstation', 'tostation', 'boarding',
                     'destination', 'station', 'stationcode', 'journey'];

  function allowed(path) {
    var p = (path || '').toLowerCase();
    for (var i = 0; i < FORBIDDEN.length; i++) {
      if (p.indexOf(FORBIDDEN[i]) !== -1) { return false; }
    }
    for (var j = 0; j < ALLOWED.length; j++) {
      if (p.indexOf(ALLOWED[j]) !== -1) { return true; }
    }
    return false;
  }

  function keepValue(key) {
    var k = (key || '').toLowerCase();
    for (var i = 0; i < KEEP_VALUES.length; i++) {
      if (k === KEEP_VALUES[i] || k.indexOf(KEEP_VALUES[i]) !== -1) { return true; }
    }
    return false;
  }

  function headerNames(init) {
    try {
      if (!init || !init.headers) { return []; }
      if (typeof init.headers.forEach === 'function' && !Array.isArray(init.headers)) {
        var names = [];
        init.headers.forEach(function (v, k) { names.push(String(k)); });
        return names;
      }
      if (Array.isArray(init.headers)) {
        return init.headers.map(function (pair) { return String(pair[0]); });
      }
      return Object.keys(init.headers);
    } catch (e) { return []; }
  }

  function bodyShape(body) {
    var keys = [], values = {};
    try {
      var text = null;
      if (typeof body === 'string') { text = body; }
      else if (body && typeof body === 'object' && !(body instanceof FormData)) {
        keys = Object.keys(body);
        keys.forEach(function (k) { if (keepValue(k)) { values[k] = String(body[k]).slice(0, 40); } });
        return { keys: keys, values: values };
      }
      if (text) {
        var parsed = JSON.parse(text);
        keys = Object.keys(parsed);
        keys.forEach(function (k) {
          if (keepValue(k)) { values[k] = String(parsed[k]).slice(0, 40); }
        });
      }
    } catch (e) { /* not JSON, keep names only */ }
    return { keys: keys, values: values };
  }

  // Field NAMES at every level, never values. Arrays are followed through their
  // first item only, so "bdd[0].bsd[0].berthNo" style names come out without
  // walking thousands of records.
  // Values are read ONLY for these fields, and never for a personal one.
  var VALUE_KEYS = ['berthno', 'berthnumber', 'berthtype', 'berthstatus',
                    'occupied', 'occupancy', 'isoccupied', 'available',
                    'boardingstation', 'destinationstation', 'fromstation',
                    'tostation', 'class', 'cls', 'classcode', 'quota', 'remotestation'];
  var PERSONAL = ['name', 'age', 'gender', 'sex', 'pnr', 'mobile', 'phone',
                  'email', 'address', 'passenger', 'dob', 'aadhaar'];

  function isPersonalKey(key) {
    var k = (key || '').toLowerCase();
    for (var i = 0; i < PERSONAL.length; i++) {
      if (k.indexOf(PERSONAL[i]) !== -1) { return true; }
    }
    return false;
  }

  function valueKeyAllowed(key) {
    if (isPersonalKey(key)) { return false; }
    var k = (key || '').toLowerCase();
    for (var i = 0; i < VALUE_KEYS.length; i++) {
      if (k.indexOf(VALUE_KEYS[i]) !== -1) { return true; }
    }
    return false;
  }

  // Distinct values with counts, at most 20 per field.
  function collectValues(node, prefix, depth, out) {
    if (depth > 5) { return; }
    if (Array.isArray(node)) {
      for (var i = 0; i < node.length && i < 40; i++) {
        collectValues(node[i], prefix, depth + 1, out);
      }
      return;
    }
    if (!node || typeof node !== 'object') { return; }
    Object.keys(node).forEach(function (k) {
      var path = prefix ? prefix + '.' + k : k;
      var value = node[k];
      if (valueKeyAllowed(k) && (typeof value === 'string' ||
          typeof value === 'number' || typeof value === 'boolean')) {
        var bucket = out[path] || (out[path] = {});
        if (Object.keys(bucket).length < 20 || bucket.hasOwnProperty(String(value))) {
          var key = String(value).slice(0, 40);
          bucket[key] = (bucket[key] || 0) + 1;
        }
      } else if (value && typeof value === 'object') {
        collectValues(value, path, depth + 1, out);
      }
    });
  }

  function collectPaths(node, prefix, depth, out) {
    if (depth > 5 || out.length >= 120) { return; }
    if (Array.isArray(node)) {
      if (node.length > 0) { collectPaths(node[0], prefix + '[0]', depth + 1, out); }
      return;
    }
    if (node && typeof node === 'object') {
      Object.keys(node).forEach(function (k) {
        var path = prefix ? prefix + '.' + k : k;
        if (out.indexOf(path) === -1) { out.push(path); }
        collectPaths(node[k], path, depth + 1, out);
      });
    }
  }

  function responseShape(text) {
    var keys = [], counts = {}, paths = [], values = {};
    try {
      var parsed = JSON.parse(text);
      keys = Object.keys(parsed);
      keys.forEach(function (k) {
        if (Array.isArray(parsed[k])) { counts[k] = parsed[k].length; }
      });
      collectPaths(parsed, '', 0, paths);
      collectValues(parsed, '', 0, values);
    } catch (e) { /* HTML or plain text */ }
    return { keys: keys, counts: counts, paths: paths, values: values };
  }

  function recordError(method, url, init, error) {
    try {
      var u = new URL(url, location.origin);
      if (!allowed(u.pathname)) { return; }
      window.__railpathCapture.push({
        method: String(method || 'GET').toUpperCase(),
        path: u.pathname,
        qKeys: [], qVals: {}, bKeys: [], bVals: {}, hNames: [],
        status: 0,
        rKeys: [], rCounts: {}, rPaths: [],
        // The kind of failure only: never a message, which can carry a URL.
        errName: (error && error.name) ? String(error.name) : 'Error',
        online: (typeof navigator !== 'undefined') ? !!navigator.onLine : null
      });
    } catch (e) { /* ignore */ }
  }

  function record(method, url, init, status, text) {
    try {
      var u = new URL(url, location.origin);
      if (!allowed(u.pathname)) { return; }
      var qKeys = [], qValues = {};
      u.searchParams.forEach(function (v, k) {
        qKeys.push(k);
        if (keepValue(k)) { qValues[k] = String(v).slice(0, 40); }
      });
      var body = bodyShape(init && init.body);
      var resp = responseShape(text);
      window.__railpathCapture.push({
        method: String(method || 'GET').toUpperCase(),
        path: u.pathname,
        qKeys: qKeys,
        qVals: qValues,
        bKeys: body.keys,
        bVals: body.values,
        hNames: headerNames(init),
        status: status || 0,
        rKeys: resp.keys,
        rCounts: resp.counts,
        rPaths: resp.paths,
        rVals: resp.values
      });
      if (window.__railpathCapture.length > 60) { window.__railpathCapture.shift(); }
    } catch (e) { /* never break the page */ }
  }

  var originalFetch = window.fetch;
  window.fetch = function (input, init) {
    var url = (typeof input === 'string') ? input : (input && input.url);
    var method = (init && init.method) || (input && input.method) || 'GET';
    return originalFetch.apply(this, arguments).catch(function (error) {
      recordError(method, url, init, error);
      throw error;
    }).then(function (response) {
      try {
        response.clone().text().then(function (text) {
          record(method, url, init, response.status, text);
        });
      } catch (e) { record(method, url, init, response.status, ''); }
      return response;
    });
  };

  var originalOpen = XMLHttpRequest.prototype.open;
  var originalSend = XMLHttpRequest.prototype.send;
  XMLHttpRequest.prototype.open = function (method, url) {
    this.__railpath = { method: method, url: url };
    return originalOpen.apply(this, arguments);
  };
  XMLHttpRequest.prototype.send = function (body) {
    var self = this;
    this.addEventListener('loadend', function () {
      try {
        record(self.__railpath.method, self.__railpath.url, { body: body },
               self.status, self.responseText || '');
      } catch (e) { /* ignore */ }
    });
    return originalSend.apply(this, arguments);
  };

  return 'installed';
})();
''';
}
