extends RefCounted

# Position in Shanghai local standard time (UTC+8, meridian 120° east).
const LATITUDE := 31.2304
const LONGITUDE := 121.4737

static func direction(hour: float, date: Dictionary) -> Vector3:
	var midnight := Time.get_unix_time_from_datetime_dict(date)
	var first := Time.get_unix_time_from_datetime_dict({"year":date.year,"month":1,"day":1})
	var next := Time.get_unix_time_from_datetime_dict({"year":date.year+1,"month":1,"day":1})
	var gamma := TAU * (float(midnight-first) + (hour-12.0)*3600.0) / float(next-first)
	var equation := 229.18 * (.000075 + .001868*cos(gamma) - .032077*sin(gamma)
		- .014615*cos(2.0*gamma) - .040849*sin(2.0*gamma))
	var declination := .006918 - .399912*cos(gamma) + .070257*sin(gamma) - .006758*cos(2.0*gamma) \
		+ .000907*sin(2.0*gamma) - .002697*cos(3.0*gamma) + .00148*sin(3.0*gamma)
	var angle := deg_to_rad(hour*15.0 - 180.0 + (equation + 4.0*(LONGITUDE-120.0))/4.0)
	var lat := deg_to_rad(LATITUDE)
	var east := -cos(declination)*sin(angle)
	var north := cos(lat)*sin(declination) - sin(lat)*cos(declination)*cos(angle)
	var up := sin(lat)*sin(declination) + cos(lat)*cos(declination)*cos(angle)
	return Vector3(east,up,-north).normalized()
