# UE 4.27 editor Python (Python Editor Script Plugin on): imports the tall figure for Haunt scare 42 into
# /Game/Mods/Haunt/Interference. Run in a blank project named "VotV":
#   UE4Editor-Cmd.exe <path>\VotV.uproject -run=pythonscript -script="<path>\ue_import.py"
# Source folder = env HAUNT_UE_SRC (default F:\Moddings\VOTV\Haunt\3rdpartyassets\Interference_UE).
import os
import unreal

SRC = os.environ.get("HAUNT_UE_SRC", r"F:\Moddings\VOTV\Haunt\3rdpartyassets\Interference_UE")
DST = "/Game/Mods/Haunt/Interference"
tools = unreal.AssetToolsHelpers.get_asset_tools()
lib = unreal.EditorAssetLibrary
mel = unreal.MaterialEditingLibrary


def task(filename, dest_name, options=None):
    t = unreal.AssetImportTask()
    t.filename = os.path.join(SRC, filename)
    t.destination_path = DST
    t.destination_name = dest_name
    t.automated = True
    t.replace_existing = True
    t.save = True
    if options:
        t.options = options
    return t


# textures: base colour sRGB, normal map, ORM (R=AO, G=roughness, B=metallic) linear
tex_tasks = [task(f, os.path.splitext(f)[0]) for f in
             ["T_clothing_BC.png", "T_clothing_N.png", "T_clothing_ORM.png", "T_skin_BC.png", "T_skin_N.png", "T_skin_ORM.png"]]
tools.import_asset_tasks(tex_tasks)
for part in ("clothing", "skin"):
    n = lib.load_asset(DST + "/T_%s_N" % part)
    n.set_editor_property("compression_settings", unreal.TextureCompressionSettings.TC_NORMALMAP)
    n.set_editor_property("srgb", False)
    lib.save_loaded_asset(n)
    orm = lib.load_asset(DST + "/T_%s_ORM" % part)
    orm.set_editor_property("compression_settings", unreal.TextureCompressionSettings.TC_MASKS)
    orm.set_editor_property("srgb", False)
    lib.save_loaded_asset(orm)


def make_material(part):
    name = "M_Interference_%s" % part
    path = DST + "/" + name
    if lib.does_asset_exist(path):
        lib.delete_asset(path)
    m = tools.create_asset(name, DST, unreal.Material, unreal.MaterialFactoryNew())
    bc = mel.create_material_expression(m, unreal.MaterialExpressionTextureSample, -400, -200)
    bc.texture = lib.load_asset(DST + "/T_%s_BC" % part)
    nm = mel.create_material_expression(m, unreal.MaterialExpressionTextureSample, -400, 100)
    nm.texture = lib.load_asset(DST + "/T_%s_N" % part)
    nm.sampler_type = unreal.MaterialSamplerType.SAMPLERTYPE_NORMAL
    orm = mel.create_material_expression(m, unreal.MaterialExpressionTextureSample, -400, 400)
    orm.texture = lib.load_asset(DST + "/T_%s_ORM" % part)
    orm.sampler_type = unreal.MaterialSamplerType.SAMPLERTYPE_MASKS
    mel.connect_material_property(bc, "RGB", unreal.MaterialProperty.MP_BASE_COLOR)
    mel.connect_material_property(nm, "RGB", unreal.MaterialProperty.MP_NORMAL)
    mel.connect_material_property(orm, "G", unreal.MaterialProperty.MP_ROUGHNESS)
    mel.connect_material_property(orm, "B", unreal.MaterialProperty.MP_METALLIC)
    mel.recompile_material(m)
    lib.save_loaded_asset(m)
    return m


mats = {"clothing": make_material("clothing"), "skin": make_material("skin")}

# static mesh, faces +X, pivot at the feet, ~2.44 m tall
fbx = unreal.FbxImportUI()
fbx.import_mesh = True
fbx.import_as_skeletal = False
fbx.import_materials = False
fbx.import_textures = False
fbx.import_animations = False
fbx.static_mesh_import_data.combine_meshes = True
fbx.static_mesh_import_data.generate_lightmap_u_vs = False
fbx.static_mesh_import_data.auto_generate_collision = False
fbx.static_mesh_import_data.normal_import_method = unreal.FBXNormalImportMethod.FBXNIM_IMPORT_NORMALS
tools.import_asset_tasks([task("SM_Interference.fbx", "SM_Interference", fbx)])
sm = lib.load_asset(DST + "/SM_Interference")
for i, slot in enumerate(sm.static_materials):
    part = "skin" if "skin" in str(slot.material_slot_name).lower() else "clothing"
    sm.set_material(i, mats[part])
lib.save_loaded_asset(sm)

# static loop (2D, the scare sets the volume)
tools.import_asset_tasks([task("S_Static.wav", "S_Static")])
s = lib.load_asset(DST + "/S_Static")
s.set_editor_property("looping", True)
lib.save_loaded_asset(s)

unreal.log("Haunt interference import done: " + ", ".join(lib.list_assets(DST, recursive=True)))
