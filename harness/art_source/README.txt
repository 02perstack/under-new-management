Source for the real-scale art. Regenerate machine sprites from this folder:
  python render_sprites.py ../../Catalogue/workplace_catalogue.json ../../Art/Machines
Regenerate the floor art (vehicles, trucks, docks, storage, packing, site items, cranes, room furniture
and finishes) and the high-detail copies of both sets (Art/Floor/hd, Art/Machines/hd, svg/scale=2):
  python render_floor.py ../../Catalogue/workplace_catalogue.json ../../Art
Then reimport in Godot. plant.py and sheet.py render the design-board plant and model sheet;
contact_floor.py writes an HTML contact sheet of the floor art (screenshot it with a headless browser).
floor_models.py holds the floor models; FB is the builder that can reverse a vehicle (heading away).
