// Keep study files outside the R startup bundle and resolve them on the static site.
(() => {
  function siteRoot() {
    let current = window;
    for (let depth = 0; depth < 5; depth++) {
      if (current.knhanesSiteRoot) return current.knhanesSiteRoot;
      if (current === current.parent) break;
      current = current.parent;
    }
    return null;
  }
  function resolveAssets() {
    const base = siteRoot();
    if (!base) return;
    document.querySelectorAll('[href^="research/"], [data-atlas-src]').forEach(element => {
      for (const attribute of ['href', 'data-atlas-src']) {
        const value = element.getAttribute(attribute);
        if (value?.startsWith('research/')) {
          const target = attribute === 'data-atlas-src' ? 'src' : 'href';
          const resolved = new URL(value, base).href;
          if (element.getAttribute(target) !== resolved) element.setAttribute(target, resolved);
        }
      }
    });
  }
  function connect() {
    const base = siteRoot();
    if (base && typeof window.Shiny?.setInputValue === 'function') {
      window.Shiny.setInputValue('atlas_site_url', base);
      window.Shiny.setInputValue('atlas_url_search', window.parent.location.search);
    }
    resolveAssets();
  }
  // Fetch generated Shiny files through its browser service worker before saving.
  document.addEventListener('click', async event => {
    const link = event.target.closest('a.shiny-download-link');
    if (!link || link.classList.contains('disabled') || !link.getAttribute('href')) return;
    event.preventDefault();
    if (link.getAttribute('aria-busy') === 'true') return;
    link.setAttribute('aria-busy', 'true');
    let url;
    try {
      const response = await fetch(link.href);
      if (!response.ok) throw new Error(`Download failed (${response.status})`);
      const disposition = response.headers.get('content-disposition') || '';
      const utf8 = disposition.match(/filename\*=UTF-8''([^;]+)/i);
      const plain = disposition.match(/filename="?([^";]+)"?/i);
      const filename = utf8 ? decodeURIComponent(utf8[1]) : (plain?.[1] || 'results.csv');
      url = URL.createObjectURL(await response.blob());
      const save = document.createElement('a');
      save.href = url;
      save.download = filename;
      document.body.append(save);
      save.click();
      save.remove();
    } catch (error) {
      window.Shiny.showNotification(error.message, {type: 'error', duration: null});
    } finally {
      link.removeAttribute('aria-busy');
      if (url) setTimeout(() => URL.revokeObjectURL(url), 1000);
    }
  });
  document.addEventListener('DOMContentLoaded', () => {
    // Hover cards for interactive plots; positions arrive in CSS pixels of the plot image.
    const tipFor = host => {
      let tip = host.querySelector(':scope > .atlas-tip');
      if (!tip) { tip = document.createElement('div'); tip.className = 'atlas-tip'; host.append(tip); }
      return tip;
    };
    const installTips = () => {
      if (!window.Shiny?.addCustomMessageHandler || window.atlasTipsReady) return;
      window.atlasTipsReady = true;
      window.Shiny.addCustomMessageHandler('atlas_tip', message => {
        const host = document.getElementById(message.id);
        if (!host) return;
        const tip = tipFor(host);
        if (!message.html) { tip.style.display = 'none'; host.style.cursor = ''; return; }
        tip.innerHTML = message.html;
        tip.style.display = 'block';
        host.style.cursor = 'pointer';
        const pad = 14;
        let left = message.left + pad;
        if (left + tip.offsetWidth > host.clientWidth) left = Math.max(0, message.left - tip.offsetWidth - pad);
        let top = message.top - 10;
        if (top + tip.offsetHeight > host.clientHeight) top = Math.max(0, host.clientHeight - tip.offsetHeight);
        tip.style.left = `${left}px`;
        tip.style.top = `${top}px`;
      });
      window.Shiny.addCustomMessageHandler('atlas_scroll_top', message => window.scrollTo({top: 0, behavior: 'smooth'}));
    };
    if (window.jQuery) window.jQuery(document).on('shiny:connected', installTips);
    installTips();
    document.addEventListener('mouseleave', event => {
      const host = event.target.closest?.('.shiny-plot-output');
      if (host && event.target === host) { const tip = host.querySelector(':scope > .atlas-tip'); if (tip) tip.style.display = 'none'; host.style.cursor = ''; }
    }, true);
    new MutationObserver(resolveAssets).observe(document.body, {childList: true, subtree: true});
    if (window.jQuery) window.jQuery(document).on('shiny:connected', connect);
    connect();
    // The static study page stays readable while this frame initializes.
    const announce = type => window.parent.postMessage({type}, window.location.origin);
    window.knhanesNavigate = tab => {
      const link = [...document.querySelectorAll('.navbar-nav a[data-value]')]
        .find(element => element.dataset.value === tab);
      if (link) window.jQuery(link).tab('show');
    };
    let ready = false;
    window.jQuery(document).on('shiny:idle', () => {
      if (!ready && window.Shiny?.shinyapp?.$socket?.readyState === 1) {
        ready = true;
        announce('knhanes:ready');
      }
    }).on('shiny:disconnected', () => announce('knhanes:disconnected'));
    document.addEventListener('click', event => {
      if (event.target.closest('.navbar-nav a[data-value="About"]')) {
        event.preventDefault();
        announce('knhanes:home');
      }
    });
  });
})();
