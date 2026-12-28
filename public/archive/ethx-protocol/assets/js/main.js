/* ============================================================
 * STRC on-chain — Page entrypoint
 *
 * Each HTML page sets:
 *   <body data-page="overview">  (or earn, mint, withdraw, ...)
 *
 * This script reads data-page, renders chrome, attempts a
 * silent wallet reconnect, then calls the page-specific
 * initializer (window.STRC_PAGE[name]).
 * ========================================================= */

(function () {
  document.addEventListener('DOMContentLoaded', async () => {
    const page = document.body.dataset.page || 'overview';
    window.STRC.ui.renderHeader({ active: page });
    window.STRC.ui.renderFooter();

    // Disable write actions on pages with placeholder addresses
    window.STRC.ui.disableIfNotReady(['[data-requires-deploy]']);

    await window.STRC.web3.reconnectIfCached();

    const initFn = window.STRC_PAGE && window.STRC_PAGE[page];
    if (typeof initFn === 'function') {
      try { await initFn(); }
      catch (e) {
        console.error(`Page init failed for "${page}":`, e);
        window.STRC.ui.toast({ kind: 'danger', title: 'Page error', body: e.message || String(e) });
      }
    }
  });
})();
