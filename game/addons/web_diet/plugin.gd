@tool
extends EditorPlugin

const Diet: GDScript = preload("res://addons/web_diet/diet.gd")

var _diet: EditorExportPlugin


func _enter_tree() -> void:
	_diet = Diet.new()
	add_export_plugin(_diet)


func _exit_tree() -> void:
	remove_export_plugin(_diet)
