extends RefCounted
# Loaded after the pinned FreeCager native scenery helper is registered.
# No mutable native state: only the packed immutable scenery references.
func index_at(p:Vector3,refs:PackedFloat32Array)->int:
 return MainlinesRail.scenery_nearest_index(p,refs)
