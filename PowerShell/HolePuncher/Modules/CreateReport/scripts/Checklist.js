/**
 * Report enhancements: local-time dates, plain-language severity labels and an admin checklist.
 * Checklist state is saved in the browser (localStorage) per report and can be exported to CSV.
 */
const SEVERITY_LABELS = {
    "Shall": { label: "Critical", action: "Required. Fix this now." },
    "Should": { label: "Recommended", action: "Best practice. Fix when you can." },
    "Shall/Not-Implemented": { label: "Critical (manual check)", action: "Required. Cannot be checked automatically, verify it by hand." },
    "Should/Not-Implemented": { label: "Recommended (manual check)", action: "Best practice. Cannot be checked automatically, verify it by hand." },
    "Shall/3rd Party": { label: "Critical (third party)", action: "Required. Confirm with your third-party provider." },
    "Should/3rd Party": { label: "Recommended (third party)", action: "Best practice. Confirm with your third-party provider." }
};

const CHECKLIST_STATUSES = [
    ["open", "Open"],
    ["in-progress", "In progress"],
    ["resolved", "Resolved"],
    ["not-necessary", "Not necessary"]
];

const localizeDates = () => {
    document.querySelectorAll("time.local-date[datetime]").forEach(el => {
        const d = new Date(el.getAttribute("datetime"));
        if (isNaN(d)) return;
        try {
            el.textContent = d.toLocaleString(undefined, { year: "numeric", month: "long", day: "numeric", hour: "numeric", minute: "2-digit", timeZoneName: "short" });
        } catch (e) { /* keep the server-rendered text */ }
    });
};

const relabelCriticality = () => {
    document.querySelectorAll(".policy-data tr").forEach(row => {
        if (row.querySelector("th")) return;
        const cell = row.children[3];
        if (!cell) return;
        const info = SEVERITY_LABELS[cell.textContent.trim()];
        if (!info) return;
        cell.innerHTML = "";
        const label = document.createElement("strong");
        label.textContent = info.label;
        const action = document.createElement("div");
        action.className = "severity-action";
        action.textContent = info.action;
        cell.append(label, action);
    });
};

const buildChecklist = () => {
    const meta = getJsonData("report-meta-json") || {};
    const prefix = `holepuncher:${meta.uuid || "report"}:${meta.product || ""}:`;
    const load = (id) => { try { return JSON.parse(localStorage.getItem(prefix + id)) || {}; } catch (e) { return {}; } };
    const save = (id, v) => { try { localStorage.setItem(prefix + id, JSON.stringify(v)); } catch (e) { /* storage unavailable */ } };

    const progress = document.createElement("div");
    progress.className = "checklist-progress";
    const exportBtn = document.createElement("button");
    exportBtn.type = "button";
    exportBtn.textContent = "Export checklist (CSV)";
    const rows = [];

    const updateProgress = () => {
        const actionable = rows.filter(r => r.row.dataset.status !== "pass" && r.row.dataset.status !== "deleted");
        const done = actionable.filter(r => r.select.value === "resolved" || r.select.value === "not-necessary").length;
        progress.textContent = `Checklist: ${done} of ${actionable.length} findings resolved or marked not necessary`;
    };

    document.querySelectorAll(".policy-data").forEach(table => {
        table.querySelectorAll("tr").forEach(row => {
            const header = row.querySelector("th");
            if (header) { const th = document.createElement("th"); th.textContent = "Admin status"; row.appendChild(th); return; }
            const id = row.children[0].textContent.trim();
            const saved = load(id);
            const td = document.createElement("td");
            td.className = "checklist-cell";
            const select = document.createElement("select");
            select.setAttribute("aria-label", `Status for ${id}`);
            CHECKLIST_STATUSES.forEach(([v, t]) => select.add(new Option(t, v)));
            select.value = saved.status || "open";
            const note = document.createElement("input");
            note.type = "text";
            note.placeholder = "Note";
            note.setAttribute("aria-label", `Note for ${id}`);
            note.value = saved.note || "";
            const sync = () => {
                row.dataset.checklist = select.value;
                save(id, { status: select.value, note: note.value });
                updateProgress();
            };
            select.addEventListener("change", sync);
            note.addEventListener("input", sync);
            td.append(select, note);
            row.appendChild(td);
            row.dataset.checklist = select.value;
            rows.push({ id, row, select, note });
        });
    });
    if (!rows.length) return;

    exportBtn.addEventListener("click", () => {
        const esc = (v) => `"${String(v).replace(/"/g, '""')}"`;
        const lines = [["Control ID", "Requirement", "Result", "Severity", "Admin status", "Note"].map(esc).join(",")];
        rows.forEach(r => {
            const c = r.row.children;
            lines.push([r.id, c[1].textContent.trim(), c[2].textContent.trim(), c[3].querySelector("strong") ? c[3].querySelector("strong").textContent : c[3].textContent.trim(),
                r.select.options[r.select.selectedIndex].text, r.note.value].map(esc).join(","));
        });
        const a = document.createElement("a");
        a.href = URL.createObjectURL(new Blob([lines.join("\r\n")], { type: "text/csv" }));
        a.download = `${meta.product || "report"}-checklist.csv`;
        a.click();
        URL.revokeObjectURL(a.href);
    });

    const bar = document.createElement("div");
    bar.className = "checklist-bar";
    bar.append(progress, exportBtn);
    const first = document.querySelector(".policy-data");
    first.parentNode.insertBefore(bar, first);
    updateProgress();
};
