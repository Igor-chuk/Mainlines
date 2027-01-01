extends RefCounted
# Dynamically loaded ONLY after the existing runtime registers its native
# class. Clean archive starts have no .godot extension cache. No state.
func sample(op:int,arg:int)->int:
 return MainlinesRail.evaluate(op,arg)
