# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends PathGraph
## A path graph that answers nodes_at() from its node list, for tool tests.


func nodes_at(tile: Vector2i) -> Array[PathNode]:
	var out: Array[PathNode] = []
	var ids: Array = nodes.keys()
	ids.sort()
	for id: int in ids:
		if nodes[id].tile == tile:
			out.append(nodes[id])
	return out
