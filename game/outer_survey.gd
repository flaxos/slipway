extends RefCounted
## One manifest in the pilot's custody and one timed shore-crew assignment.
const Region = preload("res://game/region.gd")

enum Job { NONE, FINALE, SURVEY, SALVAGE }
enum Crew { NONE, IONA, PLOVER }
enum Stage { IDLE, OUTBOUND, RETURN }

const FINALE_PAY := 180
const SURVEY_PAY := 90
const SALVAGE_PAY := 75
const LEE_TIME := 32.0
const OPEN_TIME := 19.0

var job := Job.NONE
var crew := Crew.NONE
var stage := Stage.IDLE
var ready_at := 0.0
var home_watch := Crew.NONE

func active() -> bool:
	return stage != Stage.IDLE

func finished() -> bool:
	return home_watch != Crew.NONE

func assign(which: int, watch: int, clock: float) -> bool:
	if active() or watch not in [Crew.IONA, Crew.PLOVER]:
		return false
	if which not in ([Job.SURVEY, Job.SALVAGE] if finished() else [Job.FINALE]):
		return false
	job = which
	crew = watch
	stage = Stage.OUTBOUND
	ready_at = clock + (LEE_TIME if watch == Crew.IONA else OPEN_TIME)
	return true

func crew_ready(clock: float) -> bool:
	return active() and clock >= ready_at

func mass() -> float:
	if stage == Stage.OUTBOUND:
		return 0.0 if job == Job.SALVAGE else 115.0
	if stage == Stage.RETURN:
		return 140.0 if job == Job.SALVAGE else 68.0
	return 0.0

func handoff(clock: float) -> bool:
	if stage != Stage.OUTBOUND or not crew_ready(clock):
		return false
	stage = Stage.RETURN
	return true

func settle() -> int:
	if stage != Stage.RETURN:
		return 0
	var fare := SURVEY_PAY
	match job:
		Job.FINALE:
			home_watch = crew
			fare = FINALE_PAY
		Job.SALVAGE:
			fare = SALVAGE_PAY
	stage = Stage.IDLE
	job = Job.NONE
	crew = Crew.NONE
	ready_at = 0.0
	return fare

func destination() -> Vector3:
	return Region.RAFT_FLOAT if job == Job.SALVAGE else Region.RAFT_DESK

func waypoint(pos: Vector3, home: Vector3) -> Vector3:
	if stage == Stage.RETURN:
		if pos.x < -1080.0:
			return Region.RAFT_ENTRY
		if pos.x < -795.0:
			return Region.RAFT_LEE
		if pos.x < -490.0:
			return Region.OUTER_GATE
		if pos.x < 30.0:
			return Region.OUTER_HOME_MARK
		return home
	if pos.x > -320.0:
		return Region.OUTER_GATE
	if pos.x > -705.0:
		return Region.RAFT_LEE if crew == Crew.IONA else Region.RAFT_REACH
	if pos.x > -990.0:
		return Region.RAFT_ENTRY
	return destination()

func record() -> Dictionary:
	return {"job": job, "crew": crew, "stage": stage, "ready_at": ready_at, "home_watch": home_watch}

func restore(data: Dictionary, unlocked: bool, clock: float) -> bool:
	if data.is_empty():
		return true
	for key in ["job", "crew", "stage", "ready_at", "home_watch"]:
		var value: Variant = data.get(key)
		if not (typeof(value) in [TYPE_INT, TYPE_FLOAT]) or not is_finite(float(value)):
			return false
	for key in ["job", "crew", "stage", "home_watch"]:
		if data[key] != int(data[key]):
			return false
	var next_job := int(data["job"])
	var next_crew := int(data["crew"])
	var next_stage := int(data["stage"])
	var next_watch := int(data["home_watch"])
	if next_job < Job.NONE or next_job > Job.SALVAGE or next_crew < Crew.NONE or next_crew > Crew.PLOVER \
		or next_stage < Stage.IDLE or next_stage > Stage.RETURN or next_watch < Crew.NONE or next_watch > Crew.PLOVER:
		return false
	var idle := next_stage == Stage.IDLE
	var completed := next_watch != Crew.NONE
	if idle != (next_job == Job.NONE) or idle != (next_crew == Crew.NONE):
		return false
	if (not idle or completed) and not unlocked:
		return false
	if not idle and completed == (next_job == Job.FINALE):
		return false
	var due: float = data["ready_at"]
	if due < 0.0 or due > clock + LEE_TIME + 0.01 or (idle and due != 0.0) \
		or (data["stage"] == Stage.RETURN and due > clock):
		return false
	job = next_job
	crew = next_crew
	stage = next_stage
	ready_at = due
	home_watch = next_watch
	return true
