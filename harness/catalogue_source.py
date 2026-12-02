import json, sys
T = lambda m: max(1, round(m / 2.0))   # 1 game tile = 2 m
stages = [
    dict(id=0, name="Cutting", long="Cutting & stock prep", role="cut", department="fabrication", minutes=8, station_cost=1800, colour="#E07A2E"),
    dict(id=1, name="Assembly", long="Mechanical assembly", role="assembly", department="assembly", minutes=14, station_cost=2400, colour="#23877D"),
    dict(id=2, name="Inspection", long="Inspection & test", role="inspection", department="quality", minutes=6, station_cost=1200, colour="#6A4FB0"),
    dict(id=3, name="Forming", long="Forming", role="process", department="fabrication", minutes=10, station_cost=2600, colour="#E8B923"),
    dict(id=4, name="Machining", long="Machining", role="process", department="fabrication", minutes=16, station_cost=3200, colour="#3F6FA8"),
    dict(id=5, name="Welding", long="Joining & welding", role="process", department="fabrication", minutes=18, station_cost=2800, colour="#C9562B"),
    dict(id=6, name="Finishing", long="Surface & finishing", role="process", department="fabrication", minutes=20, station_cost=3000, colour="#4C9A5A"),
    dict(id=7, name="Electrical", long="Electrical assembly", role="assembly", department="assembly", minutes=15, station_cost=2200, colour="#73C3B8"),
]
# name, stage, w, d, h (m), minutes, max kg, max cm, buffer, power kW, cost, capability
M = [
    ("Horizontal band saw", 0, 3.2, 1.1, 1.6, 9, 250, 600, 1, 3, 4200, "Bar, tube and beams cut to length; slow, handles long stock"),
    ("Cold saw", 0, 2.0, 1.0, 1.7, 6, 60, 300, 1, 2, 6800, "Fast square cuts on tube and small profiles"),
    ("Panel saw", 0, 5.5, 3.0, 1.2, 8, 80, 320, 1, 5, 5600, "Boards and panels on a sliding table"),
    ("Bench shear", 0, 1.0, 0.8, 1.1, 8, 35, 75, 1, 0, 900, "Hand-fed straight cuts on thin sheet"),
    ("Hydraulic guillotine", 0, 3.6, 2.2, 1.8, 7, 120, 300, 2, 11, 11500, "Full sheets to 6 mm with a back gauge"),
    ("Fibre laser cutter", 0, 9.5, 3.4, 2.2, 6, 200, 300, 2, 30, 18500, "Nests and cuts complex sheet parts"),
    ("Plasma table", 0, 7.0, 3.5, 1.8, 9, 450, 420, 2, 45, 9800, "Thick plate; rougher edge needs deburring"),
    ("Waterjet cutter", 0, 5.0, 3.5, 2.4, 14, 300, 300, 1, 37, 21000, "Cold-cuts any material including composites"),
    ("CNC router", 0, 4.2, 2.6, 2.0, 10, 80, 250, 2, 9, 12400, "Profiles boards, plastics and soft metal"),
    ("Tube laser", 0, 11.0, 2.8, 2.0, 7, 180, 650, 2, 25, 26000, "Holes and copes in tube and profiles in one pass"),
    ("Press brake", 3, 4.6, 2.2, 3.1, 10, 300, 400, 2, 22, 16000, "Bends sheet with punch and die tooling"),
    ("Folding machine", 3, 4.0, 2.0, 2.0, 9, 150, 400, 2, 15, 14000, "Long shallow folds on panels"),
    ("Turret punch press", 3, 5.0, 4.0, 2.3, 8, 200, 300, 2, 30, 24000, "Holes, louvres and forms in sheet"),
    ("Punch press", 3, 1.8, 1.6, 2.6, 5, 40, 100, 2, 11, 7000, "Single-hit blanks and notches"),
    ("Stamping press", 3, 3.0, 2.4, 4.0, 3, 60, 120, 3, 37, 30000, "High-volume formed parts with dies"),
    ("Roll former", 3, 8.0, 1.2, 1.5, 6, 120, 800, 2, 15, 22000, "Continuous profiles from coil"),
    ("Tube bender", 3, 3.5, 1.2, 1.5, 8, 40, 400, 1, 7, 9500, "Bends tube on a die"),
    ("Section bender", 3, 2.0, 1.6, 1.6, 12, 250, 600, 1, 7, 12500, "Curves beams, channel and angle"),
    ("Hydraulic press", 3, 2.0, 1.4, 2.8, 10, 500, 200, 1, 11, 8800, "Pressing, straightening and assembly fits"),
    ("Swaging machine", 3, 1.6, 0.9, 1.4, 6, 20, 200, 1, 4, 6200, "Reduces and shapes tube ends"),
    ("Vertical CNC mill", 4, 3.2, 2.4, 2.8, 16, 400, 100, 2, 20, 19500, "Pockets, faces and holes in prismatic parts"),
    ("Horizontal machining centre", 4, 5.0, 3.5, 3.0, 14, 800, 120, 2, 35, 52000, "Multi-side parts on a pallet changer"),
    ("5-axis machining centre", 4, 4.0, 3.2, 3.0, 22, 300, 90, 1, 30, 68000, "Complex shapes in one setup"),
    ("CNC lathe", 4, 3.8, 1.9, 2.1, 12, 200, 120, 2, 18, 21000, "Shafts, bushes and turned parts"),
    ("Manual lathe", 4, 2.6, 0.9, 1.4, 24, 150, 150, 1, 5, 6500, "One-offs and repairs"),
    ("Radial drill", 4, 2.4, 1.2, 2.6, 10, 600, 200, 1, 4, 7800, "Holes in large parts"),
    ("Drill and tap station", 4, 1.0, 0.8, 1.8, 5, 40, 80, 1, 2, 2400, "Quick holes and threads"),
    ("Surface grinder", 4, 2.4, 1.8, 2.0, 18, 120, 80, 1, 6, 15500, "Flat precision finish"),
    ("Wire EDM", 4, 2.6, 2.4, 2.2, 40, 300, 60, 1, 10, 46000, "Fine profiles in hardened metal"),
    ("Boring mill", 4, 6.0, 4.0, 3.5, 30, 5000, 250, 1, 40, 95000, "Large bores in heavy parts"),
    ("MIG weld booth", 5, 4.0, 3.4, 2.1, 18, 300, 250, 1, 15, 6800, "General steel welding with curtains and fume arm"),
    ("TIG weld booth", 5, 4.0, 3.4, 2.1, 26, 150, 200, 1, 10, 7600, "Thin and stainless; slow, high quality"),
    ("Robot weld cell", 5, 5.0, 4.4, 2.0, 8, 250, 180, 2, 25, 64000, "Repeat welds on a positioner; guarded"),
    ("Spot welder", 5, 1.6, 0.9, 1.8, 4, 30, 100, 2, 60, 9000, "Sheet lap joints"),
    ("Seam welder", 5, 2.2, 1.2, 1.9, 6, 40, 200, 2, 80, 22000, "Continuous sheet seams"),
    ("Stud welder", 5, 1.2, 0.8, 1.5, 3, 30, 150, 2, 10, 4800, "Fixes studs to panels"),
    ("Laser welder", 5, 3.0, 2.5, 2.2, 7, 80, 150, 1, 12, 48000, "Precise low-distortion welds"),
    ("Brazing station", 5, 1.6, 1.0, 1.8, 14, 20, 80, 1, 6, 3800, "Copper and mixed-metal joints"),
    ("Riveting station", 5, 1.4, 1.0, 1.8, 5, 40, 150, 2, 2, 3200, "Cold mechanical joints"),
    ("Adhesive bonding bench", 5, 2.0, 1.0, 1.6, 10, 30, 150, 2, 1, 2600, "Glued joints with cure time"),
    ("Deburr station", 6, 1.6, 1.0, 1.9, 6, 40, 150, 2, 4, 4200, "Removes sharp edges and burrs"),
    ("Vibratory finisher", 6, 1.8, 1.6, 1.4, 30, 60, 40, 3, 5, 12500, "Batch deburrs small parts"),
    ("Parts washer", 6, 1.6, 1.2, 1.6, 12, 80, 120, 2, 8, 7200, "Cleans parts before coating"),
    ("Shot-blast cabinet", 6, 2.0, 1.6, 2.4, 15, 120, 150, 1, 11, 16000, "Strips and roughens surfaces"),
    ("Masking bench", 6, 2.0, 1.0, 1.6, 10, 40, 200, 2, 1, 1800, "Protects areas before coating"),
    ("Powder-coat booth", 6, 6.0, 4.0, 3.4, 18, 250, 300, 2, 15, 38000, "Sprays powder coat with recovery"),
    ("Cure oven", 6, 6.0, 3.0, 3.1, 35, 800, 300, 4, 60, 42000, "Bakes coatings; batch wait"),
    ("Wet-paint booth", 6, 6.0, 4.0, 3.4, 22, 250, 300, 2, 15, 34000, "Liquid paint with drying time"),
    ("Polishing station", 6, 1.6, 1.0, 1.8, 14, 40, 100, 1, 4, 3600, "Cosmetic finish"),
    ("Drying rack", 6, 2.4, 1.2, 2.0, 40, 200, 200, 6, 0, 900, "Holds parts while they cure"),
    ("Assembly bench", 1, 2.0, 0.9, 2.0, 14, 60, 150, 2, 0, 1600, "General hand assembly with pegboard tools"),
    ("Kitting station", 1, 2.4, 1.2, 2.0, 8, 40, 120, 3, 0, 2200, "Prepares part kits for the line"),
    ("Torque-tool station", 1, 2.0, 1.0, 2.2, 10, 80, 150, 2, 1, 5400, "Controlled fastening with recorded torque"),
    ("Press-fit station", 1, 1.6, 1.0, 2.2, 6, 60, 100, 2, 4, 8200, "Bearings and pins pressed to force"),
    ("Bearing heater", 1, 0.8, 0.6, 0.9, 8, 40, 50, 1, 4, 2600, "Expands bearings to fit"),
    ("Lift-assist station", 1, 2.4, 2.0, 3.2, 16, 500, 200, 1, 2, 9600, "Heavy parts on a jib hoist"),
    ("Gearbox assembly cell", 1, 4.0, 3.0, 2.2, 20, 150, 120, 2, 3, 18500, "Multi-step subassembly cell"),
    ("Paced assembly line", 1, 10.0, 1.6, 1.8, 10, 120, 150, 4, 6, 45000, "Conveyor with paced stations"),
    ("Fastening robot", 1, 2.4, 2.0, 2.2, 4, 30, 80, 2, 4, 36000, "Automated screw driving"),
    ("Final assembly bay", 1, 4.5, 3.5, 3.6, 30, 2000, 400, 1, 3, 14000, "Large products built on the floor"),
    ("Wire cut, strip and crimp", 7, 1.8, 0.9, 1.5, 5, 10, 500, 3, 2, 14000, "Prepares wires to length"),
    ("Harness board", 7, 3.0, 0.6, 1.8, 20, 15, 300, 2, 0, 1800, "Lays out cable looms"),
    ("ESD bench", 7, 1.8, 0.8, 1.3, 12, 10, 80, 2, 1, 2400, "Static-safe electronics assembly"),
    ("Soldering station", 7, 1.4, 0.8, 1.3, 10, 5, 40, 2, 1, 1600, "Hand soldering"),
    ("Connector insertion fixture", 7, 1.2, 0.8, 1.3, 6, 5, 60, 2, 1, 3200, "Pins into connector housings"),
    ("Cable labeller", 7, 1.0, 0.6, 1.2, 3, 5, 300, 3, 1, 2800, "Prints wire markers"),
    ("Panel wiring bay", 7, 3.0, 2.0, 2.4, 40, 300, 240, 1, 1, 4800, "Wires control cabinets"),
    ("Pick-and-place machine", 7, 2.2, 1.6, 1.5, 4, 5, 50, 3, 3, 58000, "Places surface-mount parts on boards"),
    ("Reflow oven", 7, 4.0, 1.4, 1.4, 8, 5, 50, 3, 25, 32000, "Solders boards in batches"),
    ("Potting station", 7, 1.6, 1.0, 1.8, 25, 10, 60, 4, 2, 7400, "Seals electronics; cure time"),
    ("Gauge bench", 2, 1.6, 0.8, 1.6, 5, 30, 100, 2, 0, 1400, "Quick go/no-go checks"),
    ("Coordinate measuring machine", 2, 2.6, 1.6, 2.3, 12, 500, 120, 1, 2, 42000, "Precise 3D measurement"),
    ("Vision inspection station", 2, 1.4, 1.0, 2.0, 2, 10, 60, 3, 1, 26000, "Camera checks at line speed"),
    ("Surface roughness tester", 2, 1.0, 0.8, 1.4, 6, 20, 60, 2, 0, 4800, "Measures finish quality"),
    ("Hardness tester", 2, 0.8, 0.6, 1.5, 6, 40, 60, 2, 1, 6200, "Checks material hardness"),
    ("Leak test rig", 2, 1.8, 1.2, 1.8, 10, 80, 120, 2, 4, 15500, "Pressure-holds sealed parts"),
    ("Pressure test bay", 2, 3.0, 2.5, 2.2, 20, 800, 200, 1, 6, 22000, "High-pressure safety test behind a barrier"),
    ("Electrical test station", 2, 1.6, 0.9, 1.6, 8, 30, 100, 2, 2, 9800, "Continuity and function tests"),
    ("Run-in test stand", 2, 4.0, 2.5, 1.2, 30, 1500, 250, 1, 30, 28000, "Runs machines before shipping"),
    ("Final audit table", 2, 2.0, 1.2, 1.0, 8, 200, 200, 2, 0, 1200, "Release sign-off before packing"),
]
assert len(M) == 80
machines = []; counts = {}
for i, (n, st, w, d, h, mins, kg, cm, buf, kw, cost, cap) in enumerate(M):
    counts[st] = counts.get(st, 0) + 1
    machines.append(dict(id="m%02d" % i, name=n, stage=st, size_m=[w, d, h], footprint=[T(w), T(d)], minutes=mins, max_kg=kg, max_cm=cm,
                         output_buffer=buf, power_kw=kw, cost=cost, skill=st, capability=cap))
assert all(v == 10 for v in counts.values()) and len(counts) == 8, counts


def S(rows, kind):
    return [dict(id="%s%02d" % (kind, i), name=r[0], **r[1]) for i, r in enumerate(rows)]


storage = S([
    ("Selective pallet rack", dict(kind="rack", capacity=8, size_m=[2.7, 1.1, 6.0], note="Any pallet, forklift access")),
    ("Drive-in rack", dict(kind="rack", capacity=24, size_m=[6.0, 2.8, 6.0], note="Dense same-item storage, last in first out")),
    ("Cantilever rack", dict(kind="rack", capacity=12, size_m=[5.0, 1.3, 3.0], note="Bar, tube and long stock")),
    ("Sheet rack", dict(kind="rack", capacity=20, size_m=[3.2, 1.6, 2.0], note="Flat sheet, side loaded")),
    ("Bin shelving", dict(kind="rack", capacity=12, size_m=[1.0, 0.5, 2.0], note="Small parts picked by hand")),
    ("Carton flow rack", dict(kind="rack", capacity=20, size_m=[2.4, 1.2, 2.0], note="First-in first-out picking")),
    ("Mezzanine shelving", dict(kind="rack", capacity=40, size_m=[6.0, 4.0, 5.0], note="Uses height; stair access only")),
    ("Floor stack lane", dict(kind="rack", capacity=10, size_m=[6.0, 1.2, 0.0], note="Cheap; blocks access to lower pallets")),
    ("Tool cabinet", dict(kind="rack", capacity=6, size_m=[1.2, 0.6, 1.3], note="Controlled tooling")),
    ("Quarantine cage", dict(kind="rack", capacity=8, size_m=[3.0, 2.0, 2.2], note="Held stock behind a lock")),
    ("Hazmat cabinet", dict(kind="rack", capacity=4, size_m=[1.2, 0.6, 1.8], note="Paints and chemicals")),
    ("Finished-goods bay", dict(kind="rack", capacity=12, size_m=[4.0, 3.0, 0.0], note="Staged for dispatch"))], "s")
handling = S([
    ("Hand cart", dict(kind="cart", capacity_kg=150, width_cm=60, minutes_per_tile=2, licence=False)),
    ("Pallet jack", dict(kind="cart", capacity_kg=2000, width_cm=80, minutes_per_tile=3, licence=False)),
    ("Electric pallet truck", dict(kind="cart", capacity_kg=1800, width_cm=80, minutes_per_tile=1, licence=True)),
    ("Counterbalance forklift", dict(kind="vehicle", capacity_kg=2500, width_cm=115, minutes_per_tile=1, lift_m=4.5, licence=True)),
    ("Reach truck", dict(kind="vehicle", capacity_kg=1600, width_cm=120, minutes_per_tile=1, lift_m=9.0, licence=True)),
    ("Order picker", dict(kind="vehicle", capacity_kg=1000, width_cm=100, minutes_per_tile=1, lift_m=6.0, licence=True)),
    ("Tugger train", dict(kind="vehicle", capacity_kg=3000, width_cm=100, minutes_per_tile=1, lift_m=0.0, licence=True)),
    ("Overhead crane", dict(kind="crane", capacity_kg=5000, span_m=18, lift_m=7.0, licence=True)),
    ("Jib crane", dict(kind="crane", capacity_kg=500, span_m=4, lift_m=3.5, licence=False)),
    ("Roller conveyor", dict(kind="conveyor", capacity_kg=50, minutes_per_tile=1, licence=False))], "h")
packing = S([
    ("Packing bench", dict(format="Carton", max_kg=35, max_cm=95, minutes=6)),
    ("Crating station", dict(format="Crate", max_kg=1750, max_cm=360, minutes=22)),
    ("Pallet wrapper", dict(format="Pallet", max_kg=1250, max_cm=240, minutes=4)),
    ("Weigh and label station", dict(format="Any", max_kg=1500, max_cm=240, minutes=2)),
    ("Strapping station", dict(format="Pallet", max_kg=1500, max_cm=240, minutes=3)),
    ("Outbound staging lane", dict(format="Any", max_kg=2000, max_cm=400, minutes=0)),
    ("Box truck", dict(format="Any", max_kg=3500, max_cm=600, minutes=0)),
    ("Articulated trailer", dict(format="Any", max_kg=24000, max_cm=1360, minutes=0))], "p")
rooms = S([
    ("Break room", dict(ability="fatigue_recovery", multiplier=3.0, note="Fatigue recovers 3x faster on breaks taken here")),
    ("Locker room", dict(ability="shift_change", multiplier=0.5, note="Halves shift-change and PPE time")),
    ("Time clock entrance", dict(ability="attendance", multiplier=1.0, note="Records attendance; late arrivals are visible")),
    ("First-aid room", dict(ability="incident_recovery", multiplier=0.5, note="Halves incident recovery time with a first-aider on shift")),
    ("Planning office", dict(ability="lead_planning", multiplier=1.0, note="Leads can plan and release work from here")),
    ("Manager office", dict(ability="reviews", multiplier=1.0, note="Reviews, hiring and retention talks")),
    ("Training room", dict(ability="training_speed", multiplier=1.5, note="Cross-training runs 50% faster")),
    ("Briefing point", dict(ability="handover", multiplier=1.0, note="Shift handover and priorities")),
    ("QC lab", dict(ability="measurement", multiplier=1.0, note="Precise measurement and release")),
    ("Rework area", dict(ability="rework", multiplier=1.0, note="Repairs failed parts off the line")),
    ("Maintenance bay", dict(ability="repair_speed", multiplier=2.0, note="Repairs twice as fast")),
    ("Tool crib", dict(ability="setup_time", multiplier=0.8, note="Cuts setup time by 20%")),
    ("Receiving check area", dict(ability="receipt_inspection", multiplier=1.0, note="Counts and inspects deliveries")),
    ("Kitting area", dict(ability="kitting", multiplier=1.0, note="Pre-builds kits for the line")),
    ("Scrap and waste area", dict(ability="waste_cost", multiplier=0.8, note="Segregates waste; lowers disposal cost")),
    ("Cleanroom / ESD zone", dict(ability="esd_protection", multiplier=1.0, note="Electronics work without damage"))], "r")
site = S([
    ("Inbound dock door", dict(kind="dock", direction="in")), ("Outbound dock door", dict(kind="dock", direction="out")),
    ("Shared dock door", dict(kind="dock", direction="both")), ("Dock leveller", dict(kind="dock_equipment")),
    ("Truck waiting lane", dict(kind="yard")), ("Gatehouse", dict(kind="yard")), ("Walls, doors and windows", dict(kind="building")),
    ("Pedestrian walkway", dict(kind="route")), ("Vehicle lane and crossing", dict(kind="route"))], "y")
departments = [
    dict(id="fabrication", name="Fabrication", colour="#C9562B", dress="Orange work shirt; welders add helmet and leather apron"),
    dict(id="assembly", name="Assembly", colour="#23877D", dress="Teal polo; ESD staff wear a smock and wrist strap"),
    dict(id="quality", name="Quality", colour="#F3F4F1", dress="White lab coat with purple collar"),
    dict(id="logistics", name="Logistics", colour="#D6E83A", dress="Hi-vis vest; drivers carry a licence badge"),
    dict(id="maintenance", name="Maintenance", colour="#2C4770", dress="Navy overalls with tool belt"),
    dict(id="office", name="Office and leads", colour="#7E8F55", dress="Olive shirt with lanyard")]
cat = dict(version=1, tile_m=2.0, stages=stages, machines=machines, storage=storage, handling=handling, packing=packing,
           rooms=rooms, site=site, departments=departments)
open(sys.argv[1], "w", encoding="utf-8", newline="\n").write(json.dumps(cat, indent=1, ensure_ascii=False) + "\n")
print(len(machines), len(storage), len(handling), len(packing), len(rooms), len(site))
