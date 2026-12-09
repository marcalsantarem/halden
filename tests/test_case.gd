extends RefCounted
## Base dos testes. Cada arquivo tests/**/test_*.gd estende este script
## e define métodos test_*(). Asserções registram falhas sem parar o runner.

var failures: PackedStringArray = []


func assert_true(cond: bool, msg := "") -> void:
	if not cond:
		failures.append("esperado verdadeiro. " + msg)


func assert_false(cond: bool, msg := "") -> void:
	if cond:
		failures.append("esperado falso. " + msg)


func assert_eq(actual: Variant, expected: Variant, msg := "") -> void:
	if typeof(actual) != typeof(expected) or actual != expected:
		failures.append("esperado %s, veio %s. %s" % [str(expected), str(actual), msg])


func assert_not_null(value: Variant, msg := "") -> void:
	if value == null:
		failures.append("esperado não nulo. " + msg)
