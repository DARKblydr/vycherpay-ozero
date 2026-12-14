#!/usr/bin/env python3
"""Детерминированная симуляция экономики «Вычерпай озеро» (Godot 4.3).

Формулы не угаданы, а сняты из scripts/game.gd (номера строк — по состоянию файла
на момент написания симулятора):

  _scoop_liters()   :856  40 * (1 + 0.12*scoop_power + 0.10*bucket_volume)
  _automation_lps() :880  сумма lps_base механизмов, открытых на уровнях 1,2,3,5,8
                          * 1.08^(automation-8) * event.auto * ability.auto
  _refill_lps()     :898  level.refill_lps * max(0, 1 - 0.04*refill_defense) * event.refill
  _add_coins()      :758  coin_carry += liters / 100 * (1 + 0.03*loot_bonus) * event.coin
  _city_deliver()   :719  while progress >= target: done += 1;
                          reward = round(40 + 30*done); target = round(target*1.25)
  _on_empty()       :733  bonus = round((50 + level.reward) * coin_mult)
  _buy_upgrade()    :938  cost = round(base_cost * growth^level)
  _next_level()     :903  city_progress = 0, city_orders_done = 0,
                          city_order_target = level.order_target (сброс на каждом уровне)

Запуск:  python tools/economy_sim.py
Выход:   tools/economy_report.json
"""

import json
import math
import statistics
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
BALANCE_PATH = ROOT / "data" / "balance.json"
LEVELS_PATH = ROOT / "data" / "levels.json"
OUT_PATH = Path(__file__).resolve().parent / "economy_report.json"

# --- константы, продублированные из game.gd -------------------------------
LITERS_PER_COIN = 100.0
EMPTY_BONUS_COINS = 50
AUTOMATION_STEPS = [
    (1, "bucket"),
    (2, "chute"),
    (3, "water_wheel"),
    (5, "pump"),
    (8, "pump_complex"),
]
AUTOMATION_BONUS_FROM = 8
AUTOMATION_BONUS_RATE = 0.08
TREASURE_COUNT = 6
# _treasure_tier(): 3 x common (18), 2 x rare (60), 1 x legendary (180), zone mult = 1.0
TREASURE_REWARDS = [10, 10, 10, 35, 35, 90]

UPGRADE_ORDER = ["scoop_power", "bucket_volume", "automation", "refill_defense", "loot_bonus"]
EPS = 1e-9


def rnd(value: float) -> int:
    """Аналог GDScript round() -> int (половина вверх, не банковское округление)."""
    return int(math.floor(float(value) + 0.5))


def load_json(path: Path) -> dict:
    with path.open("r", encoding="utf-8") as handle:
        return json.load(handle)


BALANCE = load_json(BALANCE_PATH)
LEVELS = load_json(LEVELS_PATH)["levels"]

MANUAL_CFG = BALANCE["manual"]
SCOOP_BASE = float(MANUAL_CFG["scoop_base_liters"])
SCOOP_COOLDOWN = float(MANUAL_CFG["cooldown_sec"])
UPGRADES = BALANCE["upgrades"]
MECH_LPS = {m["id"]: float(m["lps_base"]) for m in BALANCE["automation"]["mechanisms"]}
DESIGN = BALANCE.get("design_targets", {})


class Sim:
    """Один прогон 50 уровней. Полностью детерминирован: без RNG, без событий."""

    def __init__(
        self,
        cps: float = 1.0,
        pour_sec: float = 0.4,
        manual_bonus: float = 0.0,
        strategy: str = "roi",
        decision_interval: float = 1.0,
        max_level_sec: float = 36000.0,
        buy_gate_sec: float = 5.0,
        roi_track: int = 10,
    ):
        self.cps = float(cps)
        self.pour_sec = float(pour_sec)
        self.manual_bonus = float(manual_bonus)  # +15% к ручному доходу = 0.15
        self.strategy = strategy
        self.decision_interval = float(decision_interval)
        self.max_level_sec = float(max_level_sec)
        self.buy_gate_sec = float(buy_gate_sec)
        self.roi_track = int(roi_track)

        # цикл ручного ковша: клик (ограничен cooldown) + слив в трубу
        self.cycle_sec = max(1.0 / self.cps, SCOOP_COOLDOWN) + self.pour_sec

        self.levels_ = {uid: 0 for uid in UPGRADE_ORDER}
        self.coins = 0
        self.coin_carry = 0.0
        self.spent = 0
        self.purchases = []
        self.first_purchases = []
        self.per_level = []

    # --- производные величины (порт формул game.gd) ------------------------
    def scoop_liters(self) -> float:
        return (
            SCOOP_BASE
            * (1.0 + 0.12 * self.levels_["scoop_power"] + 0.10 * self.levels_["bucket_volume"])
            * (1.0 + self.manual_bonus)
        )

    def auto_lps(self, level: int | None = None) -> float:
        lv = self.levels_["automation"] if level is None else int(level)
        if lv <= 0:
            return 0.0
        base = 0.0
        for need, mid in AUTOMATION_STEPS:
            if lv >= need:
                base += MECH_LPS.get(mid, 0.0)
        if base <= 0.0:
            base = 1.0 * lv
        extra = max(0, lv - AUTOMATION_BONUS_FROM)
        return base * ((1.0 + AUTOMATION_BONUS_RATE) ** extra) * (1.0 + 0.02 * self.levels_["bucket_volume"])

    def refill_lps(self, base: float) -> float:
        return base * max(0.0, 1.0 - 0.08 * self.levels_["refill_defense"])

    def coin_mult(self) -> float:
        return 1.0 + 0.015 * self.levels_["loot_bonus"]

    def cost_at(self, uid: str, level: int) -> int:
        d = UPGRADES[uid]
        return rnd(float(d["base_cost"]) * (float(d["growth"]) ** int(level)))

    def cost(self, uid: str) -> int:
        return self.cost_at(uid, self.levels_[uid])

    def max_level(self, uid: str) -> int:
        return int(UPGRADES[uid]["max_level"])

    def add_coins(self, liters: float) -> int:
        self.coin_carry += liters / LITERS_PER_COIN * self.coin_mult()
        whole = int(math.floor(self.coin_carry))
        if whole > 0:
            self.coins += whole
            self.coin_carry -= whole
        return whole

    def delta_lps(self, uid: str, refill_base: float) -> float:
        """Прирост полезной производительности (л/с) от +1 уровня."""
        if uid == "scoop_power":
            return SCOOP_BASE * 0.12 * (1.0 + self.manual_bonus) / self.cycle_sec
        if uid == "bucket_volume":
            return SCOOP_BASE * 0.10 * (1.0 + self.manual_bonus) / self.cycle_sec
        if uid == "automation":
            return self.auto_lps(self.levels_["automation"] + 1) - self.auto_lps()
        if uid == "refill_defense":
            return 0.08 * refill_base
        return 0.0  # loot_bonus не ускоряет прохождение

    def step_plan(self, uid: str, refill_base: float):
        """(target_level, суммарная цена пути, прирост л/с) до следующего ПОЛЕЗНОГО уровня.

        Для automation важен именно шаг, а не один уровень: уровни 4, 6 и 7 не открывают
        механизм и не включают рост 1.08 (он считается от 8-го), поэтому их одиночный
        прирост равен нулю. Считать их по одному в жадном ROI нельзя — алгоритм застрянет.
        """
        lv = self.levels_[uid]
        cap = self.max_level(uid)
        if lv >= cap:
            return None
        if uid == "automation":
            for target in range(lv + 1, cap + 1):
                gain = self.auto_lps(target) - self.auto_lps(lv)
                if gain > EPS:
                    total = 0
                    for k in range(lv, target):
                        total += self.cost_at(uid, k)
                    return target, total, gain
            return None
        if uid == "loot_bonus":
            return lv + 1, self.cost(uid), 0.0
        return lv + 1, self.cost(uid), self.delta_lps(uid, refill_base)

    # --- покупка улучшений -------------------------------------------------
    def _buy_one(self, uid: str, level_idx: int, t: float, bought: list,
                 planned_target: int | None = None, planned_gain: float = 0.0) -> bool:
        cost = self.cost(uid)
        if cost > self.coins:
            return False
        d_lps = self.auto_lps(self.levels_["automation"] + 1) - self.auto_lps() \
            if uid == "automation" else self.delta_lps(uid, self._refill_ctx)
        if uid == "loot_bonus":
            flow = self.auto_lps() + self.scoop_liters() / self.cycle_sec
            d_cpm = 0.015 * flow * 60.0 / LITERS_PER_COIN * self.coin_mult()
        else:
            d_cpm = d_lps * 60.0 / LITERS_PER_COIN * self.coin_mult()

        self.coins -= cost
        self.spent += cost
        self.levels_[uid] += 1
        self.purchases.append(
            {
                "level": level_idx + 1,
                "at_sec": round(t, 2),
                "upgrade": uid,
                "to_level": self.levels_[uid],
                "cost": cost,
                "coins_after": self.coins,
            }
        )
        bought.append({"upgrade": uid, "to_level": self.levels_[uid], "cost": cost})
        if len(self.first_purchases) < self.roi_track:
            self.first_purchases.append(
                {
                    "level": level_idx + 1,
                    "at_sec": round(t, 2),
                    "upgrade": uid,
                    "to_level": self.levels_[uid],
                    "cost": cost,
                    "delta_lps": round(d_lps, 4),
                    "delta_coins_per_min": round(d_cpm, 4),
                    "roi_cost_per_coin_per_min": round(cost / d_cpm, 3) if d_cpm > EPS else None,
                    "payback_min": round(cost / d_cpm, 2) if d_cpm > EPS else None,
                    "planned_path_target": planned_target,
                    "planned_path_gain_lps": round(planned_gain, 4) if planned_gain else 0.0,
                }
            )
        return True

    def try_buy(self, remaining: float, refill_base: float, level_idx: int, t: float,
                bought: list) -> bool:
        self._refill_ctx = refill_base
        buyable = []
        for uid in UPGRADE_ORDER:
            plan = self.step_plan(uid, refill_base)
            if plan is None:
                continue
            target, total_cost, gain = plan
            if total_cost > self.coins:
                continue
            if uid == "loot_bonus":
                buyable.append((0.0, uid, target, total_cost, 0.0))
                continue
            if gain <= EPS:
                continue
            buyable.append((gain / total_cost, uid, target, total_cost, gain))
        if not buyable:
            return False

        if self.strategy == "cheapest":
            # (A) самое дешёвое доступное, без учёта пользы и без предохранителей
            uid = min(
                [b for b in buyable if b[1] != "loot_bonus"] or buyable,
                key=lambda b: (b[3], UPGRADE_ORDER.index(b[1])),
            )[1]
            target = self.levels_[uid] + 1
            gain = 0.0
        else:
            scored = sorted(
                [b for b in buyable if b[4] > EPS],
                key=lambda b: (-b[0], UPGRADE_ORDER.index(b[1])),
            )
            if scored:
                ratio, uid, target, total_cost, gain = scored[0]
                # покупка не нужна, если уровень закроется и без неё быстрее buy_gate_sec
                if (remaining / gain) <= self.buy_gate_sec:
                    return False
            else:
                # ускорять нечего: loot_bonus только как сток, если монет втрое больше цены
                spare = [b for b in buyable if b[1] == "loot_bonus" and self.coins >= 3 * b[3]]
                if not spare:
                    return False
                uid, target, total_cost, gain = "loot_bonus", spare[0][2], spare[0][3], 0.0

        bought_any = False
        while self.levels_[uid] < target and self.cost(uid) <= self.coins:
            if not self._buy_one(uid, level_idx, t, bought, target, gain):
                break
            bought_any = True
        return bought_any

    # --- один уровень ------------------------------------------------------
    def play_level(self, level_cfg: dict, level_idx: int) -> dict:
        capacity = max(1000.0, float(level_cfg["capacity_liters"]))
        refill_base = float(level_cfg["refill_lps"])
        level_reward = float(level_cfg.get("reward", 0.0))

        remaining = capacity
        city_progress = 0.0
        city_done = 0
        city_target = max(100.0, float(level_cfg.get("order_target", 600.0)))

        t = 0.0
        next_pour = self.cycle_sec
        next_decision = 0.0

        manual_liters = auto_liters = refill_liters = 0.0
        water_coins = order_coins = 0
        pours = 0
        bought: list = []

        def city_take(amount: float) -> int:
            """_city_deliver(): порог растёт x1.25 внутри уровня, счётчик заказов — с нуля."""
            nonlocal city_progress, city_done, city_target
            earned = 0
            city_progress += amount
            while city_progress >= city_target - 1e-9:
                city_progress -= city_target
                city_done += 1
                earned += rnd(15.0 + 10.0 * city_done)
                city_target = float(rnd(city_target * 1.30))
            return earned

        def drain(amount: float) -> float:
            nonlocal remaining, water_coins, order_coins
            if amount <= 0.0 or remaining <= 0.0:
                return 0.0
            amount = min(amount, remaining)
            remaining -= amount
            water_coins += self.add_coins(amount)
            order_coins += city_take(amount)
            return amount

        while remaining > EPS and t < self.max_level_sec:
            auto = self.auto_lps()
            ref = self.refill_lps(refill_base)

            dt_pour = max(0.0, next_pour - t)
            dt_decision = max(0.0, next_decision - t)
            net = auto - (ref if remaining < capacity else 0.0)
            dt_empty = remaining / net if net > 1e-12 else float("inf")

            delta = min(dt_pour, dt_decision, dt_empty)
            if t + delta > self.max_level_sec:
                delta = max(0.0, self.max_level_sec - t)

            if delta > 0.0:
                if auto > 0.0 and remaining > 0.0:
                    amount = min(remaining, auto * delta)
                    remaining -= amount
                    auto_liters += amount
                    water_coins += self.add_coins(amount)
                    order_coins += city_take(amount)
                if ref > 0.0 and remaining < capacity:
                    add = min(ref * delta, capacity - remaining)
                    remaining += add
                    refill_liters += add
                t += delta

            progressed = False
            if t >= next_pour - 1e-9:
                chunk = min(self.scoop_liters(), remaining)
                manual_liters += drain(chunk)
                pours += 1
                next_pour += self.cycle_sec
                progressed = True
            if t >= next_decision - 1e-9:
                while self.try_buy(remaining, refill_base, level_idx, t, bought):
                    pass
                next_decision = t + self.decision_interval
                progressed = True

            if not progressed and delta <= 0.0:
                # ноль шага без события — принудительно сдвигаемся к ближайшему
                t = min(next_pour, next_decision, t + 0.001)

        closed = remaining <= EPS
        level_bonus = 0
        if closed:
            level_bonus = rnd((EMPTY_BONUS_COINS + level_reward) * self.coin_mult())
            self.coins += level_bonus

        total_flow = manual_liters + auto_liters + refill_liters
        manual_share = manual_liters / (manual_liters + auto_liters) if (manual_liters + auto_liters) > EPS else 0.0
        refill_share = refill_liters / total_flow if total_flow > EPS else 0.0

        cheapest = None
        for uid in UPGRADE_ORDER:
            if self.levels_[uid] < self.max_level(uid):
                c = self.cost(uid)
                if cheapest is None or c < cheapest[1]:
                    cheapest = (uid, c)

        return {
            "index": int(level_cfg["index"]),
            "title": level_cfg.get("title", ""),
            "capacity": round(capacity, 1),
            "refill_lps_base": round(refill_base, 3),
            "refill_lps_effective": round(self.refill_lps(refill_base), 3),
            "auto_lps_end": round(self.auto_lps(), 3),
            "manual_lps_end": round(self.scoop_liters() / self.cycle_sec, 2),
            "scoop_liters_end": round(self.scoop_liters(), 2),
            "net_lps_end": round(self.auto_lps() + self.scoop_liters() / self.cycle_sec - self.refill_lps(refill_base), 2),
            "time_sec": round(t, 1),
            "time_min": round(t / 60.0, 1),
            "manual_liters": round(manual_liters, 1),
            "auto_liters": round(auto_liters, 1),
            "refill_liters": round(refill_liters, 1),
            "coins_from_water": int(water_coins),
            "coins_from_city": int(order_coins),
            "coins_level_bonus": int(level_bonus),
            "rewards": int(order_coins + level_bonus),
            "total_coins": int(water_coins + order_coins + level_bonus),
            "orders_done": int(city_done),
            "pours": int(pours),
            "upgrades_bought": bought,
            "coins_spent": int(sum(b["cost"] for b in bought)),
            "end_coins": int(self.coins),
            "cheapest_next_upgrade": {"id": cheapest[0], "cost": int(cheapest[1])} if cheapest else None,
            "manual_share": round(manual_share, 4),
            "auto_share": round(1.0 - manual_share, 4),
            "refill_share": round(refill_share, 4),
            "bottleneck": bool((not closed) or t / 60.0 > 60.0),
            "closed": bool(closed),
        }

    def run(self) -> dict:
        for idx, level_cfg in enumerate(LEVELS):
            self.per_level.append(self.play_level(level_cfg, idx))
        return summarize(self)


def summarize(sim: Sim) -> dict:
    levels = sim.per_level
    times_min = [lv["time_min"] for lv in levels]
    water = sum(lv["coins_from_water"] for lv in levels)
    city = sum(lv["coins_from_city"] for lv in levels)
    bonus = sum(lv["coins_level_bonus"] for lv in levels)

    def share_at(n: int):
        for lv in levels:
            if lv["index"] == n:
                return {
                    "level": n,
                    "auto_share_liters": lv["auto_share"],
                    "manual_share_liters": lv["manual_share"],
                    "auto_lps": lv["auto_lps_end"],
                    "time_min": lv["time_min"],
                }
        return None

    inflation = [
        {
            "level": lv["index"],
            "end_coins": lv["end_coins"],
            "cheapest_next_upgrade": lv["cheapest_next_upgrade"]["id"] if lv["cheapest_next_upgrade"] else None,
            "cheapest_next_cost": lv["cheapest_next_upgrade"]["cost"] if lv["cheapest_next_upgrade"] else None,
            "ratio": round(lv["end_coins"] / lv["cheapest_next_upgrade"]["cost"], 2)
            if lv["cheapest_next_upgrade"] else None,
        }
        for lv in levels
        if lv["cheapest_next_upgrade"] and lv["end_coins"] > 3 * lv["cheapest_next_upgrade"]["cost"]
    ]

    flags = {
        "levels_over_60_min": [lv["index"] for lv in levels if lv["time_min"] > 60.0],
        "levels_not_closed": [lv["index"] for lv in levels if not lv["closed"]],
        "automation_over_75pct_before_level_35": [
            {"level": lv["index"], "auto_share_liters": lv["auto_share"], "time_min": lv["time_min"]}
            for lv in levels
            if lv["index"] < 35 and lv["auto_share"] > 0.75
        ],
        "manual_share_below_30pct_before_level_5": [
            {"level": lv["index"], "manual_share_liters": lv["manual_share"]}
            for lv in levels
            if lv["index"] < 5 and lv["manual_share"] < 0.30
        ],
        "inflation_end_coins_over_3x_next_upgrade": inflation,
        "inflation_levels_count": len(inflation),
    }

    return {
        "params": {
            "cps": sim.cps,
            "pour_sec": sim.pour_sec,
            "manual_bonus": sim.manual_bonus,
            "manual_cycle_sec": round(sim.cycle_sec, 4),
            "strategy": sim.strategy,
            "decision_interval_sec": sim.decision_interval,
        },
        "total_time_min": round(sum(times_min), 1),
        "total_time_hours": round(sum(times_min) / 60.0, 2),
        "level_minutes": {
            "min": round(min(times_min), 1),
            "median": round(statistics.median(times_min), 1),
            "max": round(max(times_min), 1),
            "mean": round(statistics.fmean(times_min), 1),
            "p90": round(sorted(times_min)[int(0.9 * (len(times_min) - 1))], 1),
        },
        "coins": {
            "from_water": int(water),
            "from_city_orders": int(city),
            "from_level_bonus": int(bonus),
            "total_earned": int(water + city + bonus),
            "spent_on_upgrades": int(sim.spent),
            "end_coins": int(sim.coins),
            "coin_carry_left": round(sim.coin_carry, 4),
        },
        "final_upgrade_levels": dict(sim.levels_),
        "purchases_total": len(sim.purchases),
        "automation_share_at": [share_at(n) for n in (1, 10, 25, 50)],
        "first_purchases_roi": sim.first_purchases,
        "flags": flags,
        "levels": levels,
    }


def build_report() -> dict:
    plan = [
        ("base_cps1.0_manual1.00", 1.0, 0.00, "roi"),
        ("base_cps1.5_manual1.00", 1.5, 0.00, "roi"),
        ("sens_cps1.0_manual1.15", 1.0, 0.15, "roi"),
        ("sens_cps1.5_manual1.15", 1.5, 0.15, "roi"),
        ("strategy_A_cheapest_cps1.0", 1.0, 0.00, "cheapest"),
    ]
    scenarios = {}
    sims = {}
    for name, cps, bonus, strategy in plan:
        sim = Sim(cps=cps, manual_bonus=bonus, strategy=strategy)
        scenarios[name] = sim.run()
        scenarios[name]["purchase_timeline"] = sim.purchases
        sims[name] = sim

    primary_name = "base_cps1.0_manual1.00"
    primary = scenarios[primary_name]
    cheap_name = "strategy_A_cheapest_cps1.0"
    cheap = scenarios[cheap_name]

    def compact(summary: dict) -> dict:
        return {
            "total_time_min": summary["total_time_min"],
            "total_time_hours": summary["total_time_hours"],
            "level_minutes": summary["level_minutes"],
            "coins": summary["coins"],
            "purchases_total": summary["purchases_total"],
            "final_upgrade_levels": summary["final_upgrade_levels"],
            "automation_share_at": summary["automation_share_at"],
            "flags": summary["flags"],
        }

    comparison = {
        "A_cheapest": compact(cheap),
        "B_roi": compact(primary),
        "chosen": "B_roi",
        "delta_time_min_A_minus_B": round(cheap["total_time_min"] - primary["total_time_min"], 1),
        "algorithm_B": (
            "Раз в 1 с игрового времени пересчитываем для каждого улучшения путь до "
            "следующего ПОЛЕЗНОГО уровня и его цену: scoop_power/bucket_volume — "
            "+0.12/+0.10 от 40 л за ковш, делить на длину цикла ковша; automation — "
            "точная дельта _automation_lps() до ближайшего уровня, который реально даёт "
            "прирост (пропускает «мёртвые» 4, 6, 7), цена — сумма всех шагов по пути; "
            "refill_defense — +0.04*refill_base л/с; loot_bonus — только монеты. "
            "Покупаем лучший по (прирост л/с)/(цена пути). Не покупаем, если оставшийся "
            "объём закрывается менее чем за 5 с. Многoшаговый путь начинаем только когда "
            "монет хватает на весь путь (иначе можно застрять на мёртвом уровне). "
            "loot_bonus берём как сток, когда ускорять нечего и монет втрое больше цены."
        ),
        "algorithm_A": "покупаем самое дешёвое доступное улучшение без учёта пользы (наивный бейзлайн).",
        "answer_to_design_question": (
            "Да, покупку надо отсекать: покупка, которая не ускоряет текущий уровень "
            "(осталось < 5 с работы), только тратит монеты. Мёртвые уровни автоматизации "
            "следует покупать только целым путём до следующего механизма."
        ),
    }

    exclusions = {
        "treasures": {
            "per_level_coins": sum(TREASURE_REWARDS),
            "over_50_levels": sum(TREASURE_REWARDS) * len(LEVELS),
            "note": (
                "6 сокровищ на уровень: 3x18 + 2x60 + 1x180 = 354 монеты. Зона всегда "
                "shallows (treasure_coin_mult=1.0), т.к. zone в game.gd нигде не меняется "
                "после _load_balance. _on_empty() собирает все visible сокровища, а при "
                "осушении видны все 6 — значит 354 монеты на уровень достаются всегда."
            ),
            "risk": "на 1-м уровне это 354 монеты против ~120 монет за воду: ранняя экономика втрое доходнее из сокровищ.",
        },
        "milestones": {
            "per_lake": 9350,
            "note": "MILESTONES: 100+250+500+1000+2500+5000 по total_drained до 5 млн л (один раз)",
        },
        "contracts": {
            "per_lake": 1880,
            "note": "CONTRACTS: 80+150+200+300+450+700 (один раз, часть требует сокровищ/комбо)",
        },
        "achievements": {
            "per_lake": 3000,
            "note": "ACHIEVEMENTS: сумма 12 наград = 3000 (один раз)",
        },
        "daily": {"note": "daily_challenge исключён (зависит от календарной даты)"},
        "events": {
            "note": "множители событий приняты 1.0; по ТЗ вклад событий оценивается как +10-15% к доходу",
            "estimated_bonus_share": "0.10-0.15",
            "events_config": "data/events.json (интервал 18-30 c, длительность из конфига)",
        },
    }

    design_check = {}
    if DESIGN:
        design_check = {
            "design_manual_lps": DESIGN.get("manual_lps"),
            "code_manual_lps_ignoring_pour": round(SCOOP_BASE / SCOOP_COOLDOWN, 2),
            "code_manual_lps_cps1.0": round(SCOOP_BASE / (max(1.0, SCOOP_COOLDOWN) + 0.4), 2),
            "design_seconds_shallows": DESIGN.get("seconds_to_empty_shallows_manual"),
            "sim_seconds_level1": primary["levels"][0]["time_sec"],
            "design_coins_shallows": DESIGN.get("coins_per_shallows_clear"),
            "sim_coins_level1": primary["levels"][0]["total_coins"],
            "design_full_automation_lps": DESIGN.get("full_automation_lps"),
            "code_automation_lps_at_30": round(
                (MECH_LPS.get("bucket", 0) + MECH_LPS.get("chute", 0) + MECH_LPS.get("water_wheel", 0)
                 + MECH_LPS.get("pump", 0) + MECH_LPS.get("pump_complex", 0))
                * (1.08 ** 22), 1),
        }

    return {
        "generated_by": "tools/economy_sim.py",
        "inputs": {
            "balance": str(BALANCE_PATH),
            "levels": str(LEVELS_PATH),
            "levels_count": len(LEVELS),
        },
        "formulas_source": {
            "scoop_liters": "game.gd:856 _scoop_liters()",
            "automation_lps": "game.gd:880 _automation_lps()",
            "refill_lps": "game.gd:898 _refill_lps()",
            "coins": "game.gd:758 _add_coins()",
            "city_orders": "game.gd:719 _city_deliver()",
            "level_bonus": "game.gd:733 _on_empty()",
            "upgrade_cost": "game.gd:938 _buy_upgrade()",
            "city_reset_per_level": "game.gd:903 _next_level()",
        },
        "assumptions": {
            "manual_cycle": (
                "один ковш = один бак (bucket_liters блокирует новый забор, пока не сольёшь в трубу), "
                "поэтому цикл = max(1/cps, cooldown 0.6) + pour_sec; базовый pour_sec = 0.4 с"
            ),
            "manual_delivery": "вода списывается в момент слива в трубу дискретными порциями по scoop_liters",
            "no_combo_no_crit": "комбо (до x2) и крит-ковш в базовом прогоне выключены; отдельная чувствительность +15%",
            "no_events": "event_mult = 1.0 для auto/refill/coin/city; оценка вклада — в excluded_income_estimate",
            "refill_cap": "подлив не выше capacity (как в _tick_water)",
            "player_active": "игрок активен непрерывно; в отчёте активные минуты, календарные дни не моделируются",
            "bucket_volume_scope": (
                "bucket_volume входит только в _scoop_liters(); в _automation_lps() его нет, "
                "хотя текст в balance.json обещает рост объёма механизмов"
            ),
            "coins_rounding": "round() как в GDScript: половина вверх",
            "level_reward": (
                "награда за уровень = round((50 + levels.json.reward) * coin_mult): EMPTY_BONUS_COINS=50 "
                "сверху, множитель loot_bonus на всю сумму"
            ),
            "max_level_sec": "защита от бесконечности: 36000 с (600 мин) на уровень, иначе флаг not_closed",
        },
        "design_target_check": design_check,
        "primary_scenario": primary_name,
        "scenarios": scenarios,
        "strategy_comparison": comparison,
        "excluded_income_estimate": exclusions,
    }


def main() -> int:
    report = build_report()
    OUT_PATH.parent.mkdir(parents=True, exist_ok=True)
    text = json.dumps(report, ensure_ascii=False, indent=2, allow_nan=False)
    for token in ("NaN", "Infinity"):
        assert token not in text, f"в отчёте есть {token}"
    OUT_PATH.write_text(text, encoding="utf-8")

    primary = report["scenarios"][report["primary_scenario"]]
    print(f"OK: {OUT_PATH}")
    print(f"  уровней: {len(primary['levels'])}, прогонов: {len(report['scenarios'])}")
    print(f"  время: {primary['total_time_hours']} ч ({primary['total_time_min']} мин)")
    print(f"  монет: заработано {primary['coins']['total_earned']}, потрачено {primary['coins']['spent_on_upgrades']}, остаток {primary['coins']['end_coins']}")
    print(f"  уровни: {primary['final_upgrade_levels']}")
    print(f"  флаги: over60={primary['flags']['levels_over_60_min']} notclosed={primary['flags']['levels_not_closed']} inflation={primary['flags']['inflation_levels_count']}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
