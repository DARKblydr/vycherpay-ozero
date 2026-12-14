import json, math
from pathlib import Path

root = Path(__file__).resolve().parent.parent
tree = json.loads((root / "data" / "rpg_tree.json").read_text(encoding="utf-8"))
cfg = json.loads((root / "data" / "rpg_config.json").read_text(encoding="utf-8"))
nodes = tree["nodes"]
by_id = {n["id"]: n for n in nodes}

def xp_for(level):
    if level < 1 or level >= int(cfg["max_level"]):
        return 0.0
    return round(100.0 * (level ** 2.5) * (1.0 + level / 250.0) ** 2)

total_xp = 0.0
rows = []
for level in range(1, 1001):
    total_xp += xp_for(level)
    if level in (1, 2, 5, 10, 25, 50, 100, 250, 500, 1000):
        rows.append({
            "level": level,
            "xp_to_next": xp_for(level),
            "cumulative_xp": total_xp,
            "minutes_at_67_lps": total_xp / (67.0 * float(cfg["xp_per_liter"])) / 60.0,
            "minutes_at_450_lps": total_xp / (450.0 * float(cfg["xp_per_liter"])) / 60.0,
        })

reached = {n["id"] for n in nodes if not n.get("requires")}
changed = True
while changed:
    changed = False
    for node in nodes:
        if node["id"] in reached:
            continue
        if all(req in reached for req in node.get("requires", [])):
            reached.add(node["id"])
            changed = True

points_at = lambda level: int(cfg["points_per_level"]) * (level - 1) + int(cfg["points_per_milestone"]) * ((level - 1) // int(cfg["points_every"]))
tree_cost = sum(int(n["max_rank"]) * int(n["cost"]) for n in nodes)
report = {
    "formula": cfg["xp_formula"],
    "max_level": cfg["max_level"],
    "xp_per_liter": cfg["xp_per_liter"],
    "levels": rows,
    "tree": {
        "nodes": len(nodes),
        "branches": len(tree["branches"]),
        "max_rank_cost": tree_cost,
        "reachable": len(reached),
        "unreachable": sorted(set(by_id) - reached),
        "points_at_50": points_at(50),
        "points_at_110": points_at(110),
        "points_at_198": points_at(198),
    },
    "notes": [
        "XP(L) считается во float64; на L=99999 опыт не начисляется.",
        "Время — только активное вычерпывание, без магазина и событий.",
        "Один узел стоит cost очков за каждый ранг; очки за уровни и каждые 10 уровней."
    ]
}
(root / "data" / "rpg_balance_report.json").write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
print(json.dumps(report, ensure_ascii=False, indent=2))
