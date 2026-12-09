extends SceneTree
## Runner próprio, sem tela: godot --headless --path . -s res://tests/runner.gd
## Acha tests/**/test_*.gd, roda cada método test_*() e sai com código 1 se algo falhar.

const TEST_ROOT := "res://tests"

var _total := 0
var _failed := 0
var _errors := _ErrorCatcher.new()


## Captura erros do motor (ex.: erro de execução dentro de um teste).
class _ErrorCatcher extends Logger:
	var messages: PackedStringArray = []

	func _log_error(function: String, file: String, line: int, code: String, rationale: String,
			_editor_notify: bool, _error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		messages.append("erro em %s:%d (%s): %s" % [file, line, function, rationale if rationale else code])


func _initialize() -> void:
	OS.add_logger(_errors)
	for path in _find_tests(TEST_ROOT):
		_run_file(path)
	print("\nTestes: %d | passaram: %d | falharam: %d" % [_total, _total - _failed, _failed])
	quit(1 if _failed > 0 or _total == 0 else 0)


func _find_tests(dir_path: String) -> PackedStringArray:
	var found: PackedStringArray = []
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return found
	for sub in dir.get_directories():
		found.append_array(_find_tests(dir_path.path_join(sub)))
	for file in dir.get_files():
		if file.begins_with("test_") and file.ends_with(".gd"):
			found.append(dir_path.path_join(file))
	found.sort()
	return found


func _run_file(path: String) -> void:
	var script: GDScript = load(path)
	if script == null or not script.can_instantiate():
		_total += 1
		_failed += 1
		print("FALHOU %s (não carregou)" % path)
		return
	for method in script.get_script_method_list():
		var test_name: String = method["name"]
		if not test_name.begins_with("test_"):
			continue
		var test = script.new()
		_errors.messages.clear()
		test.call(test_name)
		test.failures.append_array(_errors.messages)
		_total += 1
		if test.failures.is_empty():
			print("ok     %s::%s" % [path.get_file(), test_name])
		else:
			_failed += 1
			print("FALHOU %s::%s" % [path.get_file(), test_name])
			for f in test.failures:
				print("       - " + f)
