extends SceneTree
## Small visual review copies for text-only CI clients. Preserve native PNGs separately.
func _initialize():
	var args := OS.get_cmdline_user_args()
	if args.size() != 1:
		quit(1)
		return
	var stills := [0,20,82,150,65,205,289,291,333,355,583,600,608,623,650,690,700,701,702,808,820,930,1008,1020,1130,1208,1220,1330,1400,1401,1402,7330,7640,7720,7740,17740,8180,8460,1501,1502,1503,1504,1505,3580,3600,3620,5400,7200,1600,1601,1602,1603,1604,1605,1606,1610,1611,1640,1680,1700,1701,1702,1710,1711,1712,1720,1721,1722,1730,1731,1732,1733,1734,1740,1741,11900,11928,12356,11850,11902,12031,12097,12164]
	# Keep the captured files intact. Include representatives from the actual
	# movement sequences alongside the stills for remote engineering inspection.
	var motion := {8101:"court-0000.jpg",8102:"court-0045.jpg",8103:"court-0087.jpg",
		8201:"escape-0000.jpg",8202:"escape-0006.jpg",8203:"escape-0023.jpg"}
	for frame in stills+motion.keys():
		var picture := Image.new()
		var file := args[0].path_join(motion.get(frame,"stop-%04d.png" % frame))
		if picture.load(file) != OK or picture.get_size() != Vector2i(1920,1080):
			printerr("FAIL missing 1080p frame ", frame)
			quit(1)
			return
		picture.resize(960,540,Image.INTERPOLATE_BILINEAR)
		var data := Marshalls.raw_to_base64(picture.save_jpg_to_buffer(0.78))
		if data.is_empty():
			quit(1)
			return
		print("::group::View ", frame)
		for i in range(0, data.length(), 2000):
			print("VIEW ", frame, " ", i, " ", data.substr(i,2000))
		print("::endgroup::")
	quit(0)
