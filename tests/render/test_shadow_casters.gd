# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Lighter shadow casters (2026-12-28): the guests' shadow body, and the
## shadow settings that are only sent to the engine when they change.

const CrowdView = preload("res://src/render/crowd_view.gd")
const ViewQuality = preload("res://src/render/view_quality.gd")


func after_each() -> void:
	CrowdView.shadow_body = true


func test_the_shadow_body_is_lighter_than_the_far_figure() -> void:
	var body: int = CrowdView.make_shadow_mesh().get_faces().size() / 3
	var far: int = CrowdView.make_tiny_mesh(false).get_faces().size() / 3
	assert_true(body > 20 and body < far * 0.7, "shadow body %d, far figure %d" % [body, far])


func test_each_zoom_casts_with_the_lighter_body() -> void:
	var c: CrowdView = CrowdView.new()
	var meshes: Array[ArrayMesh] = [ArrayMesh.new(), ArrayMesh.new(), ArrayMesh.new(), ArrayMesh.new()]
	c._lod = 0
	assert_eq(c._shade_mesh(meshes), meshes[2], "near: the far figure")
	c._lod = 1
	assert_eq(c._shade_mesh(meshes), meshes[3], "middle: the shadow body")
	var three: Array[ArrayMesh] = meshes.slice(0, 3)
	assert_eq(c._shade_mesh(three), meshes[2], "staff have no shadow body")
	CrowdView.shadow_body = false
	c._lod = 0
	assert_eq(c._shade_mesh(meshes), meshes[1], "the old way near")
	c._lod = 1
	assert_eq(c._shade_mesh(meshes), meshes[2], "the old way in the middle")
	c.free()


func test_an_unchanged_filter_or_atlas_is_not_sent_again() -> void:
	var filter_was: int = ViewQuality.filter_now
	var atlas_was: int = ViewQuality.atlas_now
	var setting: int = int(ProjectSettings.get_setting_with_override(ViewQuality.FILTER_SETTING))
	ViewQuality.filter_now = -1
	ViewQuality.set_filter(setting)
	assert_eq(ViewQuality.filter_now, -1, "the project's own filter is not sent")
	var size: int = int(ProjectSettings.get_setting_with_override(ViewQuality.ATLAS_SETTING))
	ViewQuality.atlas_now = -1
	ViewQuality.set_atlas(size)
	assert_eq(ViewQuality.atlas_now, -1, "the project's own atlas is not sent")
	ViewQuality.filter_now = filter_was
	ViewQuality.atlas_now = atlas_was
