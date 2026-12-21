extends RefCounted
## Technical t.170. Keys match table rows. Only 0.5 has automatic detection.
const ROWS := {
	"0.1":"missing uniform identification","0.2":"replacement jacket identification","0.3":"initial absence","0.4":"successive calls","0.5":"non-combativity",
	"1.1":"unauthorized departure","1.2":"avoidance by contact","1.3":"turning back","1.4":"target substitution","1.5":"electrical handling","1.6":"lateral evasion (see 2.7)","1.7":"unjustified interruption","1.8":"kit nonconformity","1.9":"straightening on strip","1.10":"point dragging","1.11":"early start","1.13":"disobedience","1.14":"hair","1.15":"mask or dressing","1.16":"disorderly action","1.17":"improper appeal","1.18":"unauthorized entry",
	"2.1":"off-hand use","2.2":"unjustified medical break","2.3":"missing inspection","2.4":"intentional drop","2.5":"deliberate false hit","2.6":"dangerous action","2.7":"intentional lateral escape",
	"3.1":"on-strip disruption","3.2":"dishonesty","3.3":"publicity","3.4":"off-strip disruption","3.5":"unsafe warm-up",
	"4.1":"communications","4.2":"inspection fraud","4.3":"tampering","4.4":"refusal to fence","4.5":"misconduct","4.6":"refusal of salute","4.7":"collusion","4.8":"violence","4.9":"doping"}
const ANNUL := ["1.2","1.3","1.4","1.5","1.6","1.16","2.1","2.3","2.5","2.6","2.7","3.2"]
var warned := [false,false]
var third := [false,false]
var calls := [0,0]
func card(side: int,row: String) -> String:
	if not ROWS.has(row) or row=="0.5": return ""
	if row=="1.6": row = "2.7"
	var group := int(row.left(1))
	if group==0:
		if row!="0.4": return "Elimination"
		calls[side] += 1
		if calls[side]>=3: return "Elimination"
		return "Yellow" if calls[side]==1 else "Red"
	if group==4 or (group==3 and third[side]): return "Black"
	var yellow: bool = (group==1 and not warned[side]) or row in ["3.4","3.5"]
	if group==3: third[side] = true
	warned[side] = true
	return "Yellow" if yellow else "Red"
