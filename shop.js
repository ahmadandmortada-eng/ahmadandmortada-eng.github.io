/* Shared helpers for every page of the shop */
(function () {
  const LABEL = { tiktok_username: 'TikTok username', instagram_username: 'Instagram username', gift_card: 'Gift card', digital_product: 'Digital product' };
  const KEYWORDS = {
    tiktok_username: 'buy TikTok username, rare TikTok username, OG TikTok handle, شراء يوزر تيك توك, acheter pseudo TikTok',
    instagram_username: 'buy Instagram username, rare Instagram handle, OG Instagram username, شراء يوزر انستقرام, acheter pseudo Instagram',
    gift_card: 'buy gift card, gift card Algeria, بطاقة هدايا, carte cadeau Algérie',
    digital_product: 'digital products, buy digital products Algeria, منتجات رقمية'
  };
  const fmt = n => Number(n).toLocaleString('en-US') + ' DA';
  const usd = n => '$' + Number(n).toLocaleString('en-US', { minimumFractionDigits: 2, maximumFractionDigits: 2 });
  const money = (n, cur) => cur === 'USD' ? usd(n) : fmt(n);
  const priceOf = p => p.currency === 'USD' ? Number(p.price_usd) : Number(p.price_dzd);
  const showPrice = p => money(priceOf(p), p.currency || 'DZD');
  const orderTotal = o => o.currency === 'USD' && o.amount_usd != null ? usd(o.amount_usd) : fmt(o.amount_dzd);
  const productUrl = p => p.slug ? '/product/' + encodeURIComponent(p.slug) : '/product?id=' + encodeURIComponent(p.id);
  const orderUrl = id => '/order?id=' + encodeURIComponent(id);
  const stars = n => '★'.repeat(n) + '☆'.repeat(5 - n);

  function h(tag, props = {}, ...kids) {
    const e = document.createElement(tag);
    for (const [k, v] of Object.entries(props)) {
      if (v === null || v === undefined || v === false) continue;
      if (k === 'class') e.className = v; else if (k.startsWith('on')) e.addEventListener(k.slice(2), v); else e.setAttribute(k, v);
    }
    kids.flat().forEach(c => { if (c !== null && c !== undefined && c !== false) e.append(c instanceof Node ? c : document.createTextNode(c)); });
    return e;
  }
  const safeUrl = u => { try { const x = new URL(u); return /^https?:$/.test(x.protocol) ? x.href : null; } catch (e) { return null; } };
  const esc = s => String(s).replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
  const say = (el, t, k) => { el.textContent = t; el.className = 'msg' + (k ? ' ' + k : ''); };
  const dt = s => new Date(s).toLocaleString('en-GB', { dateStyle: 'medium', timeStyle: 'short' });
  const day = s => new Date(s).toLocaleDateString('en-GB', { dateStyle: 'medium' });

  /* automatic product image (used when no image link is set) */
  function productImage(p) {
    const custom = p.image_url && safeUrl(p.image_url); if (custom) return custom;
    const d = p.details || {}; let small = LABEL[p.category] || 'Digital product', big = p.title || '', c1 = '#eef2ff', c2 = '#dbe4ff', ink = '#1d3fbf';
    if (p.category === 'tiktok_username') { small = 'TikTok'; big = '@' + (d.handle || big.replace(/^@/, '')); c1 = '#f1f5f9'; c2 = '#e2e8f0'; ink = '#0b1220'; }
    else if (p.category === 'instagram_username') { small = 'Instagram'; big = '@' + (d.handle || big.replace(/^@/, '')); c1 = '#fdf2f8'; c2 = '#fbcfe8'; ink = '#9d174d'; }
    else if (p.category === 'gift_card') { small = (d.brand || 'Gift card') + ' gift card'; big = d.value || big; c1 = '#ecfdf5'; c2 = '#bbf7d0'; ink = '#065f46'; }
    if (big.length > 22) big = big.slice(0, 21) + '…';
    const fs = big.length > 15 ? 40 : big.length > 10 ? 52 : 66;
    const svg = `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 600 375"><defs><linearGradient id="g" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="${c1}"/><stop offset="1" stop-color="${c2}"/></linearGradient></defs>` +
      `<rect width="600" height="375" fill="url(#g)"/>` +
      `<text x="300" y="130" text-anchor="middle" font-family="Arial,Helvetica,sans-serif" font-weight="700" font-size="20" letter-spacing="5" fill="${ink}" fill-opacity=".7">${esc(small.toUpperCase())}</text>` +
      `<text x="300" y="215" text-anchor="middle" font-family="Arial,Helvetica,sans-serif" font-weight="800" font-size="${fs}" fill="${ink}">${esc(big)}</text>` +
      `<text x="300" y="330" text-anchor="middle" font-family="Arial,Helvetica,sans-serif" font-weight="600" font-size="16" letter-spacing="4" fill="${ink}" fill-opacity=".45">RESEMBLANCED</text></svg>`;
    return 'data:image/svg+xml;utf8,' + encodeURIComponent(svg);
  }

  /* text used for the page description of a product */
  function productDescription(p) {
    const d = p.details || {};
    const base = p.description ? String(p.description).replace(/\s+/g, ' ').trim() : ({
      tiktok_username: 'Buy the TikTok username ' + p.title,
      instagram_username: 'Buy the Instagram username ' + p.title,
      gift_card: 'Buy the ' + p.title + ' gift card' + (d.region ? ' (' + d.region + ')' : '')
    }[p.category] || 'Buy ' + p.title);
    let s = (p.description ? p.title + ': ' : '') + base.replace(/[.\s]+$/, '') + '. Price ' + showPrice(p) + '. Pay with Baridi Mob, Edahabia or crypto at Resemblanced.';
    return s.length > 160 ? s.slice(0, 157).replace(/\s+\S*$/, '') + '...' : s;
  }

  /* update the tags that crawlers and link previews read */
  function tag(sel, make) { let e = document.head.querySelector(sel); if (!e) { e = make(); document.head.append(e); } return e; }
  function meta(attr, key, content) { tag('meta[' + attr + '="' + key + '"]', () => { const m = document.createElement('meta'); m.setAttribute(attr, key); return m; }).setAttribute('content', content); }
  function setMeta(o) {
    if (o.title) { document.title = o.title; meta('property', 'og:title', o.title); meta('name', 'twitter:title', o.title); }
    if (o.description) { meta('name', 'description', o.description); meta('property', 'og:description', o.description); meta('name', 'twitter:description', o.description); }
    if (o.keywords) meta('name', 'keywords', o.keywords);
    if (o.image) { meta('property', 'og:image', o.image); meta('name', 'twitter:image', o.image); }
    if (o.robots) meta('name', 'robots', o.robots);
    const url = o.url || location.origin + location.pathname;
    tag('link[rel="canonical"]', () => { const l = document.createElement('link'); l.rel = 'canonical'; return l; }).href = url;
    meta('property', 'og:url', url);
    if (o.jsonld) tag('script#ld', () => { const s = document.createElement('script'); s.id = 'ld'; s.type = 'application/ld+json'; return s; }).textContent = JSON.stringify(o.jsonld);
  }

  const needClient = el => { if (window.sbReady) return true; if (el) say(el, 'The shop is not connected: ' + (window.sbError || 'config.js did not load'), 'err'); return false; };
  const session = async () => { if (!window.sbReady) return null; const { data } = await window.sb.auth.getSession(); return data.session; };
  let _settings = null;
  async function settings() {
    if (_settings) return _settings;
    _settings = {};
    if (!window.sbReady) return _settings;
    const { data } = await window.sb.from('settings').select('*');
    (data || []).forEach(r => _settings[r.key] = r.value);
    return _settings;
  }
  function toast(t) {
    let e = document.getElementById('toast');
    if (!e) { e = h('div', { id: 'toast', role: 'status' }); document.body.append(e); }
    e.textContent = t; e.classList.add('show'); clearTimeout(e._t); e._t = setTimeout(() => e.classList.remove('show'), 1800);
  }
  async function copy(text, btn) {
    try { await navigator.clipboard.writeText(text); } catch (e) { const t = h('textarea', {}, text); document.body.append(t); t.select(); try { document.execCommand('copy'); } catch (_) {} t.remove(); }
    if (btn && btn.textContent !== undefined && btn.tagName === 'BUTTON' && btn.classList.contains('small')) { const o = btn.textContent; btn.textContent = 'Copied'; setTimeout(() => btn.textContent = o, 1400); }
    else toast('Copied');
  }

  /* header: mobile menu, active link; copy buttons */
  document.addEventListener('DOMContentLoaded', () => {
    const b = document.getElementById('navBtn'), n = document.getElementById('nav');
    if (b && n) b.addEventListener('click', () => { const o = n.classList.toggle('open'); b.setAttribute('aria-expanded', o); });
    const path = location.pathname.replace(/\/$/, '') || '/';
    document.querySelectorAll('#nav a[data-path]').forEach(a => { if (path === a.dataset.path || (a.dataset.path !== '/' && path.startsWith(a.dataset.path))) a.classList.add('on'); });
    const inv = document.querySelectorAll('[data-invite]');
    if (inv.length && window.sbReady) settings().then(s => { const u = s.discord_invite || ''; if (/^https:\/\/(discord\.gg\/|discord\.com\/invite\/)[\w-]+\/?$/.test(u)) inv.forEach(a => { a.href = u; a.hidden = false; }); }).catch(() => {});
    document.querySelectorAll('[data-copy]').forEach(el => el.addEventListener('click', e => { e.preventDefault(); copy(el.dataset.copy); }));
  });

  window.Shop = { LABEL, KEYWORDS, fmt, usd, money, priceOf, showPrice, orderTotal, productUrl, orderUrl, stars, h, safeUrl, esc, say, dt, day, productImage, productDescription, setMeta, needClient, session, settings, copy, toast };
})();
