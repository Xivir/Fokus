// ==UserScript==
// @name         Fokus – utan Reels & Shorts
// @description  Döljer Reels, Shorts, Explore och föreslaget innehåll på Instagram och YouTube.
// @version      1.2
// @match        *://*.instagram.com/*
// @match        *://*.youtube.com/*
// @run-at       document-start
// @inject-into  page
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
(() => {
  'use strict';
  if (window.__fokusLoaded) return;
  window.__fokusLoaded = true;

  const host = location.hostname;
  const IG = /(^|\.)instagram\.com$/.test(host);
  const YT = /(^|\.)youtube\.com$/.test(host);
  if (!IG && !YT) return;

  // Standardval. Appen skickar in egna värden via window.__FOKUS.
  const DEFAULTS = {
    igReels: true,       // dölj Reels-fliken och stoppa /reels/
    igExplore: true,     // Explore-sidan blir bara sök, utan rutnät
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

  const MSG = 'display:block;padding:48px 24px;text-align:center;color:#8e8e8e;font:15px -apple-system,system-ui,sans-serif;';
  const CSS = `
/* ---------- Instagram ---------- */
/* Reels-fliken och profilernas Reels-flik, men inte reels som skickats i DM */
html[data-fokus~="igReels"] a[href$="/reels/"],
html[data-fokus~="igReels"]:not([data-fokus-page="ig-dm"]) a:has(svg[aria-label="Reels"]),
html[data-fokus~="igReels"]:not([data-fokus-page="ig-dm"]) [role="link"]:has(svg[aria-label="Reels"]),
html[data-fokus~="igReels"]:not([data-fokus-page="ig-dm"]) [role="tab"]:has(svg[aria-label="Reels"]) { display: none !important; }

html[data-fokus~="igExplore"][data-fokus-page="ig-search"] main a[href^="/p/"],
html[data-fokus~="igExplore"][data-fokus-page="ig-search"] main a[href^="/reel/"] { display: none !important; }

html[data-fokus~="igFeed"][data-fokus-page="ig-home"] main article { display: none !important; }
html[data-fokus~="igFeed"][data-fokus-page="ig-home"] main::after { content: "Flödet är dolt. Kolla dina DM eller sök upp någon."; ${MSG} }

html[data-fokus~="igStories"][data-fokus-page="ig-home"] main ul:has(canvas) { display: none !important; }

/* ---------- YouTube (mobil) ---------- */
html[data-fokus~="ytShorts"] ytm-reel-shelf-renderer,
html[data-fokus~="ytShorts"] ytm-shorts-lockup-view-model,
html[data-fokus~="ytShorts"] ytm-shorts-lockup-view-model-v2,
html[data-fokus~="ytShorts"] ytm-rich-section-renderer:has(ytm-reel-shelf-renderer, ytm-shorts-lockup-view-model, ytm-shorts-lockup-view-model-v2),
html[data-fokus~="ytShorts"] ytm-pivot-bar-item-renderer:has(.pivot-shorts),
html[data-fokus~="ytShorts"] ytm-video-with-context-renderer:has(a[href^="/shorts/"]),
html[data-fokus~="ytShorts"] ytm-rich-item-renderer:has(a[href^="/shorts/"]),
html[data-fokus~="ytShorts"] a[href^="/shorts/"] { display: none !important; }

html[data-fokus~="ytHome"][data-fokus-page="yt-home"] ytm-browse ytm-rich-grid-renderer,
html[data-fokus~="ytHome"][data-fokus-page="yt-home"] ytm-browse ytm-section-list-renderer,
html[data-fokus~="ytHome"][data-fokus-page="yt-home"] ytm-browse ytm-feed-filter-chip-bar-renderer { display: none !important; }
html[data-fokus~="ytHome"][data-fokus-page="yt-home"] ytm-browse::before { content: "Startflödet är dolt. Sök efter det du vill se."; ${MSG} }

html[data-fokus~="ytRelated"][data-fokus-page="yt-watch"] ytm-item-section-renderer[section-identifier="related-items"],
html[data-fokus~="ytRelated"][data-fokus-page="yt-watch"] ytm-watch-next-secondary-results-renderer,
html[data-fokus~="ytRelated"][data-fokus-page="yt-watch"] ytm-autonav-toggle-button-container { display: none !important; }

html[data-fokus~="ytComments"] ytm-comments-entry-point-header-renderer,
html[data-fokus~="ytComments"] ytm-comment-section-renderer,
html[data-fokus~="ytComments"] ytm-engagement-panel-section-list-renderer[target-id*="comment"] { display: none !important; }
`;

  const root = () => document.documentElement;

  function ensureStyle() {
    if (!root() || document.getElementById('fokus-css')) return;
    const s = document.createElement('style');
    s.id = 'fokus-css';
    s.textContent = CSS;
    root().appendChild(s);
  }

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

  function setAttr(name, value) {
    const r = root();
    if (r && r.getAttribute(name) !== value) r.setAttribute(name, value);
  }

  function apply() {
    const c = cfg();
    setAttr('data-fokus', Object.keys(DEFAULTS).filter((k) => c[k]).join(' '));
    setAttr('data-fokus-page', pageType());
    ensureStyle();
  }

  function toast(text) {
    const t = document.createElement('div');
    t.textContent = text;
    t.style.cssText = 'position:fixed;left:50%;bottom:96px;transform:translateX(-50%);' +
      'background:rgba(0,0,0,.85);color:#fff;padding:10px 16px;border-radius:20px;' +
      'font:14px -apple-system,system-ui,sans-serif;z-index:2147483647;pointer-events:none';
    (document.body || root()).appendChild(t);
    setTimeout(() => t.remove(), 1800);
  }

  // Sponsrade och föreslagna inlägg i Instagram-flödet känns igen på etiketten.
  const LABELS = /^(sponsored|sponsrad|sponsrat|suggested for you|suggested posts|suggested reels|föreslaget för dig|föreslagna inlägg|föreslagna reels)$/i;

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
      box.setAttribute('data-fokus-hidden', '');
      box.style.setProperty('display', 'none', 'important');
    });
  }

  function sweep() {
    const c = cfg();
    if (IG && c.igAppBanner) hideBanners();
    if (!(IG && c.igSuggested && pageType() === 'ig-home')) return;
    document.querySelectorAll('main article:not([data-fokus-hidden])').forEach((a) => {
      for (const el of a.querySelectorAll('span, a')) {
        if (el.childElementCount === 0 && LABELS.test(el.textContent.trim())) {
          a.setAttribute('data-fokus-hidden', '');
          a.style.setProperty('display', 'none', 'important');
          break;
        }
      }
    });
  }

  // ---------- Spärrar vid navigering ----------
  let lastPath = location.pathname;
  let bouncing = false;

  function go(path) { location.replace(path); }

  function onNav() {
    const prev = lastPath;
    const p = location.pathname;
    lastPath = p;
    apply();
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
  }

  // Instagram och YouTube byter sida utan omladdning, så vi lyssnar på historiken.
  for (const m of ['pushState', 'replaceState']) {
    const orig = history[m];
    history[m] = function (...args) {
      const r = orig.apply(this, args);
      queueMicrotask(onNav);
      return r;
    };
  }
  addEventListener('popstate', onNav);

  let queued = false;
  function schedule() {
    if (queued) return;
    queued = true;
    requestAnimationFrame(() => { queued = false; apply(); sweep(); });
  }
  new MutationObserver(schedule).observe(document, { childList: true, subtree: true });
  document.addEventListener('DOMContentLoaded', schedule);

  // Appen anropar denna när du ändrar inställningar.
  window.__fokusApply = () => { apply(); onNav(); sweep(); };

  apply();
  onNav();

  // Kort bekräftelse att skriptet körs.
  if (window.top === window) {
    const hello = () => toast('Fokus är på ✓');
    if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', hello);
    else hello();
  }
})();
