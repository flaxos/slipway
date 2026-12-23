extends RefCounted
## Shared local cargo ledger, survey clock and pilot progression.
const Workshop = preload("res://game/workshop.gd")
var workshop := Workshop.new()
const FleetDispatch = preload("res://game/fleet_dispatch.gd")
var fleet := FleetDispatch.new()
const BlinkBreach = preload("res://game/blink_breach.gd")
var breach := BlinkBreach.new()
const Orlov = preload("res://game/orlov_chapter.gd")
var orlov := Orlov.new()
const ClipperFleet = preload("res://game/clipper_fleet.gd")
var clipper := ClipperFleet.new()
const Regatta = preload("res://game/regatta.gd")
var regatta := Regatta.new()
const OutpostCharter = preload("res://game/outpost_charter.gd")
var outpost := OutpostCharter.new()
const CrownBases = preload("res://game/crown_bases.gd")
var bases := CrownBases.new()
const Rigging = preload("res://game/rigging.gd")
var rigging := Rigging.new()
const Leviathan = preload("res://game/leviathan_carrier.gd")
var leviathan := Leviathan.new()
const CombatHarpoon = preload("res://game/combat_harpoon.gd")
var combat := CombatHarpoon.new()
const WorldEconomy = preload("res://game/world_economy.gd")
var economy := WorldEconomy.new()
const SkyFortress = preload("res://game/sky_fortress.gd")
var fortress := SkyFortress.new()
const Lifelines = preload("res://game/lifelines.gd")
var lifelines := Lifelines.new()
const SalvageHoist = preload("res://game/salvage_hoist.gd")
var salvage_hoist := SalvageHoist.new()
const TowGlider = preload("res://game/tow_glider.gd")
var tow_glider := TowGlider.new()
const LivingHarbour = preload("res://game/living_harbour.gd")
var living_harbour := LivingHarbour.new()
const SmugglerRun = preload("res://game/smuggler_run.gd")
var smuggler_run := SmugglerRun.new()
const Escort = preload("res://game/kettle_escort.gd")
var escort = Escort.new()
const Survey = preload("res://game/outer_survey.gd")
var survey := Survey.new()
const NightShift = preload("res://game/kiln_chapter.gd")
var night_shift := NightShift.new()
const Kiln = preload("res://game/kiln_recovery.gd")
var kiln := Kiln.new()
const Passage = preload("res://game/crown_passage.gd")
var passage = Passage.new()
const Service = preload("res://game/grotto_service.gd")
var service = Service.new()
const Charter = preload("res://game/charter.gd")
const Region = preload("res://game/region.gd")
const Lanterns = preload("res://game/lanterns.gd")
const SkyClock = preload("res://game/sky_clock.gd")
var charter = Charter.new()
var lanterns = Lanterns.new()

const HOME := Vector3(0, 0.9, 10)
const CROWN := Vector3(0, 33, -575)
const GROTTO := Vector3(106, 0.9, -343)
const BLINK := Lanterns.SITE
const SLIP := GROTTO + Vector3(-9, 0, 5)
const PERIOD := 135.0
const OPEN := 18.0
const CLOSE := 88.0
const SAVE := "user://first-light-career.json"

enum Packet { AVAILABLE, OUTBOUND, REPLY, COMPLETE }
const PACKET_PAY := 110
var packet := Packet.AVAILABLE

enum Leg { LOAD, CROWN_RUN, GROTTO_RUN, BLINK_RUN, RETURN_RELIC, COMPLETE, LANTERNS_OFFER }
var leg: int = Leg.LOAD
var clock := 0.0
var scrip := 0
var lift_working := false
var missed_windows := 0
var last_missed := -1
var routes_flown := 0
var dispatch_remaining := 0.0
var dispatch_sent := false
var dispatch_paid := false
var visitor_started := -1.0
var recovery_mooring := ""
const VISITOR_TRAVEL := 26.0

func balance() -> int:
	return scrip + charter.total_paid + workshop.bonus_claimed + fleet.total_earned + breach.total_earned + orlov.total_earned + clipper.total_earned + regatta.total_earned + outpost.total_earned + bases.total_earned + rigging.total_earned + leviathan.total_earned + combat.total_earned + economy.total_earned + fortress.total_earned + lifelines.total_earned + salvage_hoist.total_earned + tow_glider.total_earned + living_harbour.total_earned + smuggler_run.total_earned - workshop.spent - fleet.spent_base - clipper.spent_fleet - regatta.spent_regatta - outpost.spent_outpost - bases.spent_bases - rigging.spent_rigging - combat.spent_combat - economy.spent_trade - fortress.spent_fortress - lifelines.spent_spools

func advance_dispatch() -> Dictionary:
	return fleet.advance(clock)

func cargo_mass() -> float:
	if leg == Leg.COMPLETE:
		if clipper.heavy_active():
			return clipper.cargo_mass()
		if breach.custody == BlinkBreach.Custody.ABOARD:
			return breach.mass()
		if orlov.plane_active():
			return orlov.cargo_mass()
		if outpost.cargo_mass() > 0.0:
			return outpost.cargo_mass()
		if bases.express_active():
			return bases.cargo_mass()
		if night_shift.active():
			return night_shift.mass()
		if survey.active():
			return survey.mass()
		if service.rescue == Service.Rescue.ABOARD:
			return Service.PASSENGER_MASS
		match packet:
			Packet.OUTBOUND: return 105.0 + living_harbour.cargo_mass() + smuggler_run.cargo_mass()
			Packet.REPLY: return 45.0 + living_harbour.cargo_mass() + smuggler_run.cargo_mass()
		return charter.mass() + economy.cargo_mass() + lifelines.spool_mass() + living_harbour.cargo_mass() + smuggler_run.cargo_mass()
	match leg:
		Leg.CROWN_RUN: return 480.0 + living_harbour.cargo_mass() + smuggler_run.cargo_mass()
		Leg.GROTTO_RUN: return 190.0 + living_harbour.cargo_mass() + smuggler_run.cargo_mass()
		Leg.RETURN_RELIC: return Lanterns.MASS + living_harbour.cargo_mass() + smuggler_run.cargo_mass()
	return living_harbour.cargo_mass() + smuggler_run.cargo_mass()

func horizontal_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

func window_open() -> bool:
	return clock >= lanterns.opening and fposmod(clock - lanterns.opening, PERIOD) < CLOSE - OPEN

func window_seconds() -> float:
	if clock < lanterns.opening:
		return lanterns.opening - clock
	var phase := fposmod(clock - lanterns.opening, PERIOD)
	return CLOSE - OPEN - phase if window_open() else PERIOD - phase

func tick(dt: float) -> bool:
	clock += dt
	var ferry_arrived: bool = service.advance_transfer(clock)
	if leg == Leg.BLINK_RUN and lanterns.custody == Lanterns.Custody.SHOAL:
		var cycle := int(floor((clock - lanterns.opening - (CLOSE - OPEN)) / PERIOD))
		if cycle > last_missed:
			last_missed = cycle
			missed_windows += 1
	if dispatch_sent and not dispatch_paid:
		dispatch_remaining = maxf(0.0, dispatch_remaining - dt)
		if dispatch_remaining <= 0.0:
			dispatch_paid = true
			scrip += 45
	return ferry_arrived

func target() -> Vector3:
	match leg:
		Leg.LOAD: return HOME
		Leg.CROWN_RUN: return CROWN
		Leg.GROTTO_RUN, Leg.RETURN_RELIC, Leg.COMPLETE, Leg.LANTERNS_OFFER: return GROTTO
		Leg.BLINK_RUN:
			return GROTTO if lanterns.custody == Lanterns.Custody.TOWED else lanterns.pod
	return HOME

func place() -> String:
	match leg:
		Leg.LOAD: return "Barnacle Jack’s"
		Leg.CROWN_RUN: return "Crown Relay"
		Leg.GROTTO_RUN, Leg.RETURN_RELIC, Leg.COMPLETE, Leg.LANTERNS_OFFER: return "Wren’s Grotto"
		Leg.BLINK_RUN:
			return "Wren’s Grotto" if lanterns.custody == Lanterns.Custody.TOWED else "Boiling Kettle"
	return ""

func afloat_at(pos: Vector3, speed: float, wet: bool, site: Vector3) -> bool:
	return wet and speed <= 12.0 and horizontal_distance(pos, site) <= 43.0

func can_act(pos: Vector3, speed: float, wet: bool) -> bool:
	if leg == Leg.CROWN_RUN:
		return not wet and horizontal_distance(pos, CROWN) <= 85.0 and absf(pos.y - CROWN.y) <= 25.0 and speed <= 58.0
	if leg == Leg.BLINK_RUN:
		if lanterns.custody == Lanterns.Custody.TOWED:
			return tow_at_grotto(pos, speed, wet) or not lanterns.reeling
		return lanterns.can_hook(pos, speed, wet, window_open())
	if leg == Leg.COMPLETE and dispatch_sent:
		return false
	return afloat_at(pos, speed, wet, target())

func tow_at_grotto(pos: Vector3, speed: float, wet: bool) -> bool:
	return afloat_at(pos, speed, wet, GROTTO) and horizontal_distance(lanterns.pod, GROTTO) <= 43.0

func can_wait(pos: Vector3, speed: float, wet: bool) -> bool:
	return leg == Leg.BLINK_RUN and lanterns.custody == Lanterns.Custody.SHOAL 		and not window_open() and afloat_at(pos, speed, wet, GROTTO) and speed <= 2.0

func mast_powered() -> bool:
	return lanterns.custody == Lanterns.Custody.DELIVERED

func visitor_progress() -> float:
	return clampf((clock - visitor_started) / VISITOR_TRAVEL, 0.0, 1.0) if visitor_started >= 0.0 else 1.0

func stow_pod(pos: Vector3, speed: float, wet: bool) -> bool:
	if not lanterns.can_stow(pos, speed, wet):
		return false
	lanterns.release()
	lanterns.custody = Lanterns.Custody.ABOARD
	leg = Leg.RETURN_RELIC
	return true

func settle_pod() -> String:
	visitor_started = clock
	lanterns.release()
	lanterns.custody = Lanterns.Custody.DELIVERED
	scrip += 135
	routes_flown += 1
	leg = Leg.COMPLETE
	return "Archive delivered. +135 scrip. Wren’s mast is lit and the slipway is staffed."

func offer(pos := Vector3.ZERO, speed := 0.0, wet := false) -> String:
	match leg:
		Leg.LOAD: return "F  Load 480 kg of supplies"
		Leg.CROWN_RUN: return "F  Lower the supply crate"
		Leg.GROTTO_RUN: return "F  Fit the new lift regulator"
		Leg.LANTERNS_OFFER: return "F  Accept Lanterns in the Kettle"
		Leg.BLINK_RUN:
			if lanterns.custody == Lanterns.Custody.TOWED:
				return "F  Unload the archive pod" if tow_at_grotto(pos, speed, wet) else "F  Reel in the line"
			return "F  Grapple the archive pod"
		Leg.RETURN_RELIC: return "F  Unload the archive pod"
		Leg.COMPLETE: return "F  Dispatch the Grotto courier"
	return ""

func instruction() -> String:
	match leg:
		Leg.LOAD: return "Jack’s got a crate for the Crown. Load it when you’re ready."
		Leg.CROWN_RUN: return "Fly past the Crown Relay at 8–58 m to lower the crate."
		Leg.GROTTO_RUN: return "The relay sent down a spare regulator. Set down at Wren’s Grotto."
		Leg.LANTERNS_OFFER:
			return "Wren: That archive relay could light our mast."
		Leg.BLINK_RUN:
			match lanterns.custody:
				Lanterns.Custody.TOWED:
					var state := "Loaded" if lanterns.tension > 0.12 else "Attached"
					return "%s · %.1f m of line · E stow when reeled and slow · G release" % [state, lanterns.line]
				Lanterns.Custody.FLOATING:
					return "Loose line. The dropped pod is still afloat. Slow down and hook it again."
			if window_open():
				return "Kettle exposed for %ds. Set down and approach the amber buoy." % ceili(window_seconds())
			return "Next exposure in %ds. Missed it? The pod returns on the next tide." % ceili(window_seconds())
		Leg.RETURN_RELIC: return "Archive pod aboard. Head back to Wren’s Grotto."
		Leg.COMPLETE:
			if dispatch_paid: return "The courier’s back. Your lift is working. Take the long way home."
			if dispatch_sent: return "Courier is carrying one sealed lot. Back in %ds." % ceili(dispatch_remaining)
			return "The lift is working. Try a coast-to-Crown courier dispatch at the Grotto."
	return ""

func act(pos: Vector3, speed: float, wet: bool) -> String:
	if not can_act(pos, speed, wet):
		return ""
	match leg:
		Leg.LOAD:
			leg = Leg.CROWN_RUN
			return "Supplies aboard. A full hold takes longer to lift."
		Leg.CROWN_RUN:
			leg = Leg.GROTTO_RUN
			scrip += 90
			routes_flown += 1
			return "Supplies delivered. +90 scrip. Regulator aboard."
		Leg.GROTTO_RUN:
			leg = Leg.LANTERNS_OFFER
			lift_working = true
			return "The lift is running. Wren has a job for the mast."
		Leg.LANTERNS_OFFER:
			leg = Leg.BLINK_RUN
			var dusk := (18.0 - SkyClock.DAWN_HOUR) * SkyClock.DAY_SECONDS / 24.0
			lanterns.opening = clock + fposmod(dusk - clock, SkyClock.DAY_SECONDS)
			return "Lanterns accepted. Follow the amber buoy."
		Leg.BLINK_RUN:
			if lanterns.custody == Lanterns.Custody.TOWED:
				if tow_at_grotto(pos, speed, wet):
					return settle_pod()
				lanterns.reeling = true
				return "Winch running. Slow down to stow, or tow the pod home."
			lanterns.hook(pos)
			return "Hook attached. Tow it home, or press F again to reel it in."
		Leg.RETURN_RELIC:
			return settle_pod()
		Leg.COMPLETE:
			dispatch_sent = true
			dispatch_remaining = 32.0
			return "Courier dispatched. Your lift handles the Crown leg."
	return ""

func carrying_packet() -> bool:
	return packet == Packet.OUTBOUND or packet == Packet.REPLY

func packet_offer(pos: Vector3, speed: float, wet: bool) -> String:
	if night_shift.active() or leg != Leg.COMPLETE or charter.accepted != Charter.NONE or service.underway() or escort.underway() or survey.active() or kiln.active():
		return ""
	match packet:
		Packet.AVAILABLE:
			if afloat_at(pos, speed, wet, Charter.HARBOR):
				return "V  Take the Bellwater packet"
		Packet.OUTBOUND:
			if afloat_at(pos, speed, wet, Region.BELLWATER):
				return "V  Hand over the packet and collect the reply"
		Packet.REPLY:
			if afloat_at(pos, speed, wet, Charter.HARBOR):
				return "V  Deliver the reply to Lampwick"
	return ""

func handle_packet(pos: Vector3, speed: float, wet: bool) -> String:
	if packet_offer(pos, speed, wet).is_empty():
		return ""
	match packet:
		Packet.AVAILABLE:
			packet = Packet.OUTBOUND
			return "Packet aboard. Fly north through the Bellwater lights."
		Packet.OUTBOUND:
			packet = Packet.REPLY
			return "Packet delivered. Bring the quaymaster’s reply back to Lampwick."
		Packet.REPLY:
			packet = Packet.COMPLETE
			scrip += PACKET_PAY
			routes_flown += 1
			return "Reply logged at Lampwick. +%d scrip." % PACKET_PAY
	return ""

func can_accept_rescue() -> bool:
	return not night_shift.active() and leg == Leg.COMPLETE and service.rescue == Service.Rescue.AVAILABLE \
		and charter.accepted == Charter.NONE and not carrying_packet() and not survey.active() and not kiln.active()

func take_charter(kind: int, pos: Vector3, speed: float, wet: bool) -> bool:
	if night_shift.active() or leg != Leg.COMPLETE or service.underway() or carrying_packet() or escort.underway() or survey.active() or kiln.active():
		return false
	if kind == Charter.PUMPS and service.active == Service.MOTH:
		return false
	return charter.load(kind, pos, speed, wet, clock)

func attend_rescue(pos: Vector3, speed: float, wet: bool) -> String:
	if service.can_pick_up(pos, speed, wet, clock):
		service.rescue = Service.Rescue.ABOARD
		return "Iona is aboard. Follow Wren’s mast back to the sheltered slip."
	if service.can_return(pos, speed, wet):
		service.bring_home()
		scrip += Service.PAY
		routes_flown += 1
		return "Iona is home. +85 scrip. The sheltered slip is staffed and Moth is in the cliff hangar."
	return ""

func can_take_escort() -> bool:
	return not night_shift.active() and leg == Leg.COMPLETE and passage.delivered_to_wren and passage.berth == Passage.WREN \
		and charter.accepted == Charter.NONE and not carrying_packet() and not service.underway() and not survey.active() and not kiln.active() and escort.can_accept(survey.finished())

func can_assign_survey() -> bool:
	return not night_shift.active() and leg == Leg.COMPLETE and passage.delivered_to_wren and escort.stores_open \
		and charter.accepted == Charter.NONE and not carrying_packet() and not service.underway() \
		and not escort.underway() and not survey.active() and not kiln.active()

func can_start_kiln() -> bool:
	return survey.finished() and not kiln.accepted and charter.accepted == Charter.NONE \
		and not carrying_packet() and not service.underway() and not survey.active() and not escort.underway()

func current_tether():
	if night_shift.recovering():
		return night_shift.tow
	return kiln.tow if kiln.active() else lanterns

func can_take_night_shift() -> bool:
	return survey.finished() and kiln.working(clock) and not night_shift.active() \
		and charter.accepted == Charter.NONE and not carrying_packet() and not service.underway() \
		and not survey.active() and not escort.underway()

func handle_night_shift(pos: Vector3, speed: float, wet: bool, clear_line: bool) -> String:
	if not wet:
		return ""
	var at_quay := speed <= 6.0 and horizontal_distance(pos, Region.KILN_SLIP) <= 22.0
	match night_shift.stage:
		NightShift.Stage.PARTS, NightShift.Stage.FREIGHT:
			if at_quay:
				var first := night_shift.stage == NightShift.Stage.PARTS
				if first and night_shift.ridge_kit:
					night_shift.stage = NightShift.Stage.COMPLETE
					night_shift.ridge_kit = false
					night_shift.tow.custody = Lanterns.Custody.DELIVERED
					night_shift.call_ferry(clock)
					scrip += 125
					routes_flown += 1
					return "Ada: Express relay’s in and the winch is taking up! Calling Cinder Bell into the lit walkway now. +125 scrip."
				night_shift.stage = NightShift.Stage.RECOVERY_OFFER if first else NightShift.Stage.COMPLETE
				scrip += 105
				return "Ada: Parts ashore — boiler’s warming up. Ask Mara about the condenser so Cinder Bell can come in. +105 scrip." if first else "Ada: Freight received. +105 scrip."
		NightShift.Stage.RECOVERY, NightShift.Stage.REPEAT_RECOVERY:
			var tow := night_shift.tow
			if tow.custody == Lanterns.Custody.TOWED:
				if at_quay and horizontal_distance(tow.pod, Region.KILN_SLIP) <= 22.0:
					tow.release()
					tow.custody = Lanterns.Custody.DELIVERED
					if night_shift.stage == NightShift.Stage.REPEAT_RECOVERY:
						night_shift.stage = NightShift.Stage.COMPLETE
						scrip += 85
						routes_flown += 1
						return "Mara: Workshop cradle secured. +85 scrip."
					night_shift.stage = NightShift.Stage.FOLIO
					night_shift.call_ferry(clock)
					var pay := 130 if night_shift.exposed else 85
					scrip += pay
					return "Mara: Condenser’s on the hoist and the walkway lights are up — Cinder Bell is steaming in! +%d scrip. Take the folio to Iona." % pay
				tow.reeling = true
				return "Reeling. Bring both boat and cradle inside the marked berth."
			if clear_line and tow.can_hook(pos, speed, wet, false):
				tow.hook(pos)
				return "Condenser attached. F reels and G releases."
		NightShift.Stage.FOLIO:
			if service.at_staff_slip(pos, speed, wet):
				night_shift.stage = NightShift.Stage.COMPLETE
				scrip += 60
				routes_flown += 1
				return "Iona: Night shift signed off. Ada’s cliff berth is open. +60 scrip."
		NightShift.Stage.GAUGE:
			if speed <= 6.0 and horizontal_distance(pos, Region.KILN_GAUGE) <= 22.0:
				night_shift.stage = NightShift.Stage.GAUGE_HOME
				return "Mara: Gauge fitted. Return the signed readings to Iona."
		NightShift.Stage.GAUGE_HOME:
			if service.at_staff_slip(pos, speed, wet):
				night_shift.stage = NightShift.Stage.COMPLETE
				scrip += 55
				routes_flown += 1
				return "Iona: Gauge readings logged. +55 scrip."
	return ""

func handle_kiln(pos: Vector3, speed: float, wet: bool, clear_line: bool) -> String:
	if not kiln.active():
		return ""
	if kiln.at_crane(pos, speed, wet):
		kiln.deliver(clock)
		scrip += Kiln.PAY
		routes_flown += 1
		return "Engine ashore. +%d scrip. Ada needs %d seconds to fit it." % [Kiln.PAY, Kiln.REBUILD_SECONDS]
	if kiln.tow.custody == Lanterns.Custody.TOWED:
		kiln.tow.reeling = true
		return "Winch running. Taxi with the engine to the lit slip."
	if kiln.tow.can_hook(pos, speed, wet, false):
		if not clear_line:
			return "The quay blocks your line. Approach from open water."
		kiln.tow.hook(pos)
		return "Engine on the line. F reels it in; G releases it."
	return ""

func survey_action(pos: Vector3, speed: float, wet: bool) -> String:
	if not wet or speed > 8.0:
		return ""
	if survey.stage == Survey.Stage.OUTBOUND and horizontal_distance(pos, survey.destination()) <= 18.0:
		if not survey.crew_ready(clock):
			return "Crew still preparing · %ds" % ceili(survey.ready_at - clock)
		return "Z  Recover the floating gauge" if survey.job == Survey.Job.SALVAGE else "Z  Exchange the survey folio"
	if survey.stage == Survey.Stage.RETURN and service.at_staff_slip(pos, speed, wet):
		return "Z  Log the return at Iona’s slip"
	return ""

func handle_survey(pos: Vector3, speed: float, wet: bool) -> String:
	if not survey_action(pos, speed, wet).begins_with("Z"):
		return ""
	if survey.handoff(clock):
		return "Gauge secured aboard. Head back to Iona." if survey.job == Survey.Job.SALVAGE \
			else "Far Lantern signed the folio. Bring their soundings home."
	var finale := survey.job == Survey.Job.FINALE
	var pay := survey.settle()
	scrip += pay
	routes_flown += 1
	if finale:
		return "Iona: Leave a lamp in the window. The outer chart is home. +%d scrip." % pay
	return "Outer work logged at Wren’s. +%d scrip." % pay

func escort_debrief() -> String:
	var won: bool = escort.stage == Escort.Stage.SAFE_RETURN
	var message: String = escort.debrief()
	if won and not message.is_empty():
		scrip += Escort.PAY
		routes_flown += 1
	return message

func record() -> Dictionary:
	return {
		"version": 2, "visitor_started": visitor_started, "recovery_mooring": recovery_mooring, "bellwater_packet": packet, "wrens_service": service.record(), "crown_passage": passage.record(), "last_light_escort": escort.record(), "outer_survey": survey.record(), "kiln_recovery": kiln.record(), "kiln_night_shift": night_shift.record(), "workshop": workshop.record(), "fleet_dispatch": fleet.record(), "blink_breach": breach.record(), "orlov": orlov.record(), "clipper_fleet": clipper.record(), "regatta": regatta.record(), "outpost_charter": outpost.record(), "crown_bases": bases.record(), "rigging": rigging.record(), "leviathan": leviathan.record(), "combat": combat.record(), "economy": economy.record(), "fortress": fortress.record(), "lifelines": lifelines.record(), "salvage_hoist": salvage_hoist.record(), "tow_glider": tow_glider.record(), "living_harbour": living_harbour.record(), "smuggler_run": smuggler_run.record(), "leg": leg, "clock": clock, "scrip": scrip,
		"lift": lift_working, "missed": missed_windows, "last_missed": last_missed,
		"routes_flown": routes_flown, "dispatch_remaining": dispatch_remaining,
		"dispatch_sent": dispatch_sent, "dispatch_paid": dispatch_paid, "charter": charter.record(), Lanterns.ID: lanterns.record(),
	}

func restore(data: Dictionary) -> bool:
	var version: Variant = data.get("version")
	if version != 1 and version != 2:
		return false
	for field in ["leg", "clock", "scrip", "missed", "last_missed", "routes_flown", "dispatch_remaining"]:
		if not (typeof(data.get(field)) in [TYPE_INT, TYPE_FLOAT]) or not is_finite(float(data[field])):
			return false
	for field in ["lift", "dispatch_sent", "dispatch_paid"]:
		if typeof(data.get(field)) != TYPE_BOOL:
			return false
	var next_leg := int(data["leg"])
	if next_leg < Leg.LOAD or next_leg > (Leg.COMPLETE if version == 1 else Leg.LANTERNS_OFFER) or data["clock"] < 0 or data["scrip"] < 0:
		return false
	if bool(data["lift"]) != (next_leg >= Leg.BLINK_RUN) or (data["dispatch_paid"] and not data["dispatch_sent"]) or (data["dispatch_sent"] and next_leg != Leg.COMPLETE):
		return false
	var salvage := Lanterns.new()
	if version == 1:
		if next_leg == Leg.RETURN_RELIC:
			salvage.custody = Lanterns.Custody.ABOARD
		elif next_leg == Leg.COMPLETE:
			salvage.custody = Lanterns.Custody.DELIVERED
	else:
		var payload: Variant = data.get(Lanterns.ID)
		if not payload is Dictionary or not salvage.restore(payload):
			return false
		match next_leg:
			Leg.COMPLETE:
				if salvage.custody != Lanterns.Custody.DELIVERED:
					return false
			Leg.RETURN_RELIC:
				if salvage.custody != Lanterns.Custody.ABOARD:
					return false
			Leg.BLINK_RUN:
				if salvage.custody > Lanterns.Custody.TOWED:
					return false
			_:
				if salvage.custody != Lanterns.Custody.SHOAL:
					return false
	var arrival: Variant = data.get("visitor_started", -1.0) if version == 2 else -1.0
	if not (typeof(arrival) in [TYPE_FLOAT, TYPE_INT]) or not is_finite(float(arrival)) \
		or (arrival != -1.0 and (next_leg != Leg.COMPLETE or arrival < 0 or arrival > data["clock"])):
		return false
	var mooring: Variant = data.get("recovery_mooring", "") if version == 2 else ""
	if not mooring in ["", Region.NEEDLEHAVEN_ID, Region.BELLWATER_ID, Region.RAFT_ID, Region.KILN_ID, Region.KILN_COVERED_ID, Region.ORLOV_ID, Region.WAYFARER_ID]:
		return false
	var optional_charter: Variant = data.get("charter", {})
	var saved_packet: Variant = data.get("bellwater_packet", Packet.AVAILABLE) if version == 2 else Packet.AVAILABLE
	if not (typeof(saved_packet) in [TYPE_INT, TYPE_FLOAT]) or not is_finite(float(saved_packet)):
		return false
	var next_packet := int(saved_packet)
	if next_packet != saved_packet or next_packet < Packet.AVAILABLE or next_packet > Packet.COMPLETE:
		return false
	if next_packet != Packet.AVAILABLE and next_leg != Leg.COMPLETE:
		return false
	var other_service := Service.new()
	var service_data: Variant = data.get("wrens_service", {}) if version == 2 else {}
	if not service_data is Dictionary or not other_service.restore(service_data, next_leg == Leg.COMPLETE, float(data["clock"])):
		return false
	if not optional_charter is Dictionary:
		return false
	var packet_active := next_packet in [Packet.OUTBOUND, Packet.REPLY]
	var charter_kind: Variant = optional_charter.get("plan", Charter.NONE)
	if (packet_active or other_service.underway()) and charter_kind != Charter.NONE:
		return false
	if (packet_active and other_service.underway()) or (other_service.active == Service.MOTH and charter_kind == Charter.PUMPS):
		return false
	var other_passage := Passage.new()
	var passage_data: Variant = data.get("crown_passage", {}) if version == 2 else {}
	if not passage_data is Dictionary or not other_passage.restore(passage_data, other_service, data["clock"]):
		return false
	var other_escort := Escort.new()
	var escort_data: Variant = data.get("last_light_escort", {}) if version == 2 else {}
	if not escort_data is Dictionary or not other_escort.restore(escort_data, other_passage.delivered_to_wren, float(data["clock"])):
		return false
	if other_escort.underway() and (charter_kind != Charter.NONE or packet_active or other_service.underway()):
		return false
	var next_survey := Survey.new()
	var survey_data: Variant = data.get("outer_survey", {}) if version == 2 else {}
	var survey_unlocked := next_leg == Leg.COMPLETE and other_passage.delivered_to_wren and other_escort.stores_open
	if not survey_data is Dictionary or not next_survey.restore(survey_data, survey_unlocked, float(data["clock"])):
		return false
	if next_survey.active() and (charter_kind != Charter.NONE or packet_active or other_service.underway() or other_escort.underway()):
		return false
	var next_kiln := Kiln.new()
	var kiln_data: Variant = data.get("kiln_recovery", {}) if version == 2 else {}
	if not kiln_data is Dictionary or not next_kiln.restore(kiln_data, next_survey.finished(), float(data["clock"])):
		return false
	if next_kiln.active() and (charter_kind != Charter.NONE or packet_active or other_service.underway() or other_escort.underway() or next_survey.active()):
		return false
	if (mooring == Region.KILN_ID or other_service.transferring() or other_service.parked_at_kiln()) \
		and not next_kiln.working(float(data["clock"])):
		return false
	var next_shift := NightShift.new()
	var shift_data: Variant = data.get("kiln_night_shift", {}) if version == 2 else {}
	if not shift_data is Dictionary or not next_shift.restore(shift_data, next_survey.finished() and next_kiln.working(float(data["clock"]))):
		return false
	if (mooring == Region.KILN_COVERED_ID or other_passage.berth == Passage.KILN) and not next_shift.commissioned():
		return false
	if next_shift.stage == NightShift.Stage.BULK and not other_passage.occupied():
		return false
	if next_shift.stage in [NightShift.Stage.GAUGE, NightShift.Stage.GAUGE_HOME] and other_service.active != Service.MOTH:
		return false
	if (next_shift.recovering() or next_shift.stage in [NightShift.Stage.FREIGHT, NightShift.Stage.FOLIO] \
		or (next_shift.stage == NightShift.Stage.PARTS and not next_shift.ridge_kit)) \
		and other_service.active != Service.ALBATROSS:
		return false
	if next_shift.stage == NightShift.Stage.PARTS and next_shift.ridge_kit and other_service.active != Service.MOTH:
		return false
	if next_shift.active() and (charter_kind != Charter.NONE or packet_active or other_service.underway() or other_escort.underway() or next_survey.active() or next_kiln.active()):
		return false
	other_service.advance_transfer(float(data["clock"]))
	if not charter.restore(optional_charter):
		return false
	var next_workshop := Workshop.new()
	var workshop_data: Variant = data.get("workshop", {}) if version == 2 else {}
	if not workshop_data is Dictionary or not next_workshop.restore(workshop_data):
		return false
	var next_fleet := FleetDispatch.new()
	var fleet_data: Variant = data.get("fleet_dispatch", {}) if version == 2 else {}
	if not fleet_data is Dictionary or not next_fleet.restore(fleet_data, other_service.staffed(), float(data["clock"])):
		return false
	if next_fleet.active() and (other_service.transferring() or next_fleet.craft_id != other_service.parked.get("id", "")):
		return false
	var next_breach := BlinkBreach.new()
	var breach_data: Variant = data.get("blink_breach", {}) if version == 2 else {}
	if not breach_data is Dictionary or not next_breach.restore(breach_data):
		return false
	var next_orlov := Orlov.new()
	var orlov_data: Variant = data.get("orlov", {}) if version == 2 else {}
	if not orlov_data is Dictionary or not next_orlov.restore(orlov_data, other_passage.occupied()):
		return false
	var next_clipper := ClipperFleet.new()
	var clipper_data: Variant = data.get("clipper_fleet", {}) if version == 2 else {}
	if not clipper_data is Dictionary or not next_clipper.restore(clipper_data, other_service.staffed(), float(data["clock"]), other_service.active, next_fleet.active(), next_fleet.craft_id):
		return false
	var next_regatta := Regatta.new()
	var regatta_data: Variant = data.get("regatta", {}) if version == 2 else {}
	if not regatta_data is Dictionary or not next_regatta.restore(regatta_data, next_clipper.sovereign_active):
		return false
	var next_outpost := OutpostCharter.new()
	var outpost_data: Variant = data.get("outpost_charter", {}) if version == 2 else {}
	if not outpost_data is Dictionary or not next_outpost.restore(outpost_data, other_service.staffed(), float(data["clock"])):
		return false
	if mooring == Region.WAYFARER_ID and not next_outpost.owned:
		return false
	var next_bases := CrownBases.new()
	var bases_data: Variant = data.get("crown_bases", {}) if version == 2 else {}
	if not bases_data is Dictionary or not next_bases.restore(bases_data, other_service.staffed()):
		return false
	var next_rigging := Rigging.new()
	var rig_data: Variant = data.get("rigging", {}) if version == 2 else {}
	if not rig_data is Dictionary or not next_rigging.restore(rig_data):
		return false
	var next_leviathan := Leviathan.new()
	var lev_data: Variant = data.get("leviathan", {}) if version == 2 else {}
	if not lev_data is Dictionary or not next_leviathan.restore(lev_data):
		return false
	var next_combat := CombatHarpoon.new()
	var com_data: Variant = data.get("combat", {}) if version == 2 else {}
	if not com_data is Dictionary or not next_combat.restore(com_data):
		return false
	var next_fortress := SkyFortress.new()
	var fort_data: Variant = data.get("fortress", {}) if version == 2 else {}
	if not fort_data is Dictionary or not next_fortress.restore(fort_data):
		return false
	var next_economy := WorldEconomy.new()
	var eco_data: Variant = data.get("economy", {}) if version == 2 else {}
	if not eco_data is Dictionary or not next_economy.restore(eco_data, next_fortress.carrier_crate_cap()):
		return false
	var next_lifelines := Lifelines.new()
	var life_data: Variant = data.get("lifelines", {}) if version == 2 else {}
	if not life_data is Dictionary or not next_lifelines.restore(life_data):
		return false
	var next_hoist := SalvageHoist.new()
	var hoist_data: Variant = data.get("salvage_hoist", {}) if version == 2 else {}
	if not hoist_data is Dictionary or not next_hoist.restore(hoist_data):
		return false
	var next_glider := TowGlider.new()
	var glider_data: Variant = data.get("tow_glider", {}) if version == 2 else {}
	if not glider_data is Dictionary or not next_glider.restore(glider_data):
		return false
	var next_harbour := LivingHarbour.new()
	var harbour_data: Variant = data.get("living_harbour", {}) if version == 2 else {}
	if not harbour_data is Dictionary or not next_harbour.restore(harbour_data):
		return false
	var next_smuggler := SmugglerRun.new()
	var smuggler_data: Variant = data.get("smuggler_run", {}) if version == 2 else {}
	if not smuggler_data is Dictionary or not next_smuggler.restore(smuggler_data):
		return false
	var gross_income: int = int(data["scrip"]) + charter.total_paid + next_workshop.bonus_claimed + next_fleet.total_earned + next_breach.total_earned + next_orlov.total_earned + next_clipper.total_earned + next_regatta.total_earned + next_outpost.total_earned + next_bases.total_earned + next_rigging.total_earned + next_leviathan.total_earned + next_combat.total_earned + next_economy.total_earned + next_fortress.total_earned + next_lifelines.total_earned + next_hoist.total_earned + next_glider.total_earned + next_harbour.total_earned + next_smuggler.total_earned
	if next_workshop.spent + next_fleet.spent_base + next_clipper.spent_fleet + next_regatta.spent_regatta + next_outpost.spent_outpost + next_bases.spent_bases + next_rigging.spent_rigging + next_combat.spent_combat + next_economy.spent_trade + next_fortress.spent_fortress + next_lifelines.spent_spools > gross_income:
		return false
	workshop = next_workshop
	fleet = next_fleet
	breach = next_breach
	orlov = next_orlov
	clipper = next_clipper
	regatta = next_regatta
	outpost = next_outpost
	bases = next_bases
	rigging = next_rigging
	leviathan = next_leviathan
	combat = next_combat
	economy = next_economy
	fortress = next_fortress
	lifelines = next_lifelines
	salvage_hoist = next_hoist
	tow_glider = next_glider
	living_harbour = next_harbour
	smuggler_run = next_smuggler
	night_shift = next_shift
	kiln = next_kiln
	survey = next_survey
	escort = other_escort
	service = other_service
	passage = other_passage
	packet = next_packet
	visitor_started = float(arrival)
	recovery_mooring = mooring
	lanterns = salvage
	leg = next_leg
	clock = float(data["clock"])
	scrip = int(data["scrip"])
	lift_working = bool(data["lift"])
	missed_windows = int(data["missed"])
	last_missed = int(data["last_missed"])
	routes_flown = int(data["routes_flown"])
	dispatch_remaining = float(data["dispatch_remaining"])
	dispatch_sent = bool(data["dispatch_sent"])
	dispatch_paid = bool(data["dispatch_paid"])
	return true

func save_file(flight: Dictionary, path: String = SAVE) -> Error:
	var data := record()
	data["flight"] = flight
	var file := FileAccess.open(path + ".pending", FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(data))
	file.flush()
	var result := file.get_error()
	file.close()
	if result != OK:
		return result
	return DirAccess.rename_absolute(path + ".pending", path)
