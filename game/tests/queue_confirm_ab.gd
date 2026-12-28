extends SceneTree
## Mengukur berapa cepat nama pemesan tampil di layar (docs/research/retensi-live-antrean.md).
## Berjalan juga pada build A (02fccbc), yang menampilkan kabar masuk di feed bersama:
## godot --path game --resolution 1080x1920 --script res://tests/queue_confirm_ab.gd -- --label=B

const Main := preload("res://view/main.gd")
const Config := preload("res://core/config.gd")
const LIMIT_MS := 3000.0
const CASES: Array[String] = ["satu", "sepuluh", "tiga puluh", "seratus", "trafik", "nama panjang", "nama sama",
		"duplikat", "sudah aktif", "antrean penuh", "bangun kembali"]

var _main: Main
var _orders: Array[Dictionary] = []
var _rejected := 0
var _false_names := 0
var _seen_feed: Array[Dictionary] = []
var _number := 0


func _initialize() -> void:
	var label := "B"
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--label="):
			label = argument.trim_prefix("--label=")
	print("build | kasus | diterima | ditolak | tampil <=3 dtk | terlewat | keliru | p50 ms | p95 ms | maks ms | tampil tersingkat ms")
	for case in CASES:
		await _run_case(label, case)
	quit()


func _run_case(label: String, case: String) -> void:
	seed(7)
	_main = Main.new()
	_main._args = {"scenario": "antrean"} # nama yang tidak dikenal: sesi kosong, tanpa menyimpan
	root.add_child(_main)
	_orders.clear()
	_seen_feed.clear()
	_rejected = 0
	_false_names = 0
	_number = 0
	await _watch(0.5)
	match case:
		"satu":
			_order()
		"sepuluh":
			_burst(10)
		"tiga puluh":
			_burst(30)
		"seratus":
			_burst(100)
		"trafik":
			# 12 detik: 2 pesanan, 10 komentar, 20 like, dan 0,5 gift per detik.
			for i in 24:
				_order()
				for k in 5:
					_send("chat", "ramai-%d" % (i * 5 + k), "Penonton %d" % (i * 5 + k), "ayo tahan %d" % (i * 5 + k))
				_main.sim.submit_event(_event("like", "ramai-1", "Penonton 1", "", 10))
				if i % 4 == 0:
					_send("gift", "pemesan-1", "Pemesan 1", "")
				await _watch(0.5)
		"nama panjang":
			for i in 10:
				_order("", "Wulandari Kusumaningrum %d" % i)
		"nama sama":
			for i in 5:
				_order("", "Budi")
		"duplikat":
			var event := _event("chat", "kembar", "Kembar", "bakso")
			_submit_order(event)
			_submit_order(event)
		"sudah aktif":
			_order("aktif", "Aktif")
			_order("aktif", "Aktif")
		"antrean penuh":
			# Diisi langsung sampai tersisa empat tempat, tanpa kabar masuk.
			for i in Config.MAX_PENDING - 4:
				_main.sim.pending.append({"user_id": "awal-%d" % i, "name": "Awal %d" % i, "gift_look": false})
				_main.sim._pending_users["awal-%d" % i] = true
			_burst(10)
		"bangun kembali":
			_main.sim.break_wall()
			await _watch(1.0)
			_burst(5)
	await _watch(4.5)
	_report(label, case)
	_main.queue_free()
	await process_frame


func _event(type: String, user_id: String, viewer_name: String, text: String, count := 1) -> Dictionary:
	_number += 1
	return {"id": "uji-%d" % _number, "type": type, "user_id": user_id, "name": viewer_name, "text": text, "count": count}


func _send(type: String, user_id: String, viewer_name: String, text: String) -> void:
	_main.sim.submit_event(_event(type, user_id, viewer_name, text))


func _burst(count: int) -> void:
	for i in count:
		_order()


func _order(user_id := "", viewer_name := "") -> void:
	var id := _number + 1
	_submit_order(_event("chat", user_id if user_id != "" else "pemesan-%d" % id,
			viewer_name if viewer_name != "" else "Pemesan %d" % id, "bakso"))


func _submit_order(event: Dictionary) -> void:
	var at := Time.get_ticks_usec()
	if _main.sim.submit_event(event) == "accepted":
		_orders.append({"user_id": event.user_id, "name": _main.sim._safe_name(event, event.user_id), "at": at, "first": 0, "last": 0})
	else:
		_rejected += 1


## Mencatat setelah setiap frame selesai digambar, dengan jam nyata.
func _watch(seconds: float) -> void:
	var until := Time.get_ticks_usec() + int(seconds * 1000000.0)
	while Time.get_ticks_usec() < until:
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		if "confirm" in _main.hud:
			_watch_confirm(now)
		else:
			_watch_feed(now)


func _watch_confirm(now: int) -> void:
	for entry: Dictionary in _main.hud.confirm.page:
		var found := false
		for order in _orders:
			if order.user_id == entry.user_id:
				_mark(order, now)
				found = true
		if not found and not _known(entry):
			_false_names += 1


func _watch_feed(now: int) -> void:
	var lines := mini(2 if _main.sim.resting.is_empty() else 1, _main.hud._feed.size())
	for i in lines:
		var entry: Dictionary = _main.hud._feed[i]
		if not str(entry.text).ends_with(" pesan bakso"):
			continue
		var matched: Array = _seen_feed.filter(func(seen: Dictionary) -> bool: return is_same(seen.entry, entry))
		if not matched.is_empty():
			if matched[0].order != null:
				_mark(matched[0].order, now)
			continue
		# Satu kabar mengonfirmasi satu pesanan, yaitu yang paling lama dengan nama itu.
		var owner: Variant = null
		for order in _orders:
			if order.first == 0 and entry.text == "%s pesan bakso" % order.name:
				owner = order
				_mark(order, now)
				break
		if owner == null:
			_false_names += 1
		_seen_feed.append({"entry": entry, "order": owner})


func _known(entry: Dictionary) -> bool:
	if _seen_feed.any(func(seen: Dictionary) -> bool: return is_same(seen.entry, entry)):
		return true
	_seen_feed.append({"entry": entry, "order": null})
	return false


func _mark(order: Dictionary, now: int) -> void:
	if order.first == 0:
		order.first = now
	order.last = now


func _report(label: String, case: String) -> void:
	var times: Array[float] = []
	var shortest := INF
	for order in _orders:
		if order.first == 0:
			continue
		var wait: float = (order.first - order.at) / 1000.0
		if wait <= LIMIT_MS:
			times.append(wait)
			shortest = minf(shortest, (order.last - order.first) / 1000.0)
	times.sort()
	var row: Array[String] = [label, case, str(_orders.size()), str(_rejected), str(times.size()),
			str(_orders.size() - times.size()), str(_false_names)]
	if times.is_empty():
		row.append_array(["-", "-", "-", "-"])
	else:
		for part: float in [0.5, 0.95, 1.0]:
			row.append("%.0f" % times[maxi(0, ceili(times.size() * part) - 1)])
		row.append("%.0f" % shortest)
	print(" | ".join(row))
