uniform bool shelter_enabled = false;
uniform mat4 world_to_shelter;
uniform vec3 shelter_room_min;
uniform vec3 shelter_room_max;
uniform vec3 shelter_entry_min;
uniform vec3 shelter_entry_max;

varying vec3 rain_world_position;

bool rain_in_box(vec3 point, vec3 lower, vec3 upper) {
	return all(greaterThanEqual(point, lower)) && all(lessThanEqual(point, upper));
}

bool rain_is_sheltered() {
	if (!shelter_enabled) {
		return false;
	}
	vec3 local_position = (world_to_shelter * vec4(rain_world_position, 1.0)).xyz;
	return rain_in_box(local_position, shelter_room_min, shelter_room_max)
		|| rain_in_box(local_position, shelter_entry_min, shelter_entry_max);
}
