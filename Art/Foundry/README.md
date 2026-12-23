# Foundry · Under New Management

> **In this repository:** the models, surface finishes, model list and generator scripts. The game shows them in its 3D view (Lenses, 3D view). The previews, catalogue pages and standalone review scene described below were left out to save space; the text below is the package's own.

**296 editable GLB models, 296 Godot previews, 80 embedded motion studies across 58 files, 10 tileable material sets and one standalone review scene.** A first art pass designed for an elevated management camera. Assets carry real project IDs where they exist. The reference images mentioned in the brief were absent. The design uses original stylised geometry, teal enamel, orange trim, work lights and grounded proportions derived from available project data.

## Open it

* [Browse the searchable catalogue](catalogue.html) locally in a normal browser. Keep the folder together and extract the ZIP first. Select a model for named parts, clips, dimensions and a direct GLB link. No server, external fonts, scripts or API needed.
* Open this folder's [project.godot](project.godot) in Godot 4.7.2, let import finish and press F5. This loads a cutaway review workshop, separate from all game profiles. Use **1–5** for five camera views, left drag to orbit, wheel to zoom, **Space** to toggle illustrative motion and **H** to hide controls. View 1 hides the overhead truss for readability. To see the scene without Godot, open [overview](views/view1.png), [machining](views/view2.png), [bench](views/view3.png), [transfer](views/view4.png) and [storage](views/view5.png).
* In Blender, use File → Import → glTF 2.0 on an individual file in [models](models/). In Godot copy only the required GLBs into a separate art test project. Wrap imported scenes in an editable parent. The standalone project uses Forward+ while the actual game uses Compatibility. Recheck colour and shadows there before integration.
* [View the materials](materials/index.html) or [application notes](materials/README.md). Each family has original 512² base colour, tangent-space normal and packed occlusion/roughness/metallic maps plus a Godot preset. The presets are separate. Portable models use hard-surface PBR factors, not ten texture sets embedded into every mesh. The review scene uses the slab preset.

## What is covered

| Group | Models | Use |
|---|---:|---|
| m00–m79 | 80 | Eight process families. Saws, cutters, presses, machining, joining, finishing, assembly, electrical and test equipment |
| s / h / p / r / y | 55 | 12 storage, 10 handling, 8 packing, 16 cutaway rooms and 9 site fixtures |
| F, E, H | 64 | One visual study per reference item |
| FR, ER, HR | 24 | One finished product per reference recipe |
| crew | 6 | Department archetypes, articulated parts and Walk, Carry, Reach and Look studies |
| kit | 39 | Handling loads, belt, rollers, support fixtures and 15 two-metre floor modules |
| world | 28 | Exterior shells, structural bays, roofing, utility plant, site fixtures, vehicles and landscaping |

[CSV index](index.csv) · [Full records](models.json) · [Runtime import results](godot-check.json) · [Editor-imported scene test](verify.log) · [Generator files](source/). GLBs total 56,882,940 bytes and 833,726 triangles across the library, with 3,534 surfaces in the import check. These totals are not a budget for one frame. Use ID and revision, not approximate name or array order. The earlier rejected experiment mill in the research evidence folder is **not** the production candidate here.

### Integration boundaries

* Units are metres, final glTF Y up, front +Z. Source recipes are Z up, front −Y. The writer applies (x,z,−y), preserving handedness. The **lab bridge** uses Blender and a different source facing. Use explicit wrapper transforms. Positions are generally plan-centred with ground at Y=0. Inspect bounds before placement. Floor tiles sit below the walking plane, some items attach overhead, and asymmetrical equipment may extend more on one side. Wall modules snap at four metres, roof panels are 4 × 4 m, truss spans eight metres.
* ID flags compare mesh spans to a nominal rectangular envelope. **25 actual machine meshes exceed their default two-metre catalogue grid rectangles.** Grid conflict is a review condition. Rotation, irregular occupancy, access, ports, services and moving volume need separate tests even if unflagged. Unknown dimensions use artistic estimates. Reference item centimetres supply a scale hint, not engineering drawings. For h07 supply a separate runway. Glass and status lights are representational.
* The models are suitable for composition, inspection and prototype tests. Visible detail includes parts, seams, rails, bolting, fasteners, tools, vents and controls. Some geometry intersects by design. Back sides, fastening, internals, topology and guarding have not had a professional review. UVs use simple local metre projections suitable for repeating surfaces. No unique unwrap, baked lightmap UV2, author-validated collision, navigation, rigged soft tissue, interaction sockets, vetted LODs or high-resolution hero finish is implied.
* The crew use rigid linked parts, without a skinned skeleton, retargeted gait, facial performance or hand IK. Clips are short editable local transforms. A moving door can reveal an opaque inner plate. A rotating wheel does not move the vehicle. Some mechanisms have static cables or simplified linkages. The review scene repeats two illustrative trays. It does not simulate unloading, detect collisions, drive a machine or communicate actual warehouse stock. Treat counters, light colours and samples as unverified art. Never infer training, safe operation or managerial conclusions from these clips.
* Player histories, correction of every close-up, unnamed stations, bespoke player layouts and future sector variants require more work. Reuse original game UI, accessibility and audio. A full replacement UI, narrated lessons, live dust system, continuous district, complete human motion set and new save format are outside this pack.

## Rebuilding

From an extracted copy with Python 3.11 and NumPy 2.4.4 (tested) run `py -B source/build.py .`, or `py -B source/build.py . m50` for a single asset. Rebuilding writes the manifest and matching outputs. Use a separate destination for trials. To refresh material maps use `py -B source/materials.py materials`. Re-run `py -B source/gallery.py` after previewing. The two input catalogues are pinned local copies from [the source project](https://github.com/02perstack/under-new-management/tree/f60a7fed34c4a6257cd16a45af6205c7f52b2d10). No generative image service, download or subscription is required.

For the full check, in a fresh copy run `godot_console --headless --import` and `godot_console --headless --script res://verify_imports.gd`. For the rendered catalogue, set `$env:PACK_ROOT=(Get-Location).Path`, unset PACK_ONLY or set it to a case-sensitive ID prefix, then `godot_console --path source --script res://preview.gd`. The second project under source is solely for image generation. Preview frames are scaled to fit. They cannot establish real relative scale. `FOUNDRY_CAPTURE_DIR` is an optional existing output folder for the five test angles when launching the root project.

**Evidence.** All models were loaded through Godot's runtime GLTFDocument, rendered at 500×400, separately editor-imported and instantiated. Resting bounds from runtime versus the rounded manifest agreed within 0.001 mm. All listed animations were instantiated and advanced in the import test. Captures and a subset of models were visually inspected. No qualified person approved them. Avoid importing the preview PNGs into a shipping build. Pick individual GLBs or apply explicit export filters.

**Provenance.** Project catalogues and identifiers under the [existing MIT notice](LICENSE.txt). New procedural geometry, shaders, motion recipes and procedural material studies were authored with AI assistance in this workspace for the project. No external model library or proprietary game assets are included. Retain existing notices when redistributing project-derived files. Check distribution and AI disclosure requirements before release. This is not a certification of rights or industrial accuracy.
