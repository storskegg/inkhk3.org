// CloudFront Function (cloudfront-js-2.0), viewer-request.
// www.djedworks.com gets a 302 to https://djedworks.com + the same path + the same query string.
// Every other request passes through unchanged. The target host is the constant below; it is never
// built from the request. 302 with no-store while the move settles; a 301 would stay in browser caches.

var CANONICAL = 'https://djedworks.com';

function safePath(uri) {
  var path = typeof uri === 'string' && uri.length > 0 ? uri : '/';
  // One leading slash only, so the result can never read as a protocol-relative URL ("//evil.com").
  path = path.replace(/^[\/\\]+/, '/');
  if (path.charAt(0) !== '/') {
    path = '/' + path;
  }
  // Percent-encode backslashes, control characters, spaces and non-ASCII; leave the rest as sent.
  var out = '';
  for (var i = 0; i < path.length; i++) {
    var ch = path.charAt(i);
    var code = path.charCodeAt(i);
    if (code <= 0x20 || code === 0x7f || ch === '\\' || ch === '#' || code > 0x7e) {
      if (code > 0x7e) {
        var pair = ch;
        if (code >= 0xd800 && code <= 0xdbff && i + 1 < path.length) {
          i++;
          pair += path.charAt(i);
        }
        try {
          out += encodeURIComponent(pair);
        } catch (e) {
          out += '%EF%BF%BD';
        }
      } else {
        out += '%' + (code < 16 ? '0' : '') + code.toString(16).toUpperCase();
      }
    } else {
      out += ch;
    }
  }
  return out;
}

function queryString(qs) {
  var parts = [];
  if (!qs) {
    return '';
  }
  for (var key in qs) {
    if (!Object.prototype.hasOwnProperty.call(qs, key)) {
      continue;
    }
    var entry = qs[key];
    var values = [];
    if (entry && entry.multiValue && entry.multiValue.length > 0) {
      for (var i = 0; i < entry.multiValue.length; i++) {
        values.push(entry.multiValue[i].value);
      }
    } else if (entry) {
      values.push(entry.value);
    }
    if (values.length === 0) {
      values.push('');
    }
    for (var j = 0; j < values.length; j++) {
      var v = values[j] === undefined || values[j] === null ? '' : String(values[j]);
      parts.push(v === '' ? key + '=' : key + '=' + v);
    }
  }
  return parts.length > 0 ? '?' + parts.join('&') : '';
}

function handler(event) {
  var request = event.request;
  var hostHeader = request.headers && request.headers.host && request.headers.host.value;
  var host = typeof hostHeader === 'string' ? hostHeader.toLowerCase().replace(/\.$/, '').replace(/:\d+$/, '') : '';

  if (host !== 'www.djedworks.com') {
    return request;
  }

  return {
    statusCode: 302,
    statusDescription: 'Found',
    headers: {
      location: { value: CANONICAL + safePath(request.uri) + queryString(request.querystring) },
      'cache-control': { value: 'no-store' },
    },
  };
}
