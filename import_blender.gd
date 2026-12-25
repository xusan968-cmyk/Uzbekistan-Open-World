extends SceneTree
func _initialize():
 run.call_deferred()
func owners(node,owner_node):
 for child in node.get_children():
  child.owner=owner_node; owners(child,owner_node)
func run():
 var doc=GLTFDocument.new(); var state=GLTFState.new()
 var path=ProjectSettings.globalize_path("res://../../models/city/sunny_bay.glb")
 if doc.append_from_file(path,state)!=OK: quit(1); return
 var node=doc.generate_scene(state)
 root.add_child(node); owners(node,node)
 var packed=PackedScene.new()
 if packed.pack(node)!=OK: quit(2); return
 if ResourceSaver.save(packed,"res://city_geometry.scn")!=OK: quit(3); return
 print("BLENDER_GEOMETRY_IMPORTED ",node.find_children("*","MeshInstance3D",true,false).size())
 quit()
