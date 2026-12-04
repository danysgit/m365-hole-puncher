/**
 * Adds the red, green, yellow, and gray coloring to the individual report pages.
 */
/**
 * Plain-language labels for result values. The underlying values stay the same
 * (Pass, Fail, Warning...) so filters, JSON output and config files keep working.
 */
const statusLabel = (status, state) => {
    if (status === "Not licensed") return ["Needs license", "Could not be checked because the tenant is missing a license. See the License columns."];
    if (status === "Omitted") return ["Excluded", "An admin excluded this policy in the config file."];
    const labels = {
        pass: ["Compliant", "The tenant meets this policy."],
        fail: ["Fix required", "The tenant does not meet a required policy. Fix these first."],
        warning: ["Fix recommended", "The tenant does not meet a recommended policy."],
        manual: ["Check manually", "This setting cannot be checked automatically. Verify it by hand."],
        error: ["Could not check", "The tool could not collect the data for this check, usually a permission or module problem."],
        incorrect: ["Marked incorrect", "An admin marked this result as wrong in the config file."]
    };
    return labels[state] || null;
}

const colorRows = () => {
    // Tags each policy row with data-status and turns the status cell into a colored pill.
    // Colors live in CSS (Main.css), keyed on [data-status].
    const rows = document.querySelectorAll(".policy-data tr");
    const requirementCol = 1;
    const statusCol = 2;
    const criticalityCol = 3;
    for (let i = 0; i < rows.length; i++) {
        try {
            const cells = rows[i].children;
            const statusCell = cells[statusCol];
            if (!statusCell || rows[i].querySelector("th")) continue;
            const status = statusCell.innerHTML.trim();
            const criticality = cells[criticalityCol] ? cells[criticalityCol].innerHTML : "";
            let state = null;
            if (cells[requirementCol].innerHTML.startsWith("[DELETED]")) state = "deleted";
            else if (status.startsWith("Bug")) state = "error";
            else if (status === "Fail") state = "fail";
            else if (status === "Warning") state = "warning";
            else if (status === "Pass") state = "pass";
            else if (status === "Omitted") state = "manual";
            else if (status === "Not licensed") state = "manual";
            else if (status === "Incorrect result") state = "incorrect";
            else if (criticality.includes("Not-Implemented") || criticality.includes("3rd Party")) state = "manual";
            else if (status.includes("Error")) state = "error";
            if (state) {
                rows[i].dataset.status = state;
                if (!statusCell.querySelector(".pill")) {
                    const pill = document.createElement("span");
                    pill.className = "pill pill-" + state;
                    const label = statusLabel(status, state);
                    pill.innerHTML = label ? label[0] : statusCell.innerHTML;
                    if (label) pill.title = label[1];
                    statusCell.innerHTML = "";
                    statusCell.appendChild(pill);
                }
            }
        }
        catch (error) {
            console.error(`Error in colorRows, i = ${i}`, error);
        }
    }
}

/**
 * For each table present in a report, the function adds scope attributes for columns and rows. 
 */
const applyScopeAttributes = () => {
    try {
        const tables = document.querySelectorAll("table");
        for(let i = 0; i < tables.length; i++) {
            // each table has two children, <colgroup> and <tbody>
            let table = tables[i];
            if(!table) continue;

            const isExpandableTable = (
                table.classList.contains("caps_table") ||
                table.classList.contains("riskyApps_table") ||
                table.classList.contains("riskyThirdPartySPs_table")
            );

            if (isExpandableTable) {
                const thead = table.querySelector("thead");
                const tbody = table.querySelector("tbody");
                if (!thead || !tbody) continue;

                /**
                 * <thead> contains contains a single <tr> with <th> elements, label each with scope="col"
                 * 
                 * <tbody> contains multiple <tr>, each <tr> represents a row.
                 * For each <tr>, the first <td> should be labeled as scope="row", leave the rest
                 */
                const cols = thead.querySelectorAll("th");
                cols.forEach(col => col.setAttribute("scope", "col"));

                const rows = tbody.querySelectorAll("tr");
                rows.forEach(row => {
                    const td = row.querySelectorAll("td");
                    // The expand/collapse button is set to td[0], use td[1] for scope="row" since its the "Name" column
                    if (td.length > 0) td[1].setAttribute("scope", "row");
                })
            }
            else {
                const tbody = table.querySelector("tbody");
                if (!tbody || !tbody.children || tbody.children.length === 0) continue;

                /**
                * the first <tr> in <tbody> represents columns. Label each nested <th> as scope="col"
                * 
                * second <tr> + ... are the rows
                * for each <tr>, the first <td> should be labeled as scope="row", leave the rest
                */
                const colRow = tbody.children[0];
                const cols = colRow.querySelectorAll("th");
                cols.forEach(col => col.setAttribute("scope", "col"));

                for (let tr = 1; tr < tbody.children.length; tr++) {
                    const td = tbody.children[tr].querySelectorAll("td");
                    // An expand/collapse control in td[0] shifts the row header to td[1].
                    const hasExpandButton = table.classList.contains("expandable-policy-rows");
                    if (td.length > 0) td[hasExpandButton ? 1 : 0].setAttribute("scope", "row");
                }
            }
        }
    }
    catch (error) {
        console.error(`Error in applyScopeAttributes, ${error}`);
    }
}

/**
 * Creates a chevron <img> icon for right/down arrows.
 *
 * @param {string} direction - Direction of the chevron arrow.
 * @param {number} width - Icon width in pixels.
 * @returns {HTMLImageElement} An <img> element.
 */
const createChevronIcon = (direction, width) => {
    const img = document.createElement("img");
    const map = {
        right: { src: "images/angle-right-solid.svg", alt: "Chevron arrow pointing right" },
        down: { src: "images/angle-down-solid.svg", alt: "Chevron arrow pointing down" }
    };

    const metadata = map[direction] || map.right;
    img.setAttribute("src", metadata.src);
    img.setAttribute("alt", metadata.alt);
    img.style.width = `${width}px`;
    return img;
};

/**
 * Creates a generic row-action button with custom content (img/span/etc.).
 *
 * @param {Object} options - Button configuration.
 * @param {string} options.title - Button title.
 * @param {string} options.className - Optional CSS class for the button.
 * @param {number} [options.rowIndex] - The row index (0-indexed, not counting the header row).
 * @param {boolean} options.expanded - Whether the related row is expanded.
 * @param {function} options.onClick - Click event handler for the button.
 * @param {function} options.contentBuilder - Returns the content Node for the button.
 * @returns {HTMLButtonElement} The configured button.
 */
const createRowActionButton = ({ title, className, rowIndex, expanded, onClick, contentBuilder }) => {
    const btn = document.createElement("button");
    btn.type = "button";
    btn.title = title;
    if (rowIndex !== undefined) btn.rowNumber = rowIndex;
    btn.setAttribute("aria-label", title);
    btn.setAttribute("aria-expanded", expanded.toString());
    btn.addEventListener("click", onClick);
    if (className) btn.classList.add(className);

    const content = contentBuilder();
    if (content) btn.appendChild(content);
    return btn;
};
