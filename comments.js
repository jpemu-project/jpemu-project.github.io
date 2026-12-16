// The comment box in the Feedback section. Server: Cloudflare Worker "jpemu-comments".
(function () {
  var API = 'https://jpemu-comments.a8442063289.workers.dev';
  var SITE_KEY = '0x4AAAAAAGyVKI25KQi-qroQ';
  var app = document.getElementById('app');
  var form = document.getElementById('cm-form'), list = document.getElementById('cm-list');
  if (!form || !list) return;
  var sec = document.getElementById('feedback');
  var send = form.querySelector('.cm-send'), more = sec.querySelector('.cm-more');
  var file = form.querySelector('input[type=file]'), thumb = form.querySelector('.cm-thumb');
  var posts = [], image = null, token = '', widget = null;

  function show(attr, key) {
    sec.querySelectorAll('[data-' + attr + ']').forEach(function (e) { e.hidden = e.dataset[attr] !== key; });
  }
  function label(sel) {
    var box = sec.querySelector(sel), ja = app.dataset.lang === 'ja';
    return box.querySelector(ja ? '.ja' : '.en').textContent;
  }
  function el(tag, cls, text) {
    var e = document.createElement(tag);
    if (cls) e.className = cls;
    if (text != null) e.textContent = text;
    return e;
  }
  function render() {
    list.textContent = '';
    posts.forEach(function (p) {
      var d = el('article', 'cm-post'), h = el('div', 'cm-head');
      h.appendChild(el('span', 'cm-tag', label('[data-kind="' + p.kind + '"]')));
      h.appendChild(el('b', '', p.name || label('[data-label=anon]')));
      h.appendChild(el('time', '', new Date(p.created).toLocaleDateString(app.dataset.lang)));
      if (p.badge) h.appendChild(el('span', 'cm-badge', p.badge));
      d.appendChild(h);
      d.appendChild(el('div', 'cm-text', p.text));
      if (p.image) {
        var i = el('img'); i.loading = 'lazy'; i.alt = ''; i.src = API + '/api/image/' + p.id;
        d.appendChild(i);
      }
      if (p.reply) {
        var r = el('div', 'cm-reply');
        r.appendChild(el('b', '', label('[data-label=admin]')));
        r.appendChild(document.createTextNode(p.reply));
        d.appendChild(r);
      }
      list.appendChild(d);
    });
  }
  function load(reset) {
    var url = API + '/api/posts' + (!reset && posts.length ? '?before=' + posts[posts.length - 1].id : '');
    fetch(url).then(function (r) { if (!r.ok) throw 0; return r.json(); }).then(function (d) {
      posts = reset ? d.posts : posts.concat(d.posts);
      more.hidden = !d.more;
      show('state', posts.length ? '' : 'empty');
      render();
    }).catch(function () { show('state', 'error'); });
  }
  more.addEventListener('click', function () { load(false); });
  new MutationObserver(function () { setTimeout(render); }).observe(app, { attributes: true, attributeFilter: ['data-lang'] });

  // the spam check is loaded only once someone starts writing
  function startCheck() {
    if (widget !== null) return;
    widget = '';
    var s = document.createElement('script');
    s.src = 'https://challenges.cloudflare.com/turnstile/v0/api.js?render=explicit';
    s.onload = function () {
      widget = window.turnstile.render(form.querySelector('.cm-check'), {
        sitekey: SITE_KEY,
        callback: function (t) { token = t; },
        'expired-callback': function () { token = ''; }
      });
    };
    s.onerror = function () { widget = null; show('msg', 'server'); };
    document.head.appendChild(s);
  }
  form.addEventListener('focusin', startCheck);

  // redraw the picture as a small JPEG in the browser; this also drops its location data
  function shrink(f) {
    return createImageBitmap(f).then(function (bmp) {
      var sizes = [[1280, .82], [1024, .75], [800, .65]];
      for (var n = 0; n < sizes.length; n++) {
        var s = Math.min(1, sizes[n][0] / Math.max(bmp.width, bmp.height));
        var c = document.createElement('canvas');
        c.width = Math.round(bmp.width * s); c.height = Math.round(bmp.height * s);
        var g = c.getContext('2d');
        g.fillStyle = '#fff'; g.fillRect(0, 0, c.width, c.height);
        g.drawImage(bmp, 0, 0, c.width, c.height);
        var url = c.toDataURL('image/jpeg', sizes[n][1]);
        if (url.length < 900000) return url;
      }
      throw 0;
    });
  }
  function setImage(url) {
    image = url; thumb.hidden = !url;
    if (url) thumb.querySelector('img').src = url; else file.value = '';
  }
  file.addEventListener('change', function () {
    if (!file.files[0]) return;
    startCheck();
    shrink(file.files[0]).then(function (u) { setImage(u); show('msg', ''); })
      .catch(function () { setImage(null); show('msg', 'image'); });
  });
  thumb.querySelector('button').addEventListener('click', function () { setImage(null); });

  form.addEventListener('submit', function (ev) {
    ev.preventDefault();
    var f = form.elements;
    if (!f.text.value.trim()) return show('msg', 'length');
    if (!token) { startCheck(); return show('msg', 'check'); }
    send.disabled = true; show('msg', 'sending');
    fetch(API + '/api/posts', {
      method: 'POST', headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ kind: f.kind.value, name: f.namedItem('name').value, text: f.text.value,
        website: f.website.value, token: token, image: image ? image.split(',')[1] : undefined })
    }).then(function (r) {
      return r.json().then(function (d) {
        if (!r.ok) return show('msg', sec.querySelector('[data-msg="' + d.error + '"]') ? d.error : 'server');
        f.text.value = ''; setImage(null);
        show('msg', d.pending_image ? 'ok_image' : 'ok');
        load(true);
      });
    }).catch(function () { show('msg', 'server'); }).then(function () {
      send.disabled = false; token = '';
      if (widget) window.turnstile.reset(widget);
    });
  });

  load(true);
})();
