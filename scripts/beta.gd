class_name Beta
## Is this a beta test build? Only exports that carry the "beta" feature (the
## "Android" preset) and the editor say yes. The Play Store preset lacks the
## feature and also leaves beta_menu.gd out of the app, so cheats can't be
## reached there. It is not tied to debug builds: a closed test on Play is a
## release build, and should be exported with the beta feature.

const MENU := "res://scripts/beta_menu.gd"


static func on() -> bool:
	return OS.has_feature("beta") or OS.has_feature("editor")


## The admin menu, or null in a public release.
static func menu() -> Control:
	if not on() or not ResourceLoader.exists(MENU):
		return null
	return load(MENU).new()
