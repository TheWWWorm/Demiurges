extends RefCounted
## Correct recognized instructions in the two original EL2 boss scripts.
## The mounted scripts supply their decks, probabilities and other behavior.
## Only in-memory prototypes change; neither archives nor Lua truth rules do.
const DIAMANDA := "maps/e2mission44cdiamanda.scp.sobj"
const WHITE_LORD := "maps/e2mission54cwhitelord.scp.sobj"
const BIAS := 33554431
const PUSH_NIL := (1 << 6) | 4
const FLAGS := ["bEnchant", "bSummon", "bSorcery"]

static func _integer(value: int) -> int:
	return ((value + BIAS) << 6) | 6

static func _prototype(vm: ELLuaVM, name: String) -> Dictionary:
	var function: Variant = vm.globals.get(name)
	return function.prototype if function is ELLuaVM.Closure else {}

static func _global(p: Dictionary, pc: int, name: String, opcode := 12) -> bool:
	var code: PackedInt64Array = p.get("code", PackedInt64Array())
	if pc < 0 or pc >= code.size() or (code[pc] & 63) != opcode: return false
	return p.strings[code[pc] >> 6] == name

static func _class_test(p: Dictionary) -> bool:
	return p.get("parameters") == 2 and p.get("code", []).size() == 27 and _global(p, 5, "ExGetSpellClass") and _global(p, 16, "Summon", 7) and _global(p, 19, "bSummon", 19)

static func _clear_events(p: Dictionary) -> bool:
	if p.get("parameters") != 0 or p.get("code", []).size() != 7: return false
	for i in FLAGS.size():
		if p.code[i * 2] != _integer(0) or not _global(p, i * 2 + 1, FLAGS[i], 19): return false
	return true

static func _ward_gates(p: Dictionary) -> bool:
	if p.get("parameters") != 1 or p.get("code", []).size() != 63: return false
	for pc: int in [24, 38, 52]:
		if (p.code[pc] & 63) != 39 or (p.code[pc] >> 6) - BIAS != 7 or not _global(p, pc - 4, "GetAmount") or not _global(p, pc + 1, "ExAddSpellToHand"): return false
	return _global(p, 60, "ClearEvents")

static func _draw_loop(p: Dictionary) -> bool:
	return p.get("parameters") == 1 and p.get("code", []).size() == 117 and _global(p, 2, "GetAmount") and p.code[6] == _integer(0) and p.code[8] == _integer(1) and (p.code[9] & 63) == 44 and _global(p, 12, "DRCD", 7)

static func _pale_test(p: Dictionary) -> bool:
	return p.get("parameters") == 1 and p.get("code", []).size() == 14 and _global(p, 0, "ExGetNewCreatureBaseStat") and p.code[1] == _integer(23) and (p.code[3] & 63) == 39 and (p.code[3] >> 6) - BIAS == 7

static func _jump(opcode: int) -> bool:
	return (opcode >= 32 and opcode <= 42) or (opcode >= 44 and opcode <= 47)

## Replace selected boolean jumps with `value <= 0`, relocating every jump
## through the inserted PUSHINT instructions, including loop back edges.
static func _positive_gates(p: Dictionary, positions: Array[int]) -> void:
	var original: PackedInt64Array = p.code
	var offsets := PackedInt32Array()
	var size := 0
	for pc in original.size():
		offsets.append(size)
		size += 2 if positions.has(pc) else 1
	var changed := PackedInt64Array()
	for pc in original.size():
		var word := original[pc]
		var opcode := int(word & 63)
		if positions.has(pc):
			changed.append(_integer(0))
			opcode = 35 # JMPLE: skip this branch when its numeric amount is zero.
		if _jump(opcode):
			var target := pc + 1 + (word >> 6) - BIAS
			word = ((int(offsets[target]) - changed.size() - 1 + BIAS) << 6) | opcode
		changed.append(word)
	p.code = changed
	p.stack = int(p.stack) + 1

static func apply(name: String, vm: ELLuaVM) -> bool:
	var key := ELBattleScripts.chunk_path(name)
	if key not in [DIAMANDA, WHITE_LORD]: return false
	var cast := _prototype(vm, "CHook_OnVisualPostSpellCast")
	var turn := _prototype(vm, "CHook_BeginMyTurn")
	if not _class_test(cast): return false
	if key == DIAMANDA:
		var clear := _prototype(vm, "ClearEvents")
		if not _clear_events(clear) or not _ward_gates(turn): return false
		var code: PackedInt64Array = clear.code
		for pc: int in [0, 2, 4]: code[pc] = PUSH_NIL
		clear.code = code
		_positive_gates(turn, [24, 38, 52])
	else:
		var fighter := _prototype(vm, "IsPaleFighter")
		if not _draw_loop(turn) or not _pale_test(fighter): return false
		var code: PackedInt64Array = turn.code
		code[6] = _integer(1) # Execute exactly GetAmount draws, including none.
		turn.code = code
		_positive_gates(fighter, [3])
	var strings: Array[String] = cast.strings
	strings[cast.code[16] >> 6] = "Creature"
	cast.strings = strings
	return true

## Older mid-battle saves contain the original zero-valued reset flags.
## Preserve real pending reactions (one); discard only those false resets.
static func restore(name: String, vm: ELLuaVM) -> void:
	if ELBattleScripts.chunk_path(name) != DIAMANDA: return
	for flag: String in FLAGS:
		var value: Variant = vm.globals.get(flag)
		if (value is int or value is float) and value == 0: vm.globals[flag] = null
