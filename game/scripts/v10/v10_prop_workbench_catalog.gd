class_name V10PropWorkbenchCatalog
extends RefCounted

## Museum-card catalog for the 3D Keepsake Inspection Workbench and 2D RGBA prop gallery in v10.
## Dynamically discovers ALL handcrafted Blender 3D `.glb` keepsakes under `res://assets/models/v10/`
## (35-53+ models) with curated warm Chinese museum-card descriptions (<= 24 chars), orbit camera
## distance/tilt, and unlock route tags, plus all 37 landed transparent RGBA props
## (21 v9 `res://assets/props/*.png` + 16 v10 `res://assets/props/v10/*.png`).

const MODELS_V10_DIR: String = "res://assets/models/v10/"
const PROPS_PNG_DIR: String = "res://assets/props/"
const V10_PROPS_PNG_DIR: String = "res://assets/props/v10/"
const MAX_DESCRIPTION_CHARS: int = 24
const MAX_TITLE_CHARS: int = 12
const DEFAULT_CAMERA_FOV_DEG: float = 34.0

const ALL_ROUTES: Array[StringName] = [
	&"chen",
	&"zhen",
	&"zhou",
	&"qiao",
	&"gu",
	&"self",
]


## Dynamically discovers every `.glb` file in `res://assets/models/v10/` and enriches it with
## curated Chinese museum-card metadata (or a clean warm fallback card for newly added GLBs).
static func get_all_3d_keepsakes() -> Array[Dictionary]:
	var curated_map: Dictionary[StringName, Dictionary] = _build_curated_3d_map()
	var discovered_files: PackedStringArray = _scan_v10_glb_filenames()
	var entries: Array[Dictionary] = []
	var seen_ids: Dictionary[StringName, bool] = {}

	for filename: String in discovered_files:
		var stem: String = filename.get_basename()
		var item_id: StringName = StringName(stem)
		seen_ids[item_id] = true
		if curated_map.has(item_id):
			entries.append(curated_map[item_id])
		else:
			entries.append(_make_dynamic_3d_fallback(item_id, filename))

	# Preserve curated ordering fallback if DirAccess is unavailable in an isolated context.
	if discovered_files.is_empty():
		for item_id: StringName in curated_map.keys():
			if not seen_ids.has(item_id):
				entries.append(curated_map[item_id])
	return entries


static func get_landed_png_props() -> Array[Dictionary]:
	var entries: Array[Dictionary] = [
		_make_rgba_entry(&"png_tissue_pack", &"prop_tissue_pack", "抽纸小包", "抽出一张纸巾垫湿座，不够长也会轻缩回。", PROPS_PNG_DIR + "prop_tissue_pack.png", ALL_ROUTES, &"prologue", false),
		_make_rgba_entry(&"png_veggie_bag", &"prop_veg_bag", "青菜塑料袋", "把半把青菜往里挪一挪，给邻座空出地方。", PROPS_PNG_DIR + "prop_veggie_bag.png", [&"chen", &"qiao", &"self"], &"prologue", false),
		_make_rgba_entry(&"png_fog_glass", &"prop_fog_glass", "起雾热柜玻璃", "指腹擦开一道雾缝，暖柜的灯光透出来。", PROPS_PNG_DIR + "prop_fog_glass.png", ALL_ROUTES, &"prologue", false),
		_make_rgba_entry(&"png_riceball", &"prop_riceball", "暖柜饭团", "海苔包着温热的米饭，冷吃热吃都可以。", PROPS_PNG_DIR + "prop_riceball.png", ALL_ROUTES, &"prologue", false),
		_make_rgba_entry(&"png_phone_idle", &"prop_phone", "亮屏旧手机", "一条十二秒的语音消息，听一半停下也行。", PROPS_PNG_DIR + "prop_phone_idle.png", ALL_ROUTES, &"act1", false),
		_make_rgba_entry(&"png_phone_flipped", &"prop_phone", "反扣旧手机", "把屏幕扣在木桌上，震动闷成很轻一声。", PROPS_PNG_DIR + "prop_phone_flipped.png", ALL_ROUTES, &"act1", false),
		_make_rgba_entry(&"png_rain_window", &"prop_rain_window", "铝合金雨窗", "玻璃内侧蒙着薄雾，窗外楼灯被雨拉长。", PROPS_PNG_DIR + "prop_rain_window.png", ALL_ROUTES, &"act1", false),
		_make_rgba_entry(&"png_voice_lamp", &"prop_voice_lamp", "楼道声控灯", "慢半拍才微颤着亮起，照出半截楼梯。", PROPS_PNG_DIR + "prop_voice_lamp.png", [&"chen", &"zhen", &"zhou", &"self"], &"act2", false),
		_make_rgba_entry(&"png_porridge_bag", &"prop_warm_bag", "姜粥保温袋", "提手挂在门把上，袋口冒着两股细白气。", PROPS_PNG_DIR + "prop_porridge_bag.png", [&"chen", &"zhen", &"qiao", &"self"], &"act3", false),
		_make_rgba_entry(&"png_calendar_note", &"prop_calendar_note", "旧挂历纸条", "碗底露出一角红格纸，翻开慢慢看就行。", PROPS_PNG_DIR + "prop_calendar_note.png", ALL_ROUTES, &"act2", false),
		_make_rgba_entry(&"png_hot_mug", &"prop_hot_cup", "热水白瓷杯", "掌心烘开杯壁上的雾，热气贴着手指走。", PROPS_PNG_DIR + "prop_hot_mug.png", ALL_ROUTES, &"act1", false),
		_make_rgba_entry(&"png_steaming_bowl", &"prop_noodle_bowl", "热汤面碗", "端起粗瓷碗时比杯更沉，热气漫过眉眼。", PROPS_PNG_DIR + "prop_steaming_bowl.png", ALL_ROUTES, &"act1", false),
		_make_rgba_entry(&"png_tangerine_whole", &"prop_tangerine", "未剥砂糖橘", "蒂部旁裂开一条细口，橘皮还带着清香。", PROPS_PNG_DIR + "prop_tangerine_whole.png", [&"chen", &"zhen", &"gu", &"self"], &"act1", false),
		_make_rgba_entry(&"png_tangerine_peeled", &"prop_tangerine", "剥开橘瓣", "橘络留着也甜，分一瓣放在杯边过明天。", PROPS_PNG_DIR + "prop_tangerine_peeled.png", [&"chen", &"zhen", &"gu", &"self"], &"act1", false),
		_make_rgba_entry(&"png_radio", &"prop_radio", "窗台旧收音机", "拧动旋钮换个台，指示灯亮起一点暗橙。", PROPS_PNG_DIR + "prop_radio.png", [&"zhen", &"zhou", &"gu", &"self"], &"act2", false),
		_make_rgba_entry(&"png_desk_lamp", &"prop_desk_lamp", "暖黄台灯", "三档暖光轻按切换，始终留着屋里的亮。", PROPS_PNG_DIR + "prop_desk_lamp.png", ALL_ROUTES, &"act1", false),
		_make_rgba_entry(&"png_thermos", &"prop_thermos", "花纹保温壶", "壶盖轻顶出一丝汽，往杯里倒半杯热水。", PROPS_PNG_DIR + "prop_thermos.png", [&"chen", &"qiao", &"gu", &"self"], &"act3", false),
		_make_rgba_entry(&"png_envelope_stamp", &"prop_fold_seal", "折纸与印章", "对齐折好纸角盖下印，歪一点也很自然。", PROPS_PNG_DIR + "prop_envelope_stamp.png", ALL_ROUTES, &"act4", false),
		_make_rgba_entry(&"png_red_stool", &"prop_red_stool", "红塑料凳", "楼下粥摊雨棚边的小凳，歇脚等雨停。", PROPS_PNG_DIR + "prop_red_stool.png", [&"zhen", &"zhou", &"gu"], &"act2", false),
		_make_rgba_entry(&"png_umbrella", &"prop_umbrella", "折伞", "带过夜雨的折伞，抖落水珠就能进屋。", PROPS_PNG_DIR + "prop_umbrella.png", ALL_ROUTES, &"prologue", false),
		_make_rgba_entry(&"png_sunset_photo", &"prop_sunset_photo", "夕照照片", "橙黄晚霞晒在阳台栏杆，不发朋友圈也行。", PROPS_PNG_DIR + "prop_sunset_photo.png", [&"qiao", &"gu", &"self"], &"act3", false),
	]
	return entries


## All 16 new v10 transparent RGBA domestic prop PNGs under `res://assets/props/v10/`.
static func get_v10_png_props() -> Array[Dictionary]:
	var entries: Array[Dictionary] = [
		_make_rgba_entry(&"prop_bus_card", &"prop_bus_card", "磨损公交卡", "边角磨白的一卡通，搭末班车滴一声就过。", V10_PROPS_PNG_DIR + "prop_bus_card.png", ALL_ROUTES, &"prologue", false),
		_make_rgba_entry(&"prop_clothes_pole", &"prop_clothes_pole", "竹晾衣杆", "雨后阳台收下棉布单，竹节还带着潮气。", V10_PROPS_PNG_DIR + "prop_clothes_pole.png", ALL_ROUTES, &"act2", false),
		_make_rgba_entry(&"prop_garlic_cloves", &"prop_garlic_cloves", "网兜紫皮蒜", "挂在灶台边的紫皮蒜，剥两瓣下锅就香。", V10_PROPS_PNG_DIR + "prop_garlic_cloves.png", [&"chen", &"qiao", &"self"], &"act3", false),
		_make_rgba_entry(&"prop_ginger_mug", &"prop_ginger_mug", "红糖姜茶杯", "姜片沉在陶杯底，雨夜回来喝一口发暖。", V10_PROPS_PNG_DIR + "prop_ginger_mug.png", [&"chen", &"zhen", &"qiao", &"self"], &"act3", false),
		_make_rgba_entry(&"prop_house_keys", &"prop_house_keys", "门钥匙挂牌", "铜钥匙磕在门锁上，回到自己灯下就踏实。", V10_PROPS_PNG_DIR + "prop_house_keys.png", ALL_ROUTES, &"act1", false),
		_make_rgba_entry(&"prop_kettle", &"prop_kettle", "电热水壶", "深夜厨房咕嘟烧开，咔哒跳闸后一片安静。", V10_PROPS_PNG_DIR + "prop_kettle.png", ALL_ROUTES, &"act1", false),
		_make_rgba_entry(&"prop_nightlight", &"prop_nightlight", "插座小夜灯", "墙角亮着一点微黄光，起夜也不用摸黑。", V10_PROPS_PNG_DIR + "prop_nightlight.png", ALL_ROUTES, &"act1", false),
		_make_rgba_entry(&"prop_osmanthus_bookmark", &"prop_osmanthus_bookmark", "桂花干花书签", "夹在旧书页里的干桂花，翻开仍有淡香。", V10_PROPS_PNG_DIR + "prop_osmanthus_bookmark.png", [&"zhen", &"zhou", &"gu", &"self"], &"act4", false),
		_make_rgba_entry(&"prop_parcel_box", &"prop_parcel_box", "麻绳快递盒", "自提柜取回来的纸箱，不急着今晚拆开。", V10_PROPS_PNG_DIR + "prop_parcel_box.png", [&"zhen", &"gu", &"self"], &"act2", false),
		_make_rgba_entry(&"prop_pothos_pot", &"prop_pothos_pot", "阳台绿萝盆", "红陶盆里的绿萝抽新叶，晒着雨后薄光。", V10_PROPS_PNG_DIR + "prop_pothos_pot.png", ALL_ROUTES, &"act4", false),
		_make_rgba_entry(&"prop_slippers", &"prop_slippers", "棉布家居拖", "门边摆好的一双软拖鞋，换上就卸了力。", V10_PROPS_PNG_DIR + "prop_slippers.png", ALL_ROUTES, &"act1", false),
		_make_rgba_entry(&"prop_steamed_bun", &"prop_steamed_bun", "白瓷盘肉包", "刚蒸透的松软包子，掰开冒出一团暖气。", V10_PROPS_PNG_DIR + "prop_steamed_bun.png", ALL_ROUTES, &"prologue", false),
		_make_rgba_entry(&"prop_stray_cat", &"prop_stray_cat", "雨棚橘白猫", "缩在干爽台阶边打盹，抬头轻瞄你一眼。", V10_PROPS_PNG_DIR + "prop_stray_cat.png", [&"zhen", &"zhou", &"gu", &"self"], &"act2", false),
		_make_rgba_entry(&"prop_watering_can", &"prop_watering_can", "长嘴小水壶", "给窗台绿萝浇一圈水，土色慢慢变深。", V10_PROPS_PNG_DIR + "prop_watering_can.png", ALL_ROUTES, &"act4", false),
		_make_rgba_entry(&"prop_wax_stamp_tool", &"prop_wax_stamp_tool", "黄铜封蜡印", "木柄铜印压上温热红蜡，给明天留个记号。", V10_PROPS_PNG_DIR + "prop_wax_stamp_tool.png", ALL_ROUTES, &"act4", false),
		_make_rgba_entry(&"prop_wonton_box", &"prop_wonton_box", "冷冻馄饨盒", "自己包好冻在格子里，饿了随时下十个。", V10_PROPS_PNG_DIR + "prop_wonton_box.png", [&"chen", &"qiao", &"self"], &"act3", false),
	]
	return entries


static func get_canonical_props() -> Array[Dictionary]:
	var entries: Array[Dictionary] = [
		_make_rgba_entry(&"prop_tissue_pack", &"prop_tissue_pack", "末班车纸巾包", "软包装皱皱的，抽一张垫湿座刚刚好。", PROPS_PNG_DIR + "prop_tissue_pack.png", ALL_ROUTES, &"prologue", true),
		_make_rgba_entry(&"prop_veg_bag", &"prop_veg_bag", "青菜塑料袋", "一人份青菜挪到内侧，留出半个座位。", PROPS_PNG_DIR + "prop_veggie_bag.png", [&"chen", &"qiao", &"self"], &"prologue", true),
		_make_rgba_entry(&"prop_fog_glass", &"prop_fog_glass", "热柜起雾玻璃", "擦出一道透明弧，暖光里的饭团看清了。", PROPS_PNG_DIR + "prop_fog_glass.png", ALL_ROUTES, &"prologue", true),
		_make_rgba_entry(&"prop_riceball", &"prop_riceball", "便利店饭团", "选热的还是冷的，都可以照自己心意拿。", PROPS_PNG_DIR + "prop_riceball.png", ALL_ROUTES, &"prologue", true),
		_make_rgba_entry(&"prop_phone", &"prop_phone", "随身旧手机", "可按住听语音，也可以先翻扣在桌面歇会儿。", PROPS_PNG_DIR + "prop_phone_idle.png", ALL_ROUTES, &"act1", true),
		_make_rgba_entry(&"prop_rain_window", &"prop_rain_window", "阳台推拉雨窗", "内侧雾能擦开，窗扣也能推开三厘米缝。", PROPS_PNG_DIR + "prop_rain_window.png", ALL_ROUTES, &"act1", true),
		_make_rgba_entry(&"prop_voice_lamp", &"prop_voice_lamp", "老楼声控灯", "等它慢半拍亮起微颤一下，楼道就踏实了。", PROPS_PNG_DIR + "prop_voice_lamp.png", [&"chen", &"zhen", &"zhou", &"self"], &"act2", true),
		_make_rgba_entry(&"prop_warm_bag", &"prop_warm_bag", "门把保温袋", "提进屋里或放在地垫，掌心慢慢暖过来。", PROPS_PNG_DIR + "prop_porridge_bag.png", [&"chen", &"zhen", &"qiao", &"self"], &"act3", true),
		_make_rgba_entry(&"prop_calendar_note", &"prop_calendar_note", "碗底旧日历条", "掀开看一拍或再压回，都不催着读完。", PROPS_PNG_DIR + "prop_calendar_note.png", ALL_ROUTES, &"act2", true),
		_make_rgba_entry(&"prop_hot_cup", &"prop_hot_cup", "家常热水杯", "吹口气或捧在手里，暖意顺着杯壁漫上来。", PROPS_PNG_DIR + "prop_hot_mug.png", ALL_ROUTES, &"act1", true),
		_make_rgba_entry(&"prop_noodle_bowl", &"prop_noodle_bowl", "热汤面粥碗", "吃一口热的或留一半给明天，都有分量。", PROPS_PNG_DIR + "prop_steaming_bowl.png", ALL_ROUTES, &"act1", true),
		_make_rgba_entry(&"prop_tangerine", &"prop_tangerine", "桌角未剥橘子", "剥到一半停手也合法，橘香留在桌边。", PROPS_PNG_DIR + "prop_tangerine_whole.png", [&"chen", &"zhen", &"gu", &"self"], &"act1", true),
		_make_rgba_entry(&"prop_radio", &"prop_radio", "窗边老收音机", "转过杂波听听夜风和天气，随时也能关掉。", PROPS_PNG_DIR + "prop_radio.png", [&"zhen", &"zhou", &"gu", &"self"], &"act2", true),
		_make_rgba_entry(&"prop_desk_lamp", &"prop_desk_lamp", "书桌暖黄台灯", "低中高三档调光，夜里不把四周压黑。", PROPS_PNG_DIR + "prop_desk_lamp.png", ALL_ROUTES, &"act1", true),
		_make_rgba_entry(&"prop_thermos", &"prop_thermos", "老式花纹水壶", "弹开瓶塞倾倒热水，空壶回正比满壶轻。", PROPS_PNG_DIR + "prop_thermos.png", [&"chen", &"qiao", &"gu", &"self"], &"act3", true),
		_make_rgba_entry(&"prop_fold_seal", &"prop_fold_seal", "终幕折纸印章", "只折纸盖印不说话，也是完完整整的收尾。", PROPS_PNG_DIR + "prop_envelope_stamp.png", ALL_ROUTES, &"act4", true),
	]
	return entries


## Returns all 37 landed transparent RGBA prop PNGs (21 v9 + 16 v10).
static func get_all_rgba_props() -> Array[Dictionary]:
	var combined: Array[Dictionary] = []
	for item: Dictionary in get_landed_png_props():
		combined.append(item)
	for item: Dictionary in get_v10_png_props():
		combined.append(item)
	return combined


static func get_entry(item_id: StringName) -> Dictionary:
	for entry: Dictionary in get_all_3d_keepsakes():
		if entry.get(&"item_id", &"") == item_id:
			return entry
	for entry: Dictionary in get_all_rgba_props():
		if entry.get(&"item_id", &"") == item_id:
			return entry
	for entry: Dictionary in get_canonical_props():
		if entry.get(&"item_id", &"") == item_id:
			return entry
	return {}


static func get_3d_entry_for_prop(prop_id: StringName) -> Dictionary:
	var canonical: StringName = PropVisualStates.canonicalize_prop_id(prop_id)
	for entry: Dictionary in get_all_3d_keepsakes():
		var linked: StringName = entry.get(&"linked_prop_id", &"") as StringName
		if linked == prop_id or linked == canonical:
			return entry
	return {}


static func get_entries_for_route(
	route_id: StringName,
	family_boundary_locked: bool = false
) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for entry: Dictionary in get_all_3d_keepsakes():
		if _matches_route(entry, route_id, family_boundary_locked):
			out.append(entry)
	return out


static func get_museum_card(item_id: StringName) -> Dictionary:
	var entry: Dictionary = get_entry(item_id)
	if entry.is_empty():
		return {}
	return {
		&"item_id": entry.get(&"item_id", &""),
		&"title": entry.get(&"title", ""),
		&"description": entry.get(&"description", ""),
		&"kind": entry.get(&"kind", &"rgba"),
		&"unlock_act": entry.get(&"unlock_act", &""),
		&"camera_distance": entry.get(&"camera_distance", 0.55),
		&"camera_tilt_deg": entry.get(&"camera_tilt_deg", 24.0),
	}


## Validates that every discovered 3D `.glb` and all 37 landed RGBA `.png` files exist on disk
## and every museum-card title/description respects character limits (`<= 12` / `<= 24`).
static func verify_all_assets_exist() -> Array[String]:
	var problems: Array[String] = []
	var keepsakes: Array[Dictionary] = get_all_3d_keepsakes()
	for entry: Dictionary in keepsakes:
		var item_id: String = String(entry.get(&"item_id", &""))
		var glb_path: String = String(entry.get(&"glb_path", ""))
		var png_path: String = String(entry.get(&"preview_png_path", ""))
		var desc: String = String(entry.get(&"description", ""))
		var title: String = String(entry.get(&"title", ""))
		if glb_path == "" or not FileAccess.file_exists(glb_path):
			problems.append("missing_glb:%s:%s" % [item_id, glb_path])
		if png_path == "" or not ResourceLoader.exists(png_path):
			problems.append("missing_preview_png:%s:%s" % [item_id, png_path])
		if title.length() == 0 or title.length() > MAX_TITLE_CHARS:
			problems.append("bad_title_len:%s:%d" % [item_id, title.length()])
		if desc.length() == 0 or desc.length() > MAX_DESCRIPTION_CHARS:
			problems.append("bad_desc_len:%s:%d" % [item_id, desc.length()])

	var rgba_entries: Array[Dictionary] = get_all_rgba_props()
	for entry: Dictionary in rgba_entries:
		var item_id: String = String(entry.get(&"item_id", &""))
		var png_path: String = String(entry.get(&"png_path", ""))
		var desc: String = String(entry.get(&"description", ""))
		var title: String = String(entry.get(&"title", ""))
		if png_path == "" or not ResourceLoader.exists(png_path):
			problems.append("missing_rgba_png:%s:%s" % [item_id, png_path])
		if title.length() == 0 or title.length() > MAX_TITLE_CHARS:
			problems.append("bad_title_len:%s:%d" % [item_id, title.length()])
		if desc.length() == 0 or desc.length() > MAX_DESCRIPTION_CHARS:
			problems.append("bad_desc_len:%s:%d" % [item_id, desc.length()])
	return problems


static func _scan_v10_glb_filenames() -> PackedStringArray:
	var found: Array[String] = []
	var dir: DirAccess = DirAccess.open(MODELS_V10_DIR)
	if dir == null:
		return PackedStringArray()
	dir.list_dir_begin()
	var fname: String = dir.get_next()
	while fname != "":
		if not dir.current_is_dir() and fname.ends_with(".glb"):
			found.append(fname)
		fname = dir.get_next()
	dir.list_dir_end()
	found.sort()
	return PackedStringArray(found)


static func _build_curated_3d_map() -> Dictionary[StringName, Dictionary]:
	var list: Array[Dictionary] = [
		_make_3d_entry(&"noodle_bowl_3d", "粗瓷热汤面碗", "白瓷碗边还留着葱花香，先吃一口热的。", "noodle_bowl_3d.glb", &"prop_noodle_bowl", PROPS_PNG_DIR + "prop_steaming_bowl.png", 0.52, 26.0, ALL_ROUTES, &"act1"),
		_make_3d_entry(&"ceramic_mug_3d", "温水白瓷杯", "杯壁起了一层薄雾，捧在手心正好暖和。", "ceramic_mug_3d.glb", &"prop_hot_cup", PROPS_PNG_DIR + "prop_hot_mug.png", 0.44, 24.0, ALL_ROUTES, &"act1"),
		_make_3d_entry(&"tangerine_peeled_3d", "半剥砂糖橘", "橘皮剥到一半也没关系，汁水还留在指尖。", "tangerine_peeled_3d.glb", &"prop_tangerine", PROPS_PNG_DIR + "prop_tangerine_peeled.png", 0.40, 28.0, [&"chen", &"zhen", &"gu", &"self"], &"act1"),
		_make_3d_entry(&"smartphone_3d", "旧直板手机", "亮着未读语音条，也可以轻轻反扣在桌上。", "smartphone_3d.glb", &"prop_phone", PROPS_PNG_DIR + "prop_phone_idle.png", 0.46, 30.0, ALL_ROUTES, &"prologue"),
		_make_3d_entry(&"desk_lamp_3d", "暖黄旧台灯", "两千七百K的暖光，刚好够把书桌照亮。", "desk_lamp_3d.glb", &"prop_desk_lamp", PROPS_PNG_DIR + "prop_desk_lamp.png", 0.68, 22.0, ALL_ROUTES, &"act1"),
		_make_3d_entry(&"floral_thermos_3d", "花纹老保温壶", "陶土红漆壳有些磨损，倒出来的仍是滚水。", "floral_thermos_3d.glb", &"prop_thermos", PROPS_PNG_DIR + "prop_thermos.png", 0.64, 20.0, [&"chen", &"qiao", &"gu", &"self"], &"act3"),
		_make_3d_entry(&"porridge_bag_3d", "门把姜粥保温袋", "挂在门把上还温着，放下的人已经下楼了。", "porridge_bag_3d.glb", &"prop_warm_bag", PROPS_PNG_DIR + "prop_porridge_bag.png", 0.58, 24.0, [&"chen", &"zhen", &"qiao", &"self"], &"act3"),
		_make_3d_entry(&"vintage_radio_3d", "窗台旧收音机", "拧过一段杂波，能听见夜里低声报天气。", "vintage_radio_3d.glb", &"prop_radio", PROPS_PNG_DIR + "prop_radio.png", 0.60, 22.0, [&"zhen", &"zhou", &"gu", &"self"], &"act2"),
		_make_3d_entry(&"calendar_notebook_3d", "旧挂历纸条", "压在碗底的红格纸，折痕里夹着几行小字。", "calendar_notebook_3d.glb", &"prop_calendar_note", PROPS_PNG_DIR + "prop_calendar_note.png", 0.48, 32.0, ALL_ROUTES, &"act2"),
		_make_3d_entry(&"folded_umbrella_3d", "收拢雨伞", "伞面还带点湿气，靠在门边慢慢沥干。", "folded_umbrella_3d.glb", &"prop_umbrella", PROPS_PNG_DIR + "prop_umbrella.png", 0.72, 20.0, [&"chen", &"zhen", &"zhou", &"self"], &"prologue"),
		_make_3d_entry(&"onigiri_pack_3d", "热柜海苔饭团", "便利店暖柜里拿出来的，拆开一角就冒热气。", "onigiri_pack_3d.glb", &"prop_riceball", PROPS_PNG_DIR + "prop_riceball.png", 0.42, 26.0, ALL_ROUTES, &"prologue"),
		_make_3d_entry(&"veggie_tote_3d", "青菜塑料袋", "菜市场拎回来的半把青菜，叶尖还挂着水。", "veggie_tote_3d.glb", &"prop_veg_bag", PROPS_PNG_DIR + "prop_veggie_bag.png", 0.62, 24.0, [&"chen", &"qiao", &"self"], &"prologue"),
		_make_3d_entry(&"red_plastic_stool_3d", "红塑料矮凳", "夜宵摊雨棚下的红凳子，坐着听雨刚好。", "red_plastic_stool_3d.glb", &"prop_red_stool", PROPS_PNG_DIR + "prop_red_stool.png", 0.74, 22.0, [&"zhen", &"zhou", &"gu"], &"act2"),
		_make_3d_entry(&"pothos_plant_3d", "阳台绿萝小盆", "雨后窗台新抽出两片嫩叶，土面还湿润。", "pothos_plant_3d.glb", &"prop_pothos_pot", V10_PROPS_PNG_DIR + "prop_pothos_pot.png", 0.56, 24.0, ALL_ROUTES, &"act4"),
		_make_3d_entry(&"wooden_photo_frame_3d", "胡桃木旧相框", "黄昏光影落在木框上，不急着摆到正中。", "wooden_photo_frame_3d.glb", &"prop_sunset_photo", PROPS_PNG_DIR + "prop_sunset_photo.png", 0.52, 22.0, [&"qiao", &"gu", &"self"], &"act3"),
		_make_3d_entry(&"heart_wax_seal_3d", "暖红生活印章", "印泥边缘毛毛的也没关系，盖下就算留好了。", "heart_wax_seal_3d.glb", &"prop_wax_stamp_tool", V10_PROPS_PNG_DIR + "prop_wax_stamp_tool.png", 0.40, 30.0, ALL_ROUTES, &"act4"),
		_make_3d_entry(&"keepsake_wooden_tray_3d", "胡桃木纪念托盘", "晨光里收整好的木盘，把今晚的小物放稳。", "keepsake_wooden_tray_3d.glb", &"prop_fold_seal", PROPS_PNG_DIR + "prop_envelope_stamp.png", 0.76, 28.0, ALL_ROUTES, &"act4"),
		_make_3d_entry(&"balcony_window_frame_3d", "铝合金雨窗框", "推开三指宽的缝，雨声和风一起慢下来。", "balcony_window_frame_3d.glb", &"prop_rain_window", PROPS_PNG_DIR + "prop_rain_window.png", 0.92, 18.0, ALL_ROUTES, &"act4"),
		# Wave 3 handcrafted domestic 3D keepsakes
		_make_3d_entry(&"bamboo_clothes_pole_3d", "阳台竹晾衣杆", "雨后收进来的晒衣竹竿，还留着清淡皂香。", "bamboo_clothes_pole_3d.glb", &"prop_clothes_pole", V10_PROPS_PNG_DIR + "prop_clothes_pole.png", 0.78, 22.0, ALL_ROUTES, &"act2"),
		_make_3d_entry(&"bus_transit_card_3d", "末班车公交卡", "边角磨白的一卡通，陪着走过雨夜站台。", "bus_transit_card_3d.glb", &"prop_bus_card", V10_PROPS_PNG_DIR + "prop_bus_card.png", 0.36, 30.0, ALL_ROUTES, &"prologue"),
		_make_3d_entry(&"electric_kettle_3d", "深夜电热水壶", "烧开跳闸咔哒一声，厨房重新安静下来。", "electric_kettle_3d.glb", &"prop_kettle", V10_PROPS_PNG_DIR + "prop_kettle.png", 0.62, 22.0, ALL_ROUTES, &"act1"),
		_make_3d_entry(&"enamel_teacup_set_3d", "红边搪瓷茶杯", "老式奶油色搪瓷杯碟，热茶香气慢慢散开。", "enamel_teacup_set_3d.glb", &"prop_hot_cup", PROPS_PNG_DIR + "prop_hot_mug.png", 0.48, 26.0, [&"zhou", &"qiao", &"self"], &"act2"),
		_make_3d_entry(&"folded_towels_3d", "叠好棉毛巾", "晒过太阳的软棉毛巾，叠在阳台小柜上。", "folded_towels_3d.glb", &"prop_clothes_pole", V10_PROPS_PNG_DIR + "prop_clothes_pole.png", 0.56, 26.0, ALL_ROUTES, &"act4"),
		_make_3d_entry(&"garlic_mesh_bag_3d", "网兜紫皮蒜", "挂在厨房墙钉上的蒜头，烟火气最实在。", "garlic_mesh_bag_3d.glb", &"prop_garlic_cloves", V10_PROPS_PNG_DIR + "prop_garlic_cloves.png", 0.52, 24.0, [&"chen", &"qiao", &"self"], &"act3"),
		_make_3d_entry(&"ginger_tea_cup_3d", "红糖姜茶杯", "切了三片老姜的暖茶，驱散雨夜的寒意。", "ginger_tea_cup_3d.glb", &"prop_ginger_mug", V10_PROPS_PNG_DIR + "prop_ginger_mug.png", 0.46, 26.0, [&"chen", &"zhen", &"qiao", &"self"], &"act3"),
		_make_3d_entry(&"home_slippers_3d", "棉布家居拖鞋", "换上门口的软拖鞋，白天的疲惫先放门外。", "home_slippers_3d.glb", &"prop_slippers", V10_PROPS_PNG_DIR + "prop_slippers.png", 0.58, 28.0, ALL_ROUTES, &"act1"),
		_make_3d_entry(&"house_keys_tag_3d", "木牌门钥匙", "带着温润木牌的钥匙，拧开就是自己的灯。", "house_keys_tag_3d.glb", &"prop_house_keys", V10_PROPS_PNG_DIR + "prop_house_keys.png", 0.40, 30.0, ALL_ROUTES, &"act1"),
		_make_3d_entry(&"nightlight_plug_3d", "墙角小夜灯", "插在踢脚线上的暖光灯，深夜不刺眼。", "nightlight_plug_3d.glb", &"prop_nightlight", V10_PROPS_PNG_DIR + "prop_nightlight.png", 0.42, 24.0, ALL_ROUTES, &"act1"),
		_make_3d_entry(&"osmanthus_jar_3d", "干桂花玻璃罐", "软木塞封住秋天的甜香，泡茶撒一小撮。", "osmanthus_jar_3d.glb", &"prop_osmanthus_bookmark", V10_PROPS_PNG_DIR + "prop_osmanthus_bookmark.png", 0.48, 24.0, [&"zhen", &"zhou", &"gu", &"self"], &"act4"),
		_make_3d_entry(&"outage_lantern_3d", "停电应急小灯", "老楼停电时提在手里的暖光灯，稳稳照路。", "outage_lantern_3d.glb", &"prop_voice_lamp", PROPS_PNG_DIR + "prop_voice_lamp.png", 0.58, 22.0, [&"chen", &"zhen", &"zhou", &"self"], &"act2"),
		_make_3d_entry(&"parcel_box_twine_3d", "麻绳旧纸箱", "从巷口自提柜抱回来的包裹，留着明天拆。", "parcel_box_twine_3d.glb", &"prop_parcel_box", V10_PROPS_PNG_DIR + "prop_parcel_box.png", 0.62, 26.0, [&"zhen", &"gu", &"self"], &"act2"),
		_make_3d_entry(&"soy_milk_cup_3d", "热豆浆纸杯", "套着瓦楞杯套的温热豆浆，早起路上正好。", "soy_milk_cup_3d.glb", &"prop_hot_cup", PROPS_PNG_DIR + "prop_hot_mug.png", 0.46, 24.0, ALL_ROUTES, &"prologue"),
		_make_3d_entry(&"steamed_bun_plate_3d", "白瓷盘热包子", "清晨蒸好的软白包子，热气在盘沿打转。", "steamed_bun_plate_3d.glb", &"prop_steamed_bun", V10_PROPS_PNG_DIR + "prop_steamed_bun.png", 0.50, 28.0, ALL_ROUTES, &"prologue"),
		_make_3d_entry(&"watering_can_3d", "阳台长嘴水壶", "晨光里给绿萝浇水的小壶，水线细细落下。", "watering_can_3d.glb", &"prop_watering_can", V10_PROPS_PNG_DIR + "prop_watering_can.png", 0.58, 24.0, ALL_ROUTES, &"act4"),
		_make_3d_entry(&"wonton_box_3d", "冷冻小馄饨盒", "排得整整齐齐的鲜肉馄饨，深夜随时能煮。", "wonton_box_3d.glb", &"prop_wonton_box", V10_PROPS_PNG_DIR + "prop_wonton_box.png", 0.56, 28.0, [&"chen", &"qiao", &"self"], &"act3"),
	]
	var out: Dictionary[StringName, Dictionary] = {}
	for item: Dictionary in list:
		var k: StringName = item.get(&"item_id", &"") as StringName
		out[k] = item
	return out


static func _make_dynamic_3d_fallback(item_id: StringName, filename: String) -> Dictionary:
	return _make_3d_entry(
		item_id,
		"日常纪念小物",
		"留在桌面的一件生活小物，转动看看细节。",
		filename,
		&"prop_fold_seal",
		PROPS_PNG_DIR + "prop_envelope_stamp.png",
		0.56,
		24.0,
		ALL_ROUTES,
		&"act4"
	)


static func _matches_route(
	entry: Dictionary,
	route_id: StringName,
	family_boundary_locked: bool
) -> bool:
	if family_boundary_locked and not bool(entry.get(&"family_boundary_safe", true)):
		return false
	var routes_var: Variant = entry.get(&"unlock_routes", [])
	if routes_var is Array:
		var routes: Array = routes_var as Array
		if routes.is_empty():
			return true
		if route_id == &"":
			return true
		return routes.has(route_id)
	return true


static func _make_3d_entry(
	item_id: StringName,
	title: String,
	description: String,
	glb_filename: String,
	linked_prop_id: StringName,
	preview_png_path: String,
	camera_distance: float,
	camera_tilt_deg: float,
	unlock_routes: Array[StringName],
	unlock_act: StringName
) -> Dictionary:
	return {
		&"item_id": item_id,
		&"kind": &"glb_3d",
		&"title": title,
		&"description": description,
		&"glb_path": MODELS_V10_DIR + glb_filename,
		&"linked_prop_id": linked_prop_id,
		&"preview_png_path": preview_png_path,
		&"camera_distance": camera_distance,
		&"camera_tilt_deg": camera_tilt_deg,
		&"camera_fov_deg": DEFAULT_CAMERA_FOV_DEG,
		&"unlock_routes": unlock_routes.duplicate(),
		&"unlock_act": unlock_act,
		&"family_boundary_safe": true,
	}


static func _make_rgba_entry(
	item_id: StringName,
	canonical_prop_id: StringName,
	title: String,
	description: String,
	png_path: String,
	unlock_routes: Array[StringName],
	unlock_act: StringName,
	is_canonical: bool
) -> Dictionary:
	return {
		&"item_id": item_id,
		&"kind": &"rgba_canonical" if is_canonical else &"rgba_asset",
		&"canonical_prop_id": canonical_prop_id,
		&"title": title,
		&"description": description,
		&"png_path": png_path,
		&"unlock_routes": unlock_routes.duplicate(),
		&"unlock_act": unlock_act,
		&"family_boundary_safe": true,
	}
