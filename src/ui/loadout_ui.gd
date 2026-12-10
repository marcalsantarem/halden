class_name LoadoutUi
## Interface da arma em mãos, da cura e da tela de morte (T-026; combate-turnos 14; decisões 21,
## 22, 23, 25): funções puras de texto e lugar na tela. Não decide regras: lê Player/TurnController.

const HEALS: Array[StringName] = [&"bandage", &"medkit"]
const BTN_W := 42
const BTN_H := 24
const BTN_GAP := 4
const EDGE_PAD := 4
const CHOICE_W := 76.0
const DEATH_BTN := Vector2(72, 20)
const DEATH_GAP := 8

## Desenho da arma (linhas separadas por espaço, "#" aceso); largura na chave w.
const ICONS := {
	&"pistol": {w = 8, bits = "######## ######## .##.... .#....."},
	&"knife": {w = 8, bits = "....###. ######## ###....."},
	&"crowbar": {w = 9, bits = "#........ .######## ........#"},
}


## Há arma em mãos? &"" é mãos vazias (começo do Ato I, decisão 28).
static func has_weapon(id: StringName) -> bool:
	return id != &""


## Nome da arma ("FACA"); sem arma, "SEM ARMA"; id desconhecido vira o próprio id.
static func weapon_name(id: StringName) -> String:
	if not has_weapon(id):
		return UiText.t("weapon.none")
	var key := "weapon.%s" % id
	var s := UiText.t(key)
	return String(id).to_upper() if s == key else s


## Nome que cabe em max_px (botão ARMA no toque, H8): o nome cheio ou a forma curta "weapon.<id>_short".
static func weapon_fit_name(id: StringName, max_px: int) -> String:
	var name := weapon_name(id)
	if PixelFont.measure(name) <= max_px:
		return name
	var key := "weapon.%s_short" % id
	var short := UiText.t(key)
	return name if short == key else short


## Desenho da arma no HUD; vazio sem arma ou com id sem desenho (nunca cai na faca, T-044).
static func weapon_icon(id: StringName) -> Dictionary:
	return ICONS.get(id, {})


## Munição só aparece para arma de fogo (a pistola).
static func shows_ammo(id: StringName) -> bool:
	return id == &"pistol"


## Próxima arma da lista (volta ao início); &"" se não há para onde trocar.
static func next_weapon(weapons: Array, equipped: StringName) -> StringName:
	if weapons.size() < 2:
		return &""
	var i := weapons.find(equipped)
	return StringName(weapons[(i + 1) % weapons.size()])


## Arma em mãos é branca (faca, pé de cabra)? Lê os números do TurnController.
static func is_melee(turn: TurnController) -> bool:
	return turn != null and CombatRules.is_melee(turn.weapon())


## Texto da cura que sobe sobre o jogador ("+35").
static func heal_popup(amount: int) -> String:
	return UiText.t("pop.heal", {n = amount})


## Rótulo do item no escolhedor ("CURATIVO +35 X2").
static func heal_label(item: StringName, amount: int, count: int) -> String:
	return UiText.t("heal.%s" % item, {n = amount, c = count})


## Escolher item na luta? Só quando há mais de um tipo usável (senão usa o que houver).
static func needs_item_choice(items: Array) -> bool:
	return items.size() > 1


## Botões do escolhedor de item (curativo, kit), empilhados acima de anchor (o botão Item);
## alinhados pela borda de anchor que fica do lado de fora da tela (não cobrem outros botões).
static func item_choice_rects(anchor: Rect2, items: Array, screen_w := 384.0) -> Dictionary:
	var out := {}
	var w := maxf(anchor.size.x, CHOICE_W)
	var x := anchor.position.x if anchor.get_center().x < screen_w / 2.0 else anchor.end.x - w
	var y := anchor.position.y
	for i in range(items.size() - 1, -1, -1):
		y -= BTN_H + BTN_GAP
		out[items[i]] = Rect2(x, y, w, BTN_H)
	return out


## Botões de exploração (toque) a mais: CURA e ARMA, na coluna ao lado de USAR/LUZ.
static func explore_rects(size: Vector2, safe := Vector4.ZERO) -> Dictionary:
	var base := CombatUiLogic.button_rects(size, safe, true)
	var use: Rect2 = base[&"use"]
	var light: Rect2 = base[&"flashlight"]
	var dx := BTN_W + BTN_GAP
	return {
		&"heal": Rect2(use.position - Vector2(dx, 0), use.size),
		&"weapon": Rect2(light.position - Vector2(dx, 0), light.size),
	}


## Botão ARMA na luta: clássico na coluna do meio (livre); simples acima do ATACAR.
static func weapon_rect_turn(size: Vector2, safe: Vector4, simple: bool) -> Rect2:
	if simple:
		var atk: Rect2 = SimpleCombat.button_rects(size, safe)[&"attack"]
		return Rect2(atk.position.x, atk.position.y - BTN_GAP - SimpleCombat.BTN_H, atk.size.x, SimpleCombat.BTN_H)
	var r: Dictionary = CombatUiLogic.button_rects(size, safe, false)
	var reload: Rect2 = r[&"reload"]
	return Rect2(reload.position.x, reload.position.y - BTN_GAP - BTN_H, BTN_W, BTN_H)


# --- Tela de morte ---

## Opções da tela de morte: CONTINUAR (só com checkpoint) e RECOMEÇAR.
static func death_options(has_checkpoint: bool) -> Array[StringName]:
	if has_checkpoint:
		return [&"continue", &"restart"] as Array[StringName]
	return [&"restart"] as Array[StringName]


## Lugar dos botões da tela de morte, lado a lado e centrados abaixo do título.
static func death_rects(size: Vector2, options: Array) -> Dictionary:
	var n := options.size()
	var total := n * DEATH_BTN.x + (n - 1) * DEATH_GAP
	var x := size.x / 2.0 - total / 2.0
	var y := size.y / 2.0 + 10.0
	var out := {}
	for o in options:
		out[o] = Rect2(roundf(x), y, DEATH_BTN.x, DEATH_BTN.y)
		x += DEATH_BTN.x + DEATH_GAP
	return out


## Seleção do teclado na tela de morte, andando step (−1/+1) e parando nas pontas.
static func move_selection(i: int, step: int, n: int) -> int:
	return clampi(i + step, 0, maxi(0, n - 1))
