"""Generates Training/mature-workshop.json, the 50-person workshop template (ACC-019).

Run from the source directory:  python harness/workshop_template_source.py
Layout: 24 x 24 tiles at 2.5 m (60 m x 60 m). Storage and logistics on the west wall, a detailed
fabrication hall with an overhead-crane welding bay (layout data only), assembly and electrical,
quality, a pick/pack area beside dispatch, offices and support rooms.
"""
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]
OUT = ROOT / 'Training' / 'mature-workshop.json'


def station(kind, x, y, name, minutes, kg, cm):
    return {"kind": kind, "x": x, "y": y, "name": name, "process_minutes": minutes,
            "max_workpiece": {"kg": kg, "cm": cm}}


STATIONS = [
    # Fabrication hall, row 1: cutting and forming
    station(0, 9, 2, "Fibre laser cutter", 6, 200, 300), station(0, 11, 2, "Plasma table", 9, 450, 420),
    station(0, 13, 2, "Horizontal band saw", 9, 250, 600), station(3, 15, 2, "Press brake", 10, 300, 400),
    station(3, 17, 2, "Punch press", 5, 40, 100),
    # Row 2: forming, machining, deburr
    station(3, 9, 5, "Turret punch press", 8, 200, 300), station(4, 11, 5, "Vertical CNC mill", 16, 400, 100),
    station(4, 13, 5, "CNC lathe", 12, 200, 120), station(4, 15, 5, "Radial drill", 10, 600, 200),
    station(6, 17, 5, "Deburr station", 6, 40, 150),
    # Row 3: welding bay under the overhead crane, then finishing
    station(5, 9, 8, "MIG weld booth A", 18, 300, 250), station(5, 11, 8, "MIG weld booth B", 18, 300, 250),
    station(5, 13, 8, "Robot weld cell", 8, 250, 180), station(6, 15, 8, "Shot-blast cabinet", 15, 120, 150),
    station(6, 17, 8, "Powder-coat booth", 18, 250, 300),
    # Assembly and electrical
    station(1, 9, 12, "Assembly bench", 14, 60, 150), station(1, 11, 12, "Torque-tool station", 10, 80, 150),
    station(1, 13, 12, "Lift-assist station", 16, 500, 200), station(7, 15, 12, "Wire cut, strip and crimp", 5, 10, 500),
    station(7, 17, 12, "Connector insertion fixture", 6, 5, 60),
    # Quality
    station(2, 20, 8, "Coordinate measuring machine", 12, 500, 120), station(2, 22, 8, "Final audit table", 8, 200, 200),
]

FAB = [[0, 3], [0, 4], [3, 5], [4, 6], [5, 6], [0, 5], [3, 4], [5, 0], [6, 3], [4, 5], [0, 6]]
ROSTER = (
    [("fabrication", FAB[i % len(FAB)], 34) for i in range(22)]
    + [("assembly", [[1, 7], [1], [7, 1], [1, 2]][i % 4], 32) for i in range(8)]
    + [("logistics", [0], 30) for _ in range(8)]
    + [("maintenance", [[4], [5], [0], [6], [3]][i], 38) for i in range(5)]
    + [("quality", [2], 36) for _ in range(2)]
    + [("office", [2, 1], 45) for _ in range(5)]
)
NAMES = ("Ada Ben Cora Dev Ema Finn Gia Hal Ines Jon Kai Lea Mo Nell Omar Pia Quin Rae Sol Tess Uri Val "
         "Wes Xia Yan Zed Abe Bea Cal Dot Eli Fay Gus Hope Ike Joy Kip Lux Max Nia Oz Pat Rex Sue Tom Una "
         "Vic Wyn Yul Zoe").split()


# Each role starts in its own area: fabricators between the hall's machine rows, assemblers at the
# assembly line, logistics by the docks and racks, maintenance in its bay, quality at the inspection
# stations, office staff in the production office.
SPOTS = {
    "fabrication": [(x, 4) for x in range(8, 19)] + [(x, 7) for x in range(8, 19)],
    "assembly": [(x, 14) for x in range(9, 17)],
    "logistics": [(7, y) for y in range(8, 16)],
    "maintenance": [(8, 19), (9, 19), (10, 19), (11, 19), (8, 20)],
    "quality": [(21, 10), (22, 10)],
    "office": [(19, 1), (20, 1), (21, 1), (22, 1), (19, 2)],
}


def workers():
    used = {role: 0 for role in SPOTS}
    out = []
    for i, (role, skills, wage) in enumerate(ROSTER):
        x, y = SPOTS[role][used[role]]
        used[role] += 1
        record = {"name": NAMES[i], "x": x, "y": y, "hourly_wage": wage, "skills": skills, "role": role}
        if role == "logistics" and i % 8 < 5:
            record["licences"] = ["forklift"]
        out.append(record)
    return out


ROUTES = [
    ("Control enclosure", 0, [0, 3, 5, 6, 2], 2, "Crate", 90, 160, 2400),
    ("Pump frame", 2, [0, 3, 4, 5, 6, 1, 2], 3, "Pallet", 420, 200, 4800),
    ("Machined coupling", 2, [0, 4, 1, 2], 4, "Carton", 25, 60, 1900),
    ("Motor control panel", 1, [0, 1, 7, 2], 2, "Crate", 60, 120, 2600),
    ("Guard rail set", 0, [0, 5, 6, 2], 4, "Pallet", 180, 220, 2100),
    ("Formed bracket kit", 0, [0, 3, 6, 2], 3, "Carton", 20, 80, 1500),
]


def orders():
    out = []
    # A day's book: waves of six, six and five orders, due before the 360, 420 and 470 minute pickups.
    for i in range(17):
        name, material, route, units, fmt, kg, cm, price = ROUTES[i % len(ROUTES)]
        out.append({"name": "%s %02d" % (name, i // len(ROUTES) + 1), "material": material, "units": units,
                    "route": route, "due": [360, 420, 470][i // 6], "price": price,
                    "package": {"slots": 2 if fmt == "Pallet" else 1, "format": fmt, "kg": kg, "cm": cm}})
    return out


def tiles(x0, y0, x1, y1):
    return [[x, y] for y in range(y0, y1 + 1) for x in range(x0, x1 + 1)]


RACKS = [(2, 2), (4, 2), (2, 5), (4, 5), (2, 16), (4, 16), (2, 19), (4, 19)]
DATA = {
    "version": 1, "name": "Mature 50-Person Workshop", "cash": 30000, "wip_cap": 8, "run_minutes": 480,
    "stock": [160, 96, 128],
    "site": {
        "width": 24, "height": 24, "receiving": [0, 12], "dispatch": [23, 12], "tile_cm": 250,
        "zones": {"storage": tiles(1, 1, 6, 7) + tiles(1, 15, 6, 21), "handoff": tiles(19, 14, 22, 20)},
        "rooms": [
            {"name": "Fabrication hall", "bounds": [8, 1, 10, 9], "capacity": 16, "access": "qualified", "purpose": "work",
             "doors": [[8, 2, "west"], [8, 5, "west"], [8, 9, "south"], [10, 9, "south"], [15, 9, "south"], [17, 9, "south"]]},
            {"name": "Assembly and electrical", "bounds": [8, 12, 11, 2], "capacity": 10, "access": "qualified", "purpose": "work",
             "doors": [[10, 12, "north"], [10, 13, "south"], [12, 13, "south"], [14, 12, "north"], [15, 13, "south"], [18, 13, "east"]]},
            {"name": "Pick and pack", "bounds": [19, 14, 4, 7], "capacity": 8, "access": "qualified", "purpose": "work"},
            {"name": "Production office", "bounds": [19, 1, 4, 3], "capacity": 6, "access": "lead", "purpose": "office"},
            {"name": "Break room", "bounds": [19, 4, 4, 2], "capacity": 12, "access": "qualified", "purpose": "break"},
            {"name": "Maintenance bay", "bounds": [8, 19, 4, 2], "capacity": 5, "access": "qualified", "purpose": "work"},
            {"name": "Tool crib", "bounds": [12, 19, 2, 2], "capacity": 2, "access": "qualified", "purpose": "work"},
            {"name": "Training room", "bounds": [14, 19, 3, 2], "capacity": 8, "access": "qualified", "purpose": "work"},
            {"name": "Locker room", "bounds": [17, 19, 2, 2], "capacity": 8, "access": "qualified", "purpose": "work"},
        ],
    },
    "warehouse": {"intake_capacity": 400, "transfer_minutes": 4, "opening_locations": [0, 2, 4],
                  "locations": [{"name": "Rack %s" % "ABCDEFGH"[i], "capacity": 160, "cell": list(c)}
                                for i, c in enumerate(RACKS)]},
    "shipping": {"staging_slots": 8, "carrier_slots": 6, "first_pickup": 120, "pickup_interval": 45,
                 "stations": [{"format": "Carton", "max_kg": 35, "max_cm": 95, "minutes": 6},
                              {"format": "Crate", "max_kg": 320, "max_cm": 240, "minutes": 14},
                              {"format": "Pallet", "max_kg": 600, "max_cm": 240, "minutes": 12}]},
    "fleet": {
        "units": [{"type": "h03", "cell": [6, 9], "name": "Forklift 1"}, {"type": "h03", "cell": [6, 10], "name": "Forklift 2"},
                  {"type": "h04", "cell": [6, 13], "name": "Reach truck"}, {"type": "h01", "cell": [6, 14], "name": "Pallet jack 1"},
                  {"type": "h01", "cell": [5, 14], "name": "Pallet jack 2"}],
        "docks": [{"name": "Door 1", "cell": [0, 9], "direction": "in"}, {"name": "Door 2", "cell": [0, 15], "direction": "in"},
                  {"name": "Door 3", "cell": [23, 9], "direction": "out"}],
        "trucks": [{"direction": "in", "arrival": 30, "pallets": 4, "pallet_kg": 800, "carrier": "North Freight"},
                   {"direction": "in", "arrival": 200, "pallets": 3, "pallet_kg": 600, "carrier": "Lakeside"}],
    },
    "overhead_cranes": [{"name": "Welding bay crane", "bounds": [8, 7, 10, 3], "capacity_kg": 5000, "hook_cm": 700}],
    "stations": STATIONS,
    "workers": workers(),
    "orders": orders(),
    "input_sources": {"site": "assumption", "stations": "assumption", "orders": "assumption", "workers": "assumption"},
}

if __name__ == '__main__':
    with open(OUT, 'w', encoding='utf-8', newline='') as handle:
        handle.write(json.dumps(DATA, separators=(',', ':'), ensure_ascii=False) + '\n')
    print(OUT.name, OUT.stat().st_size, 'bytes')
