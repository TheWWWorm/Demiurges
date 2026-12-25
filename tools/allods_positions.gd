extends SceneTree
## Recreate positions from the actual commands of the guided games and the White Flower trial.
## Regenerate via --headless --path game --script ../tools/allods_positions.gd
## and an explicit -- --out=... . No changes to the player's quick saves.
##
## One entry per turn. Slash separates defence from attack, A and B declare
## combatants, S is a Banshee shot, X a Crossbow shot and I starts a spell id.
## A spell's optional number is the target, except for Clairvoyance’s zero-based pick.
## Acid Blast supplies both the wearer and the chosen enchantment ID.

const ROAD := [
	"",
	"",
	"IC30",
	"IS01.2 IC07",
	"IS04.3",
	"IC02 IS09.4",
	"IC22",
	"IC13.5 IS01.5",
	"A5 IC23.6",
	"IC18",
	"A5 A7 IC08.8 IC01 IC30",
	"IS01.11 IC02 IC01 IC11.8",
	"IS01.12 A5 A7 A9 A10 IE18.8 IS02+DU.13 IS19.8.16 / B8.7 B14.9",
	"IC29.7 A14",
	"IC08.13 A5",
	"IS01+EF.5 IC13.16 IS09.15 A14 A15 / B10.15",
	"IS11.0 IC25 A18",
	"IC01 IC01 IS20 IS20 A14 A15 A17 IC01",
	"A18 IS01.17 IC08.17 / B19.18",
	"IC29.18 IS01.22 A14 A15 A20 A21",
	"IS19.15.20",
	"A14 A15 A23",
]
const SHELL := [
	"",
	"IC06",
	"IC12",
	"IS11.2 IC04",
	"IC16 A3 / B2.3",
	"IC02",
	"IE14 IC02 A3 A5 / B6.3 B4.5",
	"IS03+EF IS01.5",
	"IC06 IE01.8 IE04.8",
	"IC18",
	"IC26",
	"A9 IC10 IS14.0 IC09 / B10.9",
	"IS12 A10 A8",
	"IC24 IS18.13 IS18.13",
	"IS01.13 IC23.13 IS11.1 IC06 A10 A8",
	"IS14.0 IS03 IE14",
	"IC04 A10 A14 A8",
	"IS11.2 IE14",
	"A10",
]
const BABUR := [
	"IC06",
	"IC04",
	"IC12",
	"IC28 IC06 A3 / B4.3",
	"IE05.5 A4",
	"IC21",
	"IE04.2 IS11.1 IC06",
	"IC17 IS17 A7 / B8.7",
	"IC23.5",
	"IS04.4 IE01.9 IS17 A9 A7 A6 / B10.6 B2.7",
	"IC26",
	"IC17 IC12",
	"A10 A11 IS12",
	"IE03.9 IE06.12 A9 A7 A12",
	"IC02 IC04 IE14 IS08",
	"IC21 IC09 A9 A7 A12 / B11.7 B14.9 B15.12 B10.7",
	"IS01.17 IE05.9",
	"IC16 IC12 IE02.16",
	"",
	"IC16 IC09 A18 / B10.18",
	"IS12 A11",
	"IE01.12 IS04.10 A16 A12 A20 / B10.12",
	"IE14",
	"IE03.12 IE02.12 A12 A16 A20 / IS05+EF IS05 B11.12",
	"IS08",
	"IS17 IE01.16 A12 A16",
]
const RINAS := [
	"",
	"IC30",
	"IC19",
	"A2 IC08.3 IC04",
	"IS02.5 IC14 A3 / B4.3",
	"IC20",
	"IE10+TG.7 A6 A3",
	"A2 IS04.6",
	"IC23.7 A3",
	"IC23.3 A2",
	"IS15.2 IC20 IC09",
	"IC28 IC08.8 IS06.2 A9 A2 A5",
	"S10.2 IS12 A8",
	"IS17 IC25 A9 A14 / B11.9",
	"IS11.1 IC21 IC04 A8",
	"A9 A14 IS01.16 IC09 A17 IC20 S18.15 IS06.18 / B15.14 B16.9 B10.17",
	"IE11 IC19 A8 A15 / B18.15",
	"A9 / B19.9",
	"IS15.9 A8 A10 A15",
]
# Eila used the list with two Toads. That particular book is part of the save.
const HUNT := "IC06 IC06 IC01 IC30 IC08 IC08 IC05 IC05 IC11 IC11 IC25 IC09 IS02 IS06 IS04 IE06"
const EILA := [
	"",
	"IC06 IC01",
	"IC11",
	"IC30 IC09 A3 / B4.3",
	"IC28 IS10.4 A4 / B2.4",
	"IS04.7 A5 A6",
	"IC04 IS17 IE07.4 A4",
	"IC08.8 IC08.8 IS06.9 A5 A6 A9",
	"IE03.4 IE19.4 A4",
	"IC25 A5 A6 A9 A10 A11",
	"IC26 A4",
	"IC11.5 A5 A11",
]
const KIR := [
	"",
	"IL03",
	"IC10",
	"IS16 IC24",
	"A3 IC04",
	"IS09.2 IC02 A4",
	"IC18 A3 / B2.3",
	"IL12.4 IL03 A4 A6 IS20",
	"A7 A5 A3 IS16 IC24 IS11.1 IS18.3 / B8.7",
	"IL12.4 IC11.4 A4 A6",
	"A9 A7 A5 A3 IC09 IE16.5",
	"IC13.11 IL06.5 A4 A10 A6",
	"IS03+EF A5",
	"IS16 IC21 IL09.1",
	"A5 IS16 IC03.13 IC02",
	"IC24 IS09.16",
	"A14 A5 A15 IC06 IS14.0 IS03+EF",
	"IS16 IC29.14 IL09.3",
	"IC04 IS14.0 IC24",
	"IC13.19 IC24 A18 / B20.18",
	"IC10 IE14",
	"A21",
]

# Eila with Utundry. The order of the four Cyclops blockers matters.
const LAST_LINE := [
	"IC06",
	"IC30",
	"IS10.2 IE07.2 A2",
	"IC09 IE06.4 A4 A3",
	"IS04.3 A2",
	"IC06 IS06.5 A5",
	"IC14 IC04 A2",
	"IC18",
	"IC21 A2 / B5.2 B8.2",
	"IC11.8 IC08.6 IS02.7 A8 / B6.8 B9.8",
	"IC26 A9",
	"IC25 IC01",
	"IE03.12 IE06.12 A7 A9 A12 / B14.9 B10.7",
	"IC05 IC11.13",
	"A9 A12 / B11.9 B10.12 B16.12 B13.12 B15.12",
	"IC05 IE06.15 A15 A17",
	"IC11.9 IE19.9 A9",
]

const CROSSBOW := [
	"",
	"IC08",
	"IC04",
	"IC20",
	"IC20",
	"S4.5 IS06.4 S4.5",
	"IS11.2 IC09 IC02 A3 / IE08.2 X2.3",
	"IC30 IC08.7 S4.6 A2",
	"IC23.8 IS01.2",
	"S4.10 IS04.10 A9",
	"IC21",
	"IC25",
	"IC25 A11 A13 / B9.11",
	"IC23.11 S4.11 IS06.4 A4 A12 A14",
	"IE10+TG.4 IC14 A11 A13 A15",
	"IC20 S16.13 IS01+EF.13",
	"IC19 A11 A15 / B12.15",
	"IC28 IS17 IC09 A4 A16 A18 A12 A14 A19 / IS05 B17.4",
	"IC19 A11 A17",
	"IS01+EF.20 A12 A14",
]

# Original E2 Vital preset in the left seat. The number after Channel
# is the life paid in the host's variable-power dialog.
const MANTIS := [
	"CHNL.9 MTPT",
	"IC11",
	"THIF.2 A2 / B3.2",
	"IC30 IE06.4 A4",
	"CHNL.6 MTSC OUE2 A2",
	"IC09 IC08.2",
	"THIF.5 A2 A5 / B8.2 B7.5",
	"IC05 IS06.9 A9 A4",
	"A2 A5",
	"IC06 A9 A4",
	"MTSC A2 A5 / B10.2",
	"IC05 IC06 A4 A9 / B11.9",
	"MTPT A2 A11 A5 / B13.2 B12.5",
	"IC11.4 A4",
	"MTPT A2 A11 A5 A14 / B15.14",
	"A4",
	"A2 A11 A5 A14 A16",
]

# In the E2 White Flower trial, Babur changed one Chisel for a dispel.
# The opposing Hermit still had two Big Shells and no Armadillo Mother.
const OLD_SHELL := "IC06 IC02 IC12 IC06 IC04 IC23 IC26 IE05 IE05 IE14 IE04 IS08 IS05 IS05 IS12 IS11"
const FLOWER := [
	"",
	"IC04",
	"IC28",
	"IC02",
	"IC17 A3 / B4.3",
	"IS11.2 IC06",
	"IE01.5 IC17 A5 A3 / B2.5",
	"IC26",
	"IE02.7 IS04.8 A5 A7 A3",
	"IC23.3 A8 / B5.8",
	"IE03.7 IC06 A7 / B6.7",
	"IS12 A8 A9",
	"IC16 IS17 IE06.11 IS18.7 A7 A11",
	"IE05.11 IC06 IS08 IS01.7 A8 A9 / B7.9",
	"IC21 IC09 A7 / B12.7",
	"IC12 IE05.7",
	"IC12",
	"IC06 IE04.8",
	"IC09",
	"IC12",
	"IC06 IS17 IE01.16",
	"IC23.7 A8 A17 / B11.17",
	"IS18.7 A7 A13 A16 A14 / IS05+EF B15.7 B19.13 B21.16",
	"IS08",
	"IC17 IC17 A7 A13 A18 A20 / IS05 B8.7 B19.7 B19.13",
	"IC06",
	"IC16",
	"IS12 A8 A21 A24 / B13.8 B11.21 B25.24",
	"A13",
]

var dest := ""
var d: ELAllodsDuel
var pending := {}
var saves := 0
var launcher := ""

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="): dest=arg.trim_prefix("--out=")
	if "--launchers" in OS.get_cmdline_user_args():
		var path:String=get_script().resource_path.get_base_dir().path_join("allods_position.cmd")
		launcher=FileAccess.get_file_as_string(path)
		if launcher.is_empty():
			printerr("Missing launcher template ",path)
			quit(2)
			return
		launcher=launcher.replace("\r\n","\n").replace("\n","\r\n")
	if dest.is_empty() or DirAccess.make_dir_recursive_absolute(dest)!=OK:
		printerr("Choose a position folder with --out=<absolute folder>")
		quit(2)
		return
	var paths: Variant=JSON.parse_string(FileAccess.get_file_as_string("user://profiles.json"))
	var extra:=OS.get_cmdline_user_args().has("--with-lia")
	var failed:=false
	for game in ["el1","el2"]:
		if paths is not Dictionary or not paths.has(game): continue
		var host:=ELProfile.new()
		var p:=ELAllodsProfile.new()
		if not host.mount(game,paths[game]) or not p.open(host,ELAllodsProfile.paths(host),extra and game=="el2"):
			printerr("Cannot open ",game," or Evil Islands ",p.error)
			failed=true
			continue
		if game=="el1":
			if not replay(p,["D01","D04"],62123,1,"Green",ROAD,12,{
				"16A":["harpy",16,32,9]
			}): failed=true
			if not replay(p,["D03","D07"],250483,1,"Green",BABUR,7,{
				"13D":["stand",28,27,0],"14A":["orders",15,27,8],"24A":["cyclops",7,4,11]
			}): failed=true
			if not replay(p,["D02","D06"],802576499,1,"Green",LAST_LINE,0,{
				"15D":["hold",5,28,2]
			},21): failed=true
		else:
			if not replay(p,["D08","D10"],655857,0,"Blue",RINAS,6,{
				"13A":["storm",10,24,8],"15A":["draw",6,19,9],"16D":["guard",6,14,0]
			}): failed=true
			if not replay(p,["D02","D06"],513039,1,"Green",EILA,13,{
				"6A":["pack",34,34,4],"12A":["shaman",13,4,7]
			}): failed=true
			if not replay(p,["D07","D09"],1651909974,0,"Green",SHELL,31,{
				"9A":["bones",31,34,6]
			}): failed=true
			if not replay(p,["D10","D08"],982202,1,"Blue",CROSSBOW,3,{
				"7D":["bow",31,34,1]
			}): failed=true
			if not replay(p,["D03","D07"],1456110493,0,"Green",FLOWER,1,{
				"23A":["flower",4,4,11],"28D":["siege",6,4,9]
			}): failed=true
			if not replay(p,["PNameG3","D02"],584911,0,"Green",MANTIS,45,{
				"1A":["channel",43,52,2],"15A":["mantis",15,40,11]
			}): failed=true
			if extra:
				if not p.lia:
					printerr("Lost in Astral is required to reproduce Kir's game.")
					failed=true
				elif not replay(p,["D12","D09"],17814,1,"Black",KIR,13,{
					"10A":["amulets",31,25,6],"14A":["rod",15,3,8]
				}): failed=true
	print(saves," playable positions")
	quit(1 if failed or saves==0 else 0)

func replay(p: ELAllodsProfile, picks: Array, seed_value: int, first: int, arena: String, commands: Array, left: int, marks: Dictionary, right: int = 0) -> bool:
	pending.clear()
	d=ELAllodsDuel.new()
	var players: Array
	if picks[0]=="PNameG3":
		var roster:=ELDuelPresets.shipped(p)
		var at:=roster.find_custom(func(row: Dictionary):return row.id==picks[0])
		if at<0: return failed_action("Missing E2 Mantis preset")
		players=[ELDuelPresets.choice(p,roster[at]),p.choice(picks[1],roster[at].level)]
	else:
		players=[p.choice(picks[0],8),p.choice(picks[1],8)]
	if picks[0]=="D02" and p.id=="el2": players[0].cards=Array(HUNT.split(" "))
	if picks[1]=="D07" and p.id=="el2": players[1].cards=Array(OLD_SHELL.split(" "))
	for seat in 2:
		var swap: Array={"D01":["IC10","IC18"],"D06":["IS17","IE19"],"D10":["IC10","IC25"]}.get(picks[seat],[])
		if swap.is_empty(): continue
		players[seat].cards=Array(players[seat].cards).duplicate()
		players[seat].cards[players[seat].cards.find(swap[0])]=swap[1]
	# These games were recorded with other runes than the books carry now.
	if picks==["D01","D04"]:
		players[1].formulas=["IS01+TG","IS01+TG","IS02+DU"]
	if picks[1]=="D07": players[1].formulas=["IS05+EF","IS05+EF"]
	for seat in 2:
		if picks[seat]=="D08": players[seat].formulas=["IE10+TG","IS05+AR","IC20+TG"]
		if picks[seat]=="D10": players[seat].formulas=["IS06+TG","IS01+EF","IC20+TG"]
	for player: Dictionary in players:
		if player.has("book"): player.formulas=ELAllodsProfile.fitting(player.formulas,player.cards)
	var setup:={"players":players,"card_ids":true,"first_side":first,"arena":arena+".001",
		"allods_picks":picks,"allods_lia":picks[0]=="D12","allods_balanced":false,
		"local_two":false,"allods_research":false}
	if not d.start(p,seed_value,setup): return failed_action(d.error)
	for index in commands.size():
		if d.turn_serial!=index+1 or d.phase!=ELDuel.Phase.ATTACK: return failed_action("wrong turn")
		# The Wisp's arrow came without a rune, and this position is about one.
		if commands[index].begins_with("IS01+EF.5"):
			d.heroes[0].hand_slots[0]=ELSpellCharges.loose_page("IS01+EF")
			d.random_index(2)
		var parts: PackedStringArray=commands[index].split("/")
		if not phase(parts[0],marks): return false
		if d.phase==ELDuel.Phase.DEFENCE:
			if not phase(parts[1] if parts.size()>1 else "",marks): return false
		elif parts.size()>1: return failed_action("missing defence")
	if d.winner!=int(left==0) or d.heroes[0].health!=left or d.heroes[1].health!=right or pending.size()!=marks.size():
		return failed_action("unexpected outcome or checkpoint count")
	for key in pending:
		var path:=dest.path_join(p.id+"-"+key+".json")
		if not ELSafeFile.write_text(path,pending[key]): return failed_action("cannot write "+path)
		if not launcher.is_empty() and not ELSafeFile.write_text(path.get_basename()+".cmd",launcher):
			return failed_action("cannot write position launcher")
		saves+=1
	print(p.id," ",picks," · ",commands.size()," turns, ",pending.keys()," · ",left,"–",right)
	return true

func phase(commands: String, marks: Dictionary) -> bool:
	var tag:=str(d.turn_serial)+("A" if d.phase==ELDuel.Phase.ATTACK else "D")
	if marks.has(tag):
		var point: Array=marks[tag]
		if d.active_side()!=0 or point.slice(1)!=[d.heroes[0].health,d.heroes[1].health,d.heroes[0].mana]:
			return failed_action("wrong position at "+tag+" "+str([d.heroes[0].health,d.heroes[1].health,d.heroes[0].mana]))
		var raw:=JSON.stringify({"format":"etherlords-duel","version":1,"state":d.snapshot(),"session":{}}, "",true,true)
		var restored:=ELAllodsDuel.new()
		if not restored.restore(d.profile,JSON.parse_string(raw)): return failed_action(restored.error)
		pending[point[0]]=raw
		# Continue from the actual decoded save, including its RNG state.
		d=restored
	for cmd in commands.split(" ",false):
		if not act(cmd): return failed_action(cmd+" "+d.error)
	if d.phase!=ELDuel.Phase.FINISHED and not d.end_phase(): return failed_action(d.error)
	return true

func act(cmd: String) -> bool:
	var parts:=cmd.split(".")
	var who:=int(parts[0].substr(1))
	var target:=int(parts[1]) if parts.size()>1 else -1
	match cmd[0]:
		"A": return d.toggle_attack(who)
		"B": return d.assign_block(who,target)
		"S": return d.use_ability(who,"island_bolt",target)
		"X": return d.use_ability(who,"island_bow",target)
	var code:=parts[0]
	var hand: Array=d.heroes[d.active_side()].hand
	var i:=hand.find(ELAllodsProfile.base(code))
	if i<0: return false
	if code=="IS19" and parts.size()==3: return d.cast(i,target,int(parts[2]))
	if code=="IS11": return d.cast(i,-1,target)
	if code=="CHNL": return d.cast(i,-1,-1,target)
	if code in ["IS14","IL09"]: return d.cast(i,d.active_side(),target)
	return d.cast(i,target,-1,ELAllodsDuel.RUNE_STEP*ELAllodsRunes.number(ELAllodsRunes.set_of(code)))

func failed_action(problem: String) -> bool:
	printerr("Turn ",d.turn_serial," ",problem," ",d.heroes[d.active_side()].hand if not d.heroes.is_empty() else [])
	return false
