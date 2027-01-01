extends RefCounted
static func run(app):
 print("MAINLINES_EFFECTS7_BOOT ",JSON.stringify(app.weather7.audit()))
 app.yard.finish();app.get_tree().quit(0)
