# Draws a finished GDS file as a picture. Python because KLayout is scripted in it.
# LibreLane's own picture uses hatched layers, which turn into one flat colour on a chip as big
# as the fast version. This one draws the same file with solid colours and a dark background.
# Run through flow/collect.sh. Usage: python3 render.py <in.gds> <out.png> <width in pixels>
import sys
import klayout.lay as lay

gds, png, width = sys.argv[1], sys.argv[2], int(sys.argv[3])
# SKY130 layer and datatype numbers, bottom to top: transistor gates, then the metal layers.
LAYERS = [
    (66, 20, 0x7A2E3A),  # polysilicon
    (67, 20, 0x3D5A80),  # local interconnect
    (68, 20, 0x2A9D8F),  # metal 1
    (69, 20, 0xE9C46A),  # metal 2
    (70, 20, 0xF4A261),  # metal 3
    (71, 20, 0xE76F51),  # metal 4, with the power stripes
    (72, 20, 0xB5179E),  # metal 5
]
view = lay.LayoutView()
view.set_config("background-color", "#10141c")
view.set_config("grid-visible", "false")
view.set_config("text-visible", "false")
view.load_layout(gds, False)
view.max_hier()
view.clear_layers()
for layer, datatype, colour in LAYERS:
    p = lay.LayerPropertiesNode()
    p.source = f"{layer}/{datatype}"
    p.fill_color = p.frame_color = colour
    p.dither_pattern = 0        # solid
    p.width = 0
    p.transparent = False       # upper metal hides what is under it
    view.insert_layer(view.end_layers(), p)
box = view.active_cellview().cell.dbbox()
height = round(width * box.height() / box.width())
view.zoom_fit()
view.save_image_with_options(png, width, height, 0, 3, 0, box, False)
