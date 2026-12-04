extends SceneTree

func _initialize() -> void:
	var hidden_lists := [[0], [1], [1, 2], [1, 2, 10], [1, 9], [1, 10], [2], [9], [10],
		[10, 11], [12, 13, 14, 15, 16, 17, 18, 19], [99], [100], [999], [1000], [2147483647]]
	var sources := [0, 1, 2, 9, 10, 11, 12, 19, 20, 99, 100, 101, 109, 110, 119, 999, 1000, 2147483647, 9223372036854775807]
	var full_order := []
	var compact_order := []
	var sequence := 0
	for cells: Array in hidden_lists:
		for count in range(cells.size() + 1):
			for source: int in sources:
				var entry := {"id": "cell:%d" % source, "cells": cells, "count": count}
				full_order.append([JSON.stringify(entry, "", true), sequence])
				compact_order.append([JSON.stringify(cells) + str(count) + str(source), sequence])
				sequence += 1
	full_order.sort()
	compact_order.sort()
	for position in sequence:
		if full_order[position][1] != compact_order[position][1] or (position > 0 and compact_order[position-1][0] == compact_order[position][0]):
			printerr("Ordering or uniqueness failed at ", position)
			quit(1)
			return
	print("KEY_ORDER_OK ", sequence)
	quit()
