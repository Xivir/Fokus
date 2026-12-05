// ==UserScript==
// @name         Fokus – utan Reels & Shorts
// @description  Döljer Reels, Shorts, Explore och föreslaget innehåll på Instagram och YouTube.
// @version      1.3
// @match        *://*.instagram.com/*
// @match        *://*.youtube.com/*
// @run-at       document-start
// @inject-into  content
// @grant        GM.addStyle
// ==/UserScript==

// Ändra true/false här för att välja vad som döljs.
window.__FOKUS = {
  igReels: true,       // dölj Reels
  igExplore: true,     // Explore blir bara sök
  igFeed: false,       // dölj hela flödet (DM-läge)
  igStories: false,    // dölj stories
  igSuggested: true,   // dölj sponsrat och föreslaget
  igFollowing: true,   // visa bara de du följer (inte "För dig")
  igAppBanner: true,   // dölj "Använd appen"-bannern
  igSingleReel: true,  // en reel i taget, ingen swipe
  ytShorts: true,      // dölj Shorts
  ytHome: true,        // dölj YouTubes startflöde
  ytRelated: false,    // dölj förslag under videon
  ytComments: false,   // dölj kommentarer
};

// Fokus – döljer Reels, Shorts, Explore och föreslaget innehåll
// på instagram.com och m.youtube.com. Samma skript används av iOS-appen
// (via FilterScript.swift) och av Userscripts-versionen i Safari.
//
// Instagram har en strikt säkerhetsregel (CSP) som stoppar inlagda <style>- och
// <script>-taggar. Därför döljer skriptet saker direkt med element.style,
// och upptäcker sidbyten genom att titta på adressen, vilket fungerar överallt.
(() => {
  'use strict';
  if (window.__fokusLoaded) return;
  window.__fokusLoaded = true;

  const host = location.hostname;
  const IG = /(^|\.)instagram\.com$/.test(host);
  const YT = /(^|\.)youtube\.com$/.test(host);
  if (!IG && !YT) return;

  // Standardval. Appen och Userscripts-versionen kan skicka in egna via window.__FOKUS.
  const DEFAULTS = {
    igReels: true,       // dölj Reels-fliken och stoppa Reels-flödet
    igExplore: true,     // Explore blir bara sök, utan rutnät
    igFeed: false,       // dölj hela hemflödet (DM-läge)
    igStories: false,    // dölj stories-raden
    igSuggested: true,   // dölj sponsrade och föreslagna inlägg
    igFollowing: true,   // visa "Följer" (bara de du följer) i stället för "För dig"
    igAppBanner: true,   // dölj "Använd appen"-bannern
    igSingleReel: true,  // en reel som skickats till dig går att se, men inte swipea vidare
    ytShorts: true,      // dölj Shorts och gör om Shorts-länkar till vanliga videor
    ytHome: true,        // dölj YouTubes startflöde (rekommendationer)
    ytRelated: false,    // dölj "nästa video"-förslag under klippet
    ytComments: false,   // dölj kommentarer
  };
  const cfg = () => Object.assign({}, DEFAULTS, window.__FOKUS || {});

  // En enskild reel: /reel/ID eller /reels/ID (men inte flödet /reels/)
  const isReel = (p) => /^\/reels?\/[^/]+/.test(p);

  function pageType() {
    const p = location.pathname;
    if (IG) {
      if (p === '/') return 'ig-home';
      if (p.startsWith('/explore/search')) return 'ig-search';
      if (isReel(p)) return 'ig-reel';
      if (p.startsWith('/direct')) return 'ig-dm';
      return 'ig-other';
    }
    if (p === '/') return 'yt-home';
    if (p.startsWith('/watch')) return 'yt-watch';
    return 'yt-other';
  }

  // ---------- Vad som döljs ----------
  // flag: inställningen, page: bara på den sidtypen, notPage: inte på den sidtypen.
  const REELS_ICON = 'svg[aria-label="Reels"]';
  const RULES = [
    // Instagram
    { flag: 'igReels', sel: 'a[href$="/reels/"]' },
    { flag: 'igReels', notPage: 'ig-dm', sel: `a:has(${REELS_ICON}), [role="link"]:has(${REELS_ICON}), [role="tab"]:has(${REELS_ICON})` },
    { flag: 'igExplore', page: 'ig-search', sel: 'main a[href^="/p/"], main a[href^="/reel/"]' },
    { flag: 'igFeed', page: 'ig-home', sel: 'main article' },
    { flag: 'igStories', page: 'ig-home', sel: 'main ul:has(canvas)' },
    // YouTube (mobil)
    { flag: 'ytShorts', sel: [
      'ytm-reel-shelf-renderer', 'ytm-shorts-lockup-view-model', 'ytm-shorts-lockup-view-model-v2',
      'ytm-rich-section-renderer:has(ytm-reel-shelf-renderer, ytm-shorts-lockup-view-model, ytm-shorts-lockup-view-model-v2)',
      'ytm-pivot-bar-item-renderer:has(.pivot-shorts)',
      'ytm-video-with-context-renderer:has(a[href^="/shorts/"])', 'ytm-rich-item-renderer:has(a[href^="/shorts/"])',
      'a[href^="/shorts/"]',
    ].join(', ') },
    { flag: 'ytHome', page: 'yt-home', sel: 'ytm-browse ytm-rich-grid-renderer, ytm-browse ytm-section-list-renderer, ytm-browse ytm-feed-filter-chip-bar-renderer' },
    { flag: 'ytRelated', page: 'yt-watch', sel: 'ytm-item-section-renderer[section-identifier="related-items"], ytm-watch-next-secondary-results-renderer, ytm-autonav-toggle-button-container' },
    { flag: 'ytComments', sel: 'ytm-comments-entry-point-header-renderer, ytm-comment-section-renderer, ytm-engagement-panel-section-list-renderer[target-id*="comment"]' },
  ];

  const ruleActive = (r, c, page) =>
    c[r.flag] && (!r.page || r.page === page) && (!r.notPage || r.notPage !== page);

  function hide(el) {
    if (el.hasAttribute('data-fokus-hidden')) return;
    el.setAttribute('data-fokus-hidden', '');
    el.style.setProperty('display', 'none', 'important');
  }

  // Snabb väg: en stilmall, om sidan tillåter det (förhindrar att saker blinkar till).
  function ensureStyle() {
    if (document.getElementById('fokus-css') || !document.documentElement) return;
    const c = cfg();
    const css = RULES.map((r) => {
      if (!c[r.flag]) return '';
      const pre = 'html' + (r.page ? `[data-fokus-page="${r.page}"]` : '') +
        (r.notPage ? `:not([data-fokus-page="${r.notPage}"])` : '');
      return r.sel.split(/,(?![^(]*\))/).map((s) => `${pre} ${s.trim()}`).join(',\n') + ' { display: none !important; }';
    }).filter(Boolean).join('\n');
    if (typeof GM !== 'undefined' && GM.addStyle) {
      try { GM.addStyle(css); } catch (e) { /* ignoreras */ }
    }
    const s = document.createElement('style');
    s.id = 'fokus-css';
    s.textContent = css;
    document.documentElement.appendChild(s);
  }

  function setPageAttr() {
    const r = document.documentElement;
    const v = pageType();
    if (r && r.getAttribute('data-fokus-page') !== v) r.setAttribute('data-fokus-page', v);
  }

  // Säker väg: dölj varje träff direkt med element.style. Fungerar även med CSP.
  function hideByRules() {
    const c = cfg();
    const page = pageType();
    for (const r of RULES) {
      if (!ruleActive(r, c, page)) continue;
      try { document.querySelectorAll(r.sel).forEach(hide); } catch (e) { /* okänd selektor */ }
    }
  }

  function message(id, text, parentSel) {
    if (document.getElementById(id)) return;
    const parent = document.querySelector(parentSel);
    if (!parent) return;
    const d = document.createElement('div');
    d.id = id;
    d.textContent = text;
    d.style.cssText = 'padding:48px 24px;text-align:center;color:#8e8e8e;font:15px -apple-system,system-ui,sans-serif';
    parent.prepend(d);
  }

  // "Använd appen"-bannern: dölj den minsta rutan runt texten, aldrig menyraden.
  const BANNER = /^(använd appen|öppna appen|hämta appen|use the app|open app|open in app|get the app)$/i;
  let lastBannerSweep = 0;
  function hideBanners() {
    const now = Date.now();
    if (now - lastBannerSweep < 800) return;
    lastBannerSweep = now;
    document.querySelectorAll('a, button, span, [role="button"]').forEach((el) => {
      if (el.childElementCount > 1 || el.closest('[data-fokus-hidden]')) return;
      const t = (el.textContent || '').trim();
      if (t.length > 24 || !BANNER.test(t)) return;
      let box = el;
      for (let i = 0; i < 5; i++) {
        const p = box.parentElement;
        if (!p || p === document.body || p.tagName === 'MAIN' || p.tagName === 'NAV') break;
        if (p.querySelector('a[href="/"], a[href^="/direct"], nav')) break;
        if (p.getBoundingClientRect().height > 140) break;
        box = p;
      }
      hide(box);
    });
  }

  // Safaris egen "Öppna i appen"-banner styrs av en meta-tagg.
  function removeSmartBanner() {
    document.querySelectorAll('meta[name="apple-itunes-app"]').forEach((m) => m.remove());
  }

  // Sponsrade och föreslagna inlägg i Instagram-flödet känns igen på etiketten.
  const LABELS = /^(sponsored|sponsrad|sponsrat|suggested for you|suggested posts|suggested reels|föreslaget för dig|föreslagna inlägg|föreslagna reels)$/i;
  function hideSuggested() {
    document.querySelectorAll('main article:not([data-fokus-hidden])').forEach((a) => {
      for (const el of a.querySelectorAll('span, a')) {
        if (el.childElementCount === 0 && LABELS.test(el.textContent.trim())) { hide(a); break; }
      }
    });
  }

  function sweep() {
    const c = cfg();
    const page = pageType();
    setPageAttr();
    ensureStyle();
    hideByRules();
    if (IG) {
      if (c.igAppBanner) { hideBanners(); removeSmartBanner(); }
      if (c.igSuggested && page === 'ig-home') hideSuggested();
      if (c.igFeed && page === 'ig-home') message('fokus-msg', 'Flödet är dolt. Kolla dina DM eller sök upp någon.', 'main');
    }
    if (YT && c.ytHome && page === 'yt-home') message('fokus-msg', 'Startflödet är dolt. Sök efter det du vill se.', 'ytm-browse');
  }

  function toast(text) {
    const t = document.createElement('div');
    t.textContent = text;
    t.style.cssText = 'position:fixed;left:50%;bottom:110px;transform:translateX(-50%);' +
      'background:rgba(0,0,0,.85);color:#fff;padding:10px 16px;border-radius:20px;' +
      'font:14px -apple-system,system-ui,sans-serif;z-index:2147483647;pointer-events:none';
    (document.body || document.documentElement).appendChild(t);
    setTimeout(() => t.remove(), 1800);
  }

  // ---------- Spärrar vid sidbyte ----------
  let lastPath = location.pathname;
  let lastHref = location.href;
  let bouncing = false;

  function go(path) { location.replace(path); }

  function onNav() {
    lastHref = location.href;
    const prev = lastPath;
    const p = location.pathname;
    lastPath = p;
    if (bouncing) { bouncing = false; return; }
    const c = cfg();

    if (IG) {
      // Startsidan: visa bara de du följer
      if (c.igFollowing && p === '/' && !/[?&]variant=/.test(location.search)) {
        return go('/?variant=following');
      }
      // Reels-flödet spärras. En enskild reel (från en vän) är okej.
      if (c.igReels && (p === '/reels' || p === '/reels/')) return go('/');
      if (c.igExplore && (p === '/explore' || p === '/explore/')) return go('/explore/search/');
      // Swipe från en reel till nästa: hoppa tillbaka.
      if (c.igSingleReel && isReel(p) && isReel(prev) && prev !== p) {
        bouncing = true;
        lastPath = prev;
        toast('En reel i taget 🙂');
        history.back();
        return;
      }
    }
    if (YT && c.ytShorts && p.startsWith('/shorts/')) {
      const id = p.split('/')[2];
      return go(id ? '/watch?v=' + id : '/');
    }
    sweep();
  }

  // Instagram och YouTube byter sida utan omladdning. Vi tittar på adressen
  // flera gånger i sekunden (fungerar i alla miljöer) och lyssnar på historiken
  // när det går (snabbare i appen).
  setInterval(() => { if (location.href !== lastHref) onNav(); }, 200);
  addEventListener('popstate', () => setTimeout(() => { if (location.href !== lastHref) onNav(); }, 0));
  try {
    for (const m of ['pushState', 'replaceState']) {
      const orig = history[m];
      history[m] = function (...args) {
        const r = orig.apply(this, args);
        setTimeout(() => { if (location.href !== lastHref) onNav(); }, 0);
        return r;
      };
    }
  } catch (e) { /* i en isolerad tilläggsmiljö når vi inte sidans historik – adresskollen räcker */ }

  let queued = false;
  function schedule() {
    if (queued) return;
    queued = true;
    requestAnimationFrame(() => { queued = false; sweep(); });
  }
  new MutationObserver(schedule).observe(document, { childList: true, subtree: true });
  document.addEventListener('DOMContentLoaded', schedule);

  // Appen anropar denna när du ändrar inställningar.
  window.__fokusApply = () => location.reload();

  onNav();

  // Kort bekräftelse att skriptet körs.
  if (window.top === window) {
    const hello = () => toast('Fokus är på ✓');
    if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', hello);
    else hello();
  }
})();
