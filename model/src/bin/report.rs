//! Turns LibreLane's metrics into the results table, so no number is typed by hand.
//! Usage, from the model folder: cargo run --bin report
//! Reads ../reports/{small,fast}/metrics.json. Prints a Markdown table and writes
//! ../ui/results.js for the web page.
//!
//! metrics.json is one flat list of "name": value, with one entry per line, so reading it
//! line by line is enough and no JSON library is needed.

use std::{collections::HashMap, fs};

/// Label, metric name, unit, digits after the point.
const ROWS: [(&str, &str, &str, usize); 21] = [
    ("Cell area", "design__instance__area__stdcell", "µm²", 0),
    ("Cells", "design__instance__count__stdcell", "", 0),
    ("Chip area with margin", "design__die__area", "µm²", 0),
    ("Core area", "design__core__area", "µm²", 0),
    ("Final core utilisation", "design__instance__utilization", "", 3),
    ("Wire length", "route__wirelength", "µm", 0),
    ("Setup slack, worst corner", "timing__setup__ws", "ns", 3),
    ("Setup slack, slow (100C, 1.60 V)", "timing__setup__ws__corner:nom_ss_100C_1v60", "ns", 3),
    ("Setup slack, typical (25C, 1.80 V)", "timing__setup__ws__corner:nom_tt_025C_1v80", "ns", 3),
    ("Setup slack, quick (-40C, 1.95 V)", "timing__setup__ws__corner:nom_ff_n40C_1v95", "ns", 3),
    ("Hold slack, worst corner", "timing__hold__ws", "ns", 3),
    ("Setup violations", "timing__setup_vio__count", "", 0),
    ("Hold violations", "timing__hold_vio__count", "", 0),
    ("Max slew violations", "design__max_slew_violation__count", "", 0),
    ("Max capacitance violations", "design__max_cap_violation__count", "", 0),
    ("Max fanout violations", "design__max_fanout_violation__count", "", 0),
    ("DRC errors, Magic", "magic__drc_error__count", "", 0),
    ("DRC errors, KLayout", "klayout__drc_error__count", "", 0),
    ("LVS errors", "design__lvs_error__count", "", 0),
    ("Antenna violating nets", "antenna__violating__nets", "", 0),
    ("Estimated power", "power__total", "W", 4),
];

fn read(version: &str) -> HashMap<String, String> {
    let path = format!("../reports/{version}/metrics.json");
    let text = fs::read_to_string(&path).unwrap_or_else(|e| panic!("{path}: {e}"));
    text.lines()
        .filter_map(|line| line.trim().trim_end_matches(',').rsplit_once("\": "))
        .map(|(name, value)| (name.trim_start_matches('"').to_string(), value.to_string()))
        .collect()
}

fn show(metrics: &HashMap<String, String>, name: &str, digits: usize) -> String {
    match metrics.get(name).map(|v| v.parse::<f64>()) {
        Some(Ok(v)) => format!("{v:.digits$}"),
        _ => "not reported".to_string(), // never a silent zero
    }
}

fn main() {
    let (small, fast) = (read("small"), read("fast"));
    println!("| Result | Small | Fast |\n|---|---|---|");
    let mut page = String::from("// Written by model/src/bin/report.rs from reports/. Do not edit.\nconst RESULTS = [\n");
    for (label, name, unit, digits) in ROWS {
        let (s, f) = (show(&small, name, digits), show(&fast, name, digits));
        let label = if unit.is_empty() { label.to_string() } else { format!("{label} ({unit})") };
        println!("| {label} | {s} | {f} |");
        page += &format!("  [\"{label}\", \"{s}\", \"{f}\"],\n");
    }
    // The die is given as "x0 y0 x1 y1" in micrometres. The page needs the widths, for the scale.
    let width = |m: &HashMap<String, String>| {
        let corners = m["design__die__bbox"].trim_matches('"').to_string();
        corners.split(' ').nth(2).unwrap().to_string()
    };
    page += &format!("];\nconst DIE_WIDTH_UM = [{}, {}];\n", width(&small), width(&fast));
    fs::write("../ui/results.js", page).expect("could not write ui/results.js");
}
