# Foundry · industrial finishes

Open the [repeat viewer](index.html) to inspect the maps without running Godot. These are original procedural studies. Colours, dimensions, relief and physical response are artistic assumptions. The wear pattern describes a pre-existing finish. It conveys no gameplay diagnosis.

## Applying one finish

1. Copy this materials directory to the root of a **disposable** Godot project as `res://materials/`. Keep the preset paths intact. Use a surface override on a duplicate of the target. A whole-mesh override would cover windows, grips and markings. The Foundry models can group multiple painted parts into one surface. Split a surface or bind a mask before applying a finish to one of those parts alone.
2. Use the supplied StandardMaterial3D preset. Its UV scale assumes one UV unit per metre, so a 2 m repeat uses 0.5. With normalized UVs scale by the physical surface dimensions divided by the listed repeat. Check the seam at the intended distance with mipmaps and repeat enabled. Use valid mesh tangents for normals. Preserve local orientation on moving equipment.
3. In each folder, `base.png` is sRGB, `normal.png` is tangent-space OpenGL +Y, and `orm.png` stores linear occlusion, roughness and metalness in RGB respectively. All are 512 × 512 RGB8, no alpha. Import the latter two as data, using normal map mode for the normal. Verify green orientation under a moving light. See [Godot normal maps](https://docs.godotengine.org/en/stable/tutorials/3d/standard_material_3d.html#normal-map) and [texture channels](https://docs.godotengine.org/en/stable/classes/class_basematerial3d.html#enum-basematerial3d-texturechannel).
4. In Blender use a UV Mapping node with the same scale. Feed base colour to Principled Base Color, normal via a Normal Map node, and separate ORM green and blue into Roughness and Metallic. Preserve red separately for the runtime occlusion channel. Apply only one finish at a time for the first cost test. Compare the original colours and the new finish under the same lighting.

## Measurements of authored pixels

Roughness is min / mean / max. Seam is the largest wrap RMS divided by the interior 99th percentile across both directions and all nine channels. Each pair of adjacent rows or columns produces one RMS per channel. The denominator has a 0.25 code-value floor. Values below 1.25 pass the proposed outlier check. Numeric validation cannot detect obvious motif repetition or guarantee an engine import.

| Finish | Folder | Metres | Roughness | Seam | Use |
|---|---|---:|---|---:|---|
| [Trowelled concrete](slab/slab.tres) | slab | 2 | 0.36 / 0.69 / 0.94 | 0.983 | Shop slab. Soft aggregate bands, trowel burn and pinholes. |
| [Brushed stainless](brushed/brushed.tres) | brushed | 0.5 | 0.12 / 0.32 / 0.62 | 1.005 | Guards and benches. Orient U parallel to polishing strokes. |
| [Powder-coated teal](enamel/enamel.tres) | enamel | 0.32 | 0.16 / 0.41 / 0.62 | 0.997 | Machine casing. A baked enamel colour with orange-peel relief. |
| [Raised tread plate](tread/tread.tres) | tread | 0.4 | 0.12 / 0.50 / 0.77 | 0.434 | Bare metal footplate. Raised alternating bars. No traction claim. |
| [Sawn pine](pine/pine.tres) | pine | 1.2 | 0.38 / 0.62 / 0.92 | 0.914 | Crate and worktop boards. Orient U along the fibres. |
| [Worn blue epoxy](epoxy/epoxy.tres) | epoxy | 2 | 0.12 / 0.39 / 0.94 | 0.830 | Existing floor finish with patchy loss to mineral substrate. |
| [Studded rubber](rubber/rubber.tres) | rubber | 0.32 | 0.31 / 0.67 / 0.94 | 0.738 | Standing mat with moulded rounds and recessed gaps. |
| [Galvanised sheet](zinc/zinc.tres) | zinc | 0.28 | 0.23 / 0.45 / 0.66 | 0.990 | Ducts and cabinets. Coarse zinc spangle with finer mottling. |
| [Orange moulded polymer](polymer/polymer.tres) | polymer | 0.3 | 0.23 / 0.39 / 0.57 | 0.980 | Bins and handles. Subtle granular tool texture. |
| [Painted masonry](block/block.tres) | block | 3.2 | 0.42 / 0.63 / 0.90 | 1.014 | Service wall. Half-bond block, eight columns and sixteen courses. |

[Machine-readable measurements](materials.json) include paths, file hashes, border and interior values, normal lengths and roughness. Rebuild in a fresh location with `python -B source/materials.py test/materials` from the Foundry directory using Python with NumPy. The generator uses periodic lattice fields, wrapped finite differences and analytic patterns. Its only inputs are the authored recipes. No supplied images or external materials were sampled.

Use trim or geometry at a silhouette. Surface normals do not change clearance. Brushed grain is directional texture variation, with no true anisotropic BRDF. The checker and stud patterns require viewing-distance checks for shimmer. Use a replaceable mask for cleaning or equipment state. These presets deliberately leave inventory, active tyre tracks, leaks and safety flags to the simulation.
