extends RefCounted

enum { TOP, BOTTOM, HAT, SHOES, DRESS }
const NAMES = ["Верх","Низ","Головные уборы","Кроссовки","Платья"]
const ITEMS = [
	[
		["Рабочий жилет",0,Color("e3aa55")],
		["Летняя рубашка",55,Color("238c91")],
		["Футболка с кантом",42,Color("c75240")],
		["Городская куртка",80,Color("334f82")],
		["Офисная рубашка",65,Color("b6d6e9")],
		["Костюмный пиджак",125,Color("26344a")],
		["Спортивная олимпийка",82,Color("267568")],
		["Худи с капюшоном",78,Color("886c96")],
	],
	[
		["Тёмные джинсы",0,Color("293c53")],
		["Песочные чиносы",36,Color("b9a382")],
		["Серые брюки",44,Color("363b47")],
		["Оливковые карго",52,Color("585e4c")],
		["Костюмные брюки",75,Color("26344a")],
		["Спортивные джоггеры",55,Color("267568")],
		["Джинсовые шорты",48,Color("497499")],
		["Летние бермуды",53,Color("ab8870")],
	],
	[
		["Без головного убора",0,Color.WHITE],
		["Тёмная кепка",25,Color("2d4f67")],
		["Вязаная шапка",32,Color("8b513d")],
		["Панама",38,Color("9b9a77")],
	],
	[
		["Графитовые кроссовки",0,Color("a1a4ad")],
		["Низкие кеды",47,Color("f4e4c7")],
		["Высокие кеды",54,Color("d67a5b")],
		["Беговые кроссовки",60,Color("93d1b8")],
	],
	[
		["Без платья",0,Color.WHITE],
		["Летнее платье А-силуэта",70,Color("e67d58")],
		["Платье миди с поясом",95,Color("4e9993")],
		["Длинное вечернее платье",145,Color("743c65")],
	],
]

# Former outfits unlock the matching individual items on the first load.
const LEGACY = [[0,0,0,0],[1,1,0,1],[3,2,0,2],[2,3,0,3]]

static func category_count(feminine: bool) -> int:
	return NAMES.size() if feminine else DRESS

static func thumbnail_path(category: int, item: int, feminine: bool) -> String:
	if item==0 and category in [HAT,DRESS]:
		return ""
	var profile = int(feminine and category in [TOP,BOTTOM,DRESS])
	return "res://assets/wardrobe/item_%d_%d_%d.png" % [category,item,profile]

static func restore(save: ConfigFile, owned: Array, worn: Array[int]) -> void:
	var stored = save.get_value("wardrobe","items",[])
	var equipped = save.get_value("wardrobe","equipped",[])
	owned.resize(NAMES.size())
	worn.resize(NAMES.size())
	for category in range(NAMES.size()):
		owned[category] = [0]
		worn[category] = 0
		if stored is Array and category<stored.size() and stored[category] is Array:
			for piece in stored[category]:
				if piece is int and piece>0 and piece<ITEMS[category].size() and not owned[category].has(piece):
					owned[category].append(piece)
		if equipped is Array and category<equipped.size() and owned[category].has(equipped[category]):
			worn[category] = int(equipped[category])
	if save.has_section_key("wardrobe","items"):
		return
	var old_items = save.get_value("wardrobe","owned",[])
	if old_items is Array:
		for outfit in old_items:
			if outfit is int and outfit>0 and outfit<LEGACY.size():
				for category in range(LEGACY[outfit].size()):
					var piece: int = LEGACY[outfit][category]
					if not owned[category].has(piece):
						owned[category].append(piece)
	var old_worn = int(save.get_value("wardrobe","wearing",0))
	if old_worn>0 and old_worn<LEGACY.size():
		for category in range(LEGACY[old_worn].size()):
			var piece: int = LEGACY[old_worn][category]
			if owned[category].has(piece):
				worn[category] = piece
