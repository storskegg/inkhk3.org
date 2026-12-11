// CloudFront Function (cloudfront-js-2.0), viewer-request, inkhk3.org and www.inkhk3.org.
// /terms, /privacy, /cookies, /refunds and /legal (each also with one trailing slash) get a 301 to
// https://djedworks.com/<slug>. The query string is dropped. Every other request passes through unchanged.
// The Location is one of five constants; it is never built from the request.

var TARGETS = {
  '/terms': 'https://djedworks.com/terms',
  '/privacy': 'https://djedworks.com/privacy',
  '/cookies': 'https://djedworks.com/cookies',
  '/refunds': 'https://djedworks.com/refunds',
  '/legal': 'https://djedworks.com/legal',
};

function handler(event) {
  var request = event.request;
  var uri = request.uri;
  if (typeof uri !== 'string' || uri.length < 2) {
    return request;
  }
  var key = uri.charAt(uri.length - 1) === '/' ? uri.slice(0, -1) : uri;
  if (!Object.prototype.hasOwnProperty.call(TARGETS, key)) {
    return request;
  }
  return {
    statusCode: 301,
    statusDescription: 'Moved Permanently',
    headers: {
      location: { value: TARGETS[key] },
      'cache-control': { value: 'max-age=86400' },
    },
  };
}
