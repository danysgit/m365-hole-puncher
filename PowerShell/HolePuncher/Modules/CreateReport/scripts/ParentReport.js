window.addEventListener('DOMContentLoaded', () => {
    const darkMode = getJsonData('dark-mode-flag') === true;

    applyScopeAttributes();
    localizeDates();
    mountDarkMode(darkMode, "Parent Report");
});

/**
 * Presentation-only enhancement of the executive summary: turns the plain
 * product/count table into an overall score, per-product KPI cards and stacked bars.
 * Counts are read from the table already in the page; no results are recomputed.
 */
const buildExecDashboard = () => {
    const table = document.querySelector('.exec-table');
    const host = document.querySelector('.exec-summary');
    if (!table || !host) return;

    const products = Array.from(table.querySelectorAll('tbody tr')).map(tr => {
        const c = Array.from(tr.children).map(td => td.textContent.trim());
        return { name: c[0], pass: +c[1] || 0, warn: +c[2] || 0, fail: +c[3] || 0, manual: +c[4] || 0 };
    });
    if (!products.length) return;

    const sum = k => products.reduce((a, p) => a + p[k], 0);
    const total = { pass: sum('pass'), warn: sum('warn'), fail: sum('fail'), manual: sum('manual') };
    const automated = total.pass + total.warn + total.fail;
    const score = automated ? Math.round(100 * total.pass / automated) : null;

    const bar = p => {
        const n = p.pass + p.warn + p.fail + p.manual;
        if (!n) return '<div class="stack stack-empty" title="No controls"></div>';
        const seg = (k, label) => p[k] ? `<span class="seg seg-${k}" style="flex:${p[k]}" title="${label}: ${p[k]}"></span>` : '';
        return `<div class="stack" role="img" aria-label="${p.pass} compliant, ${p.warn} fix recommended, ${p.fail} fix required, ${p.manual} check manually">` +
            seg('pass', 'Compliant') + seg('warn', 'Fix recommended') + seg('fail', 'Fix required') + seg('manual', 'Check manually') + '</div>';
    };
    const esc = s => s.replace(/[&<>"]/g, ch => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[ch]));
    const legend = p => `<div class="kpi-legend"><span class="dot dot-pass"></span>${p.pass}<span class="dot dot-warn"></span>${p.warn}` +
        `<span class="dot dot-fail"></span>${p.fail}<span class="dot dot-manual"></span>${p.manual}</div>`;

    const scoreClass = score === null ? 'na' : score >= 80 ? 'good' : score >= 50 ? 'mid' : 'bad';
    const dash = document.createElement('div');
    dash.className = 'exec-dashboard';
    dash.innerHTML =
        `<div class="score-card score-${scoreClass}"><div class="score-value">${score === null ? 'n/a' : score + '%'}</div>` +
        `<div class="score-label">Overall conformance<br><small>${total.pass} of ${automated} automated checks passed</small></div></div>` +
        `<div class="overall-stack">${bar(total)}${legend(total)}</div>` +
        `<div class="kpi-grid">` + products.map(p => `<div class="kpi-card"><h3>${esc(p.name)}</h3>${bar(p)}${legend(p)}</div>`).join('') + `</div>`;

    const totals = host.querySelector('.exec-totals');
    // Keep the original table for screen readers / printing fallbacks, but hide it visually.
    table.classList.add('exec-table-source');
    (totals || host.querySelector('h2')).insertAdjacentElement('afterend', dash);
};

window.addEventListener('DOMContentLoaded', buildExecDashboard);

/** Adds the "prepared by" placeholder to the cover (consultant fills this in, or edits the HTML). */
window.addEventListener('DOMContentLoaded', () => {
    const cover = document.querySelector('.cover');
    if (!cover || cover.querySelector('.cover-prepared')) return;
    const p = document.createElement('p');
    p.className = 'cover-prepared';
    p.innerHTML = 'Prepared by: <span contenteditable="true" spellcheck="false">[Consultant name / firm]</span>';
    cover.appendChild(p);
});
