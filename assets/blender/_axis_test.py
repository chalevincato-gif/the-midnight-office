import bpy
import os

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.mesh.primitive_cube_add(size=1, location=(1.0, 2.0, 3.0))
obj = bpy.context.active_object
obj.name = "Marker"
out = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "models", "_axis_test.glb"))
bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_yup=True)
print("EXPORTED", out)
