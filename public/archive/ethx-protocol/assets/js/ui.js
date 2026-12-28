/* ============================================================
 * STRC on-chain — UI glue
 *
 * Shared chrome:
 *   - Header rendering + nav active state
 *   - Connect button state
 *   - Network banner (warns on mainnet vs testnet vs local)
 *   - Toast manager
 *   - Copy-to-clipboard helpers
 * ========================================================= */

(function () {
  const ui = {};

  /* ---- Header / nav / connect button --------------------- */

  ui.renderHeader = function ({ active } = {}) {
    const C = window.STRC_CONFIG;
    const links = [
      { href: 'index.html',       label: 'Overview',     id: 'overview' },
      { href: 'earn.html',        label: 'Earn',         id: 'earn' },
      { href: 'mint.html',        label: 'Mint',         id: 'mint' },
      { href: 'withdraw.html',    label: 'Withdraw',     id: 'withdraw' },
      { href: 'stats.html',       label: 'Transparency', id: 'stats' },
      { href: 'governance.html',  label: 'Governance',   id: 'governance' },
      { href: 'docs/index.html',  label: 'Docs',         id: 'docs' },
    ];

    // Pages live one level deep for /docs/*. Resolve relative paths.
    const inDocs = window.location.pathname.includes('/docs/');
    const prefix = inDocs ? '../' : '';

    const navHtml = links.map((l) => {
      const href = l.href === 'docs/index.html' && inDocs ? 'index.html' : prefix + l.href;
      const cls  = active === l.id ? 'active' : '';
      return `<a href="${href}" class="${cls}">${l.label}</a>`;
    }).join('');

    const banner = bannerForNetwork(C.network);

    const html = `
      ${banner}
      <header class="site-header">
        <div class="container">
          <a href="${prefix}index.html" class="brand" aria-label="${C.meta.protocolName}">
            <span class="brand-mark" aria-hidden="true">
              <svg viewBox="0 0 32 32" fill="none" xmlns="http://www.w3.org/2000/svg">
                <path d="M6 11 L16 21 L26 11" stroke="currentColor" stroke-width="3" stroke-linecap="round" stroke-linejoin="round"/>
                <path d="M10 8 L16 14 L22 8" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" opacity="0.5"/>
              </svg>
            </span>
            <span>ETHX Protocol</span>
          </a>

          <nav class="nav" id="nav-main">${navHtml}</nav>

          <div class="nav-right">
            <button class="btn btn-primary" id="connect-btn">
              <span class="acct">Connect wallet</span>
            </button>
            <button class="nav-toggle" id="nav-toggle" aria-label="Menu">
              <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><path d="M4 6h16M4 12h16M4 18h16"/></svg>
            </button>
          </div>
        </div>
      </header>
    `;
    const host = document.getElementById('header-root');
    if (host) host.innerHTML = html;

    bindHeaderEvents();
    renderConnectButton();
  };

  function bannerForNetwork(network) {
    if (network === 'mainnet') return '';
    if (network === 'local')
      return `<div class="net-banner">Local Hardhat. Addresses are not stable across restarts.</div>`;
    return `<div class="net-banner testnet">${network.toUpperCase()} testnet. Do not send mainnet ETH.</div>`;
  }

  function bindHeaderEvents() {
    const connect = document.getElementById('connect-btn');
    if (connect) connect.onclick = async () => {
      try {
        if (window.STRC.web3.account()) {
          // Toggle disconnect on second click
          window.STRC.web3.disconnect();
        } else {
          await window.STRC.web3.connect();
        }
      } catch (e) {
        ui.toast({ kind: 'danger', title: 'Connect failed', body: e.message || String(e) });
      }
    };

    const toggle = document.getElementById('nav-toggle');
    if (toggle) toggle.onclick = () => {
      const nav = document.getElementById('nav-main');
      if (nav) nav.classList.toggle('open');
    };

    window.STRC.web3.onAccount(renderConnectButton);
  }

  function renderConnectButton() {
    const btn = document.getElementById('connect-btn');
    if (!btn) return;
    const acct = window.STRC.web3.account();
    if (!acct) {
      btn.innerHTML = '<span class="acct">Connect wallet</span>';
      btn.classList.remove('btn-ghost', 'btn-secondary');
      btn.classList.add('btn-primary');
    } else {
      btn.innerHTML = `<span class="acct">${window.STRC_FMT.fmtAddr(acct)}</span>`;
      btn.classList.remove('btn-primary', 'btn-secondary');
      btn.classList.add('btn-ghost');
    }
  }

  /* ---- Footer -------------------------------------------- */

  ui.renderFooter = function () {
    const C = window.STRC_CONFIG;
    const inDocs = window.location.pathname.includes('/docs/');
    const prefix = inDocs ? '../' : '';
    const year = new Date().getFullYear();
    const html = `
      <footer class="site-footer">
        <div class="container">
          <div class="footer-brand">
            <a class="brand" href="${prefix}index.html">
              <span class="brand-mark" aria-hidden="true">
                <svg viewBox="0 0 32 32" fill="none" xmlns="http://www.w3.org/2000/svg">
                  <path d="M6 11 L16 21 L26 11" stroke="currentColor" stroke-width="3" stroke-linecap="round" stroke-linejoin="round"/>
                  <path d="M10 8 L16 14 L22 8" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" opacity="0.5"/>
                </svg>
              </span>
              <span>ETHX Protocol</span>
            </a>
            <p>Two tokens, one protocol. A par-stable senior token and a yield-bearing equity token that share an honest waterfall on Ethereum.</p>
            <form class="footer-subscribe" onsubmit="event.preventDefault(); this.querySelector('button').textContent='Thanks';">
              <input type="email" placeholder="your@email.com" aria-label="Email"/>
              <button type="submit">Get updates</button>
            </form>
          </div>

          <div class="footer-col">
            <h4>Protocol</h4>
            <a href="${prefix}index.html">Overview</a>
            <a href="${prefix}earn.html">Earn</a>
            <a href="${prefix}mint.html">Mint</a>
            <a href="${prefix}withdraw.html">Withdraw</a>
            <a href="${prefix}stats.html">Transparency</a>
          </div>

          <div class="footer-col">
            <h4>Docs</h4>
            <a href="${prefix}docs/index.html">Read the docs</a>
            <a href="${prefix}docs/whitepaper.html">Whitepaper</a>
            <a href="${prefix}docs/yield.html">How yield works</a>
            <a href="${prefix}docs/risk.html">Risk disclosures</a>
            <a href="${prefix}docs/security.html">Security and audits</a>
          </div>

          <div class="footer-col">
            <h4>Community</h4>
            <a href="${C.meta.socials.x}" target="_blank" rel="noopener">X</a>
            <a href="${C.meta.socials.github}" target="_blank" rel="noopener">GitHub</a>
            <a href="${prefix}governance.html">Governance</a>
          </div>

          <div class="footer-bottom" style="grid-column: 1 / -1;">
            <span>© ${year} ${C.meta.protocolName}. Nothing here is an offer, solicitation, or guarantee of yield.</span>
            <span class="mono">network: ${C.network} · chainId: ${C.chain.id}</span>
          </div>
        </div>
      </footer>
    `;
    const host = document.getElementById('footer-root');
    if (host) host.innerHTML = html;
  };

  /* ---- Toasts -------------------------------------------- */

  function ensureToastRoot() {
    let root = document.getElementById('toast-root');
    if (!root) {
      root = document.createElement('div');
      root.id = 'toast-root';
      document.body.appendChild(root);
    }
    return root;
  }

  ui.toast = function ({ kind = 'info', title = '', body = '', link = '', sticky = false, ttl = 5000 } = {}) {
    const root = ensureToastRoot();
    const el = document.createElement('div');
    el.className = `toast ${kind === 'danger' ? 'danger' : kind === 'warn' ? 'warn' : kind === 'success' ? 'success' : ''}`;
    el.innerHTML = renderToastBody({ kind, title, body, link });
    root.appendChild(el);
    if (!sticky) setTimeout(() => el.remove(), ttl);
    return el;
  };

  ui.toastUpdate = function (el, { kind, title, body, link, sticky = false, ttl = 5000 }) {
    if (!el) return ui.toast({ kind, title, body, link, sticky, ttl });
    el.className = `toast ${kind === 'danger' ? 'danger' : kind === 'warn' ? 'warn' : kind === 'success' ? 'success' : ''}`;
    el.innerHTML = renderToastBody({ kind, title, body, link });
    if (!sticky) setTimeout(() => el.remove(), ttl);
    return el;
  };

  function renderToastBody({ kind, title, body, link }) {
    const icon = {
      info: '●',
      success: '✓',
      warn: '!',
      danger: '✕',
    }[kind] || '●';
    return `
      <span class="mono" style="opacity:.85;">${icon}</span>
      <div>
        ${title ? `<div style="font-weight:600;">${title}</div>` : ''}
        ${body  ? `<div class="text-muted">${body}</div>` : ''}
        ${link  ? `<div style="margin-top:4px;"><a href="${link}" target="_blank" rel="noopener" class="text-sage">view transaction</a></div>` : ''}
      </div>
    `;
  }

  /* ---- Misc ---------------------------------------------- */

  ui.copy = async function (text, btn) {
    try {
      await navigator.clipboard.writeText(text);
      if (btn) {
        const orig = btn.textContent;
        btn.textContent = 'Copied';
        setTimeout(() => { btn.textContent = orig; }, 1200);
      }
    } catch {
      ui.toast({ kind: 'warn', title: 'Copy failed', body: 'Select & copy manually.' });
    }
  };

  ui.requireConfigured = function (addrName) {
    if (!window.STRC_CONFIG.contracts[addrName]) {
      ui.toast({
        kind: 'warn',
        title: 'Not deployed yet',
        body: `${addrName} address is not configured for ${window.STRC_CONFIG.network}.`,
      });
      return false;
    }
    return true;
  };

  ui.disableIfNotReady = function (selectors = []) {
    if (window.STRC_CONFIG.isReady()) return;
    selectors.forEach((sel) => {
      document.querySelectorAll(sel).forEach((el) => {
        el.setAttribute('disabled', 'true');
        el.setAttribute('aria-disabled', 'true');
        el.title = 'Contracts not configured for this network yet';
      });
    });
  };

  window.STRC = window.STRC || {};
  window.STRC.ui = ui;
})();
