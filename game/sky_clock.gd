extends RefCounted
## Every world condition is derived from the same saved career clock.
const DAWN_HOUR := 6.6
const DAY_SECONDS := 480.0
const WEATHER_SECONDS := 600.0

func hour_at(seconds: float) -> float:
	return fposmod(DAWN_HOUR + seconds * 24.0 / DAY_SECONDS, 24.0)

func light_at(seconds: float) -> float:
	var h := hour_at(seconds)
	return smoothstep(4.95, 7.6, h) * (1.0 - smoothstep(17.6, 20.0, h))

func golden_at(seconds: float) -> float:
	var h := hour_at(seconds)
	var dawn_gold := smoothstep(5.25, 6.45, h) * (1.0 - smoothstep(7.05, 8.45, h))
	var dusk_gold := smoothstep(16.25, 17.65, h) * (1.0 - smoothstep(18.75, 19.85, h))
	return clampf(maxf(dawn_gold, dusk_gold), 0.0, 1.0)

func twilight_at(seconds: float) -> float:
	var h := hour_at(seconds)
	var dawn_twi := smoothstep(4.65, 5.65, h) * (1.0 - smoothstep(6.35, 7.35, h))
	var dusk_twi := smoothstep(17.20, 18.35, h) * (1.0 - smoothstep(19.45, 20.55, h))
	return clampf(maxf(dawn_twi, dusk_twi), 0.0, 1.0)

static func mist_level(seconds: float) -> float:
	var step := fposmod(seconds, WEATHER_SECONDS)
	return smoothstep(305.0, 345.0, step) * (1.0 - smoothstep(418.0, 472.0, step))

func mist_at(seconds: float) -> float:
	return mist_level(seconds)

static func squall_level(seconds: float) -> float:
	# Passing open-sea squall cell inside the 490..585s band (distinct from breeze & mist).
	var step := fposmod(seconds, WEATHER_SECONDS)
	return smoothstep(490.0, 514.0, step) * (1.0 - smoothstep(558.0, 586.0, step))

func squall_at(seconds: float) -> float:
	return squall_level(seconds)

static func rain_level(seconds: float) -> float:
	# Coastal rain shower synced with the passing squall window (475..588s in the 600s cycle).
	var step := fposmod(seconds, WEATHER_SECONDS)
	return smoothstep(475.0, 496.0, step) * (1.0 - smoothstep(562.0, 588.0, step))

func rain_at(seconds: float) -> float:
	return rain_level(seconds)

func forecast_at(seconds: float) -> Dictionary:
	var step := fposmod(seconds, WEATHER_SECONDS)
	var rain := rain_at(seconds)
	var raining := rain > 0.25
	# Rain crosses 0.25 at step ~= 481.85s; keep forecast_soon seamless across 385..482s (ZERO fair-skies glitch!).
	var rain_onset := 482.0
	var forecast_soon := (not raining) and step >= 385.0 and step < 496.0
	var secs_until := 0.0
	if not raining:
		if step < rain_onset:
			secs_until = maxf(1.0, rain_onset - step)
		elif step < 496.0:
			secs_until = 1.0
		else:
			secs_until = WEATHER_SECONDS - step + rain_onset
	var flag_state := "rain" if raining else ("warning" if forecast_soon else "fair")
	var next_window := "RAIN SQUALL" if (raining or forecast_soon) else ("SEA MIST" if step >= 215.0 and step < 305.0 else "FAIR BREEZE")
	var label := "Rain squall active" if raining else ("Rain in ~%ds" % ceili(secs_until) if forecast_soon else ("Sea mist" if mist_at(seconds) > 0.20 else "Fair skies"))
	return {
		"rain": rain,
		"raining": raining,
		"forecast_soon": forecast_soon,
		"seconds_until_rain": secs_until,
		"flag_state": flag_state,
		"next_window": next_window,
		"label": label,
	}

func squall_wind_at(position: Vector3, seconds: float) -> Vector3:
	var sq := squall_at(seconds)
	if sq <= 0.01:
		return Vector3.ZERO
	var altitude := smoothstep(3.0, 26.0, position.y)
	var gust := 0.78 + 0.22 * sin(seconds * 0.41)
	return Vector3(3.4, 0.0, 1.9) * sq * gust * altitude

func wind_at(position: Vector3, seconds: float) -> Vector3:
	var step := fposmod(seconds, WEATHER_SECONDS)
	var swell := smoothstep(100.0, 150.0, step) * (1.0 - smoothstep(252.0, 311.0, step))
	var altitude := smoothstep(1.5, 28.0, position.y)
	var gust := 0.82 + 0.18 * sin(seconds * 0.19)
	return Vector3(-1.7, 0, 0.8) * swell * gust * altitude

func report_at(seconds: float) -> String:
	var h := hour_at(seconds)
	var m := int(floor(h * 60.0)) % 60
	var phase := fposmod(seconds, WEATHER_SECONDS)
	var fc := forecast_at(seconds)
	var weather := "clear"
	if bool(fc["raining"]):
		weather = "rain squall"
	elif bool(fc["forecast_soon"]):
		weather = "rain in %ds" % ceili(float(fc["seconds_until_rain"]))
	elif mist_at(seconds) > 0.20:
		weather = "sea mist"
	elif phase >= 128 and phase <= 280:
		weather = "ridge breeze"
	return "%02d:%02d · %s" % [int(floor(h)), m, weather]
