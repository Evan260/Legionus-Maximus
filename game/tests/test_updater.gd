extends RefCounted
## The website build's updater: reading versions, the signed version file, checking and unpacking a download, and
## swapping the files, all in a scratch folder of its own. run_tests.gd runs these with its own, and counts their checks.

const U := preload("res://scripts/updater.gd")
const DIR := "user://.updater_test"

## The file of tests that runs these, for its checks.
var t: Object


func _init(runner: Object) -> void:
	t = runner


func check(ok: bool, what: String) -> void:
	t.check(ok, what)


func _fresh() -> void:
	U.remove_tree(DIR)
	DirAccess.make_dir_recursive_absolute(DIR)


func _write(path: String, text: String) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)


func _sha(bytes: PackedByteArray) -> PackedByteArray:
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(bytes)
	return h.finish()


func test_updater_versions(_b: Dictionary) -> void:
	check(U.newer("1.0.1", "1.0.0"), "1.0.1 is newer than 1.0.0")
	check(U.newer("1.10.0", "1.9.9"), "numbers compare as numbers")
	check(U.newer("2.0", "1.9.9"), "a missing part counts as 0")
	check(not U.newer("1.0.0", "1.0.0"), "the same version is not newer")
	check(not U.newer("1.0.0", "1.0.1"), "an older version is not newer")
	check(not U.newer("", "1.0.0") and not U.newer("abc", "1.0.0"), "a version that is not numbers is never newer")
	check(U.newer("1.1.0-beta1", "1.0.0"), "a suffix is ignored")
	check(U.platform_key("Windows") == "windows" and U.platform_key("macOS") == "macos" and U.platform_key("Linux") == "linux", "platform names")
	check(U.platform_key("Android") == "", "phones never update themselves")


func test_updater_installer_setup_steps(_b: Dictionary) -> void:
	check(U.setup_step(PackedStringArray(["--veloapp-install", "1.0.1"])), "the installer's step after installing")
	check(U.setup_step(PackedStringArray(["--veloapp-uninstall", "1.0.1"])), "the installer's step before removing")
	check(not U.setup_step(PackedStringArray()), "a normal start")
	check(not U.setup_step(PackedStringArray(["--no-update"])), "a start with other arguments")


func test_updater_signed_version_file(_b: Dictionary) -> void:
	var crypto := Crypto.new()
	var key := crypto.generate_rsa(2048)
	var other := crypto.generate_rsa(2048)
	var body := JSON.stringify({"game": "legionus", "version": "1.0.1", "files": {}}).to_utf8_buffer()
	var sig := Marshalls.raw_to_base64(crypto.sign(HashingContext.HASH_SHA256, _sha(body), key))
	var pem := key.save_to_string(true)
	var got := U.read_manifest(body, sig, pem, "legionus")
	check(str(got.get("version", "")) == "1.0.1", "a file signed with the key is read")
	var changed := body.duplicate()
	changed[changed.size() - 2] = 32
	check(U.read_manifest(changed, sig, pem, "legionus").is_empty(), "a changed file fails")
	check(U.read_manifest(body, sig, other.save_to_string(true), "legionus").is_empty(), "another key fails")
	check(U.read_manifest(body, sig, pem, "farmus").is_empty(), "another game's file is refused")
	check(U.read_manifest(body, "not base64!", pem, "legionus").is_empty(), "a broken signature fails")
	check(U.read_manifest(body, "", pem, "legionus").is_empty(), "a missing signature fails")
	check(U.read_manifest(body, sig, U.PUBLIC_KEY, "legionus").is_empty(), "the studio key does not accept a test signature")


func test_updater_download_check(_b: Dictionary) -> void:
	_fresh()
	var path := DIR.path_join("pkg.zip")
	_write(path, "the new game")
	var bytes := FileAccess.get_file_as_bytes(path)
	var sha := _sha(bytes).hex_encode()
	check(U.file_matches(path, bytes.size(), sha), "a matching download passes")
	check(U.file_matches(path, -1, sha.to_upper()), "the size may be left out, and the hash may be in capitals")
	check(not U.file_matches(path, bytes.size() + 1, sha), "a download of another size fails")
	check(not U.file_matches(path, bytes.size(), sha.replace(sha[0], "0" if sha[0] != "0" else "1")), "another hash fails")
	check(not U.file_matches(path, bytes.size(), ""), "no hash fails")
	check(not U.file_matches(DIR.path_join("missing.zip"), 1, sha), "a missing file fails")
	U.remove_tree(DIR)


func test_updater_unzip(_b: Dictionary) -> void:
	_fresh()
	var zip := ZIPPacker.new()
	zip.open(DIR.path_join("pkg.zip"))
	for entry in [["Game/game.exe", "new exe"], ["Game/sub/lib.dll", "new lib"], ["Game/Credits.txt", "credits"]]:
		zip.start_file(entry[0])
		zip.write_file(entry[1].to_utf8_buffer())
		zip.close_file()
	zip.close()
	var stage := DIR.path_join(".update")
	check(U.unzip(DIR.path_join("pkg.zip"), stage), "the package unpacks")
	check(FileAccess.get_file_as_string(stage.path_join("game.exe")) == "new exe", "without its top folder")
	check(FileAccess.get_file_as_string(stage.path_join("sub/lib.dll")) == "new lib", "with folders kept")
	var files := U.files_under(stage)
	files.sort()
	check(files == ["Credits.txt", "game.exe", "sub/lib.dll"], "every file is listed relative to the folder: %s" % [files])

	var evil := ZIPPacker.new()
	evil.open(DIR.path_join("evil.zip"))
	evil.start_file("Game/../../escaped.txt")
	evil.write_file("x".to_utf8_buffer())
	evil.close_file()
	evil.close()
	check(not U.unzip(DIR.path_join("evil.zip"), DIR.path_join(".update2")), "a path out of the folder is refused")
	check(not FileAccess.file_exists("user://escaped.txt"), "and nothing is written outside it")
	check(not U.unzip(DIR.path_join("missing.zip"), DIR.path_join(".update3")), "a missing package fails")
	U.remove_tree(DIR)


func test_updater_swap(_b: Dictionary) -> void:
	_fresh()
	var install := DIR.path_join("Game")
	var stage := install.path_join(".update")
	var old := install.path_join(".update-old")
	_write(install.path_join("game.exe"), "old exe")
	_write(install.path_join("keep.txt"), "kept")
	_write(stage.path_join("game.exe"), "new exe")
	_write(stage.path_join("sub/lib.dll"), "new lib")
	check(U.swap_files(install, stage, old), "the swap works")
	check(FileAccess.get_file_as_string(install.path_join("game.exe")) == "new exe", "the new file is in place")
	check(FileAccess.get_file_as_string(install.path_join("sub/lib.dll")) == "new lib", "new folders are made")
	check(FileAccess.get_file_as_string(install.path_join("keep.txt")) == "kept", "files the update does not hold stay")
	check(FileAccess.get_file_as_string(old.path_join("game.exe")) == "old exe", "the old file is set aside")
	check(not DirAccess.dir_exists_absolute(stage), "the unpacked folder is gone")
	check(not U.swap_files(install, stage, old), "nothing unpacked means no swap")
	U.remove_tree(DIR)


func test_updater_swap_undone_on_failure(_b: Dictionary) -> void:
	_fresh()
	var install := DIR.path_join("Game")
	var stage := install.path_join(".update")
	var old := install.path_join(".update-old")
	_write(install.path_join("a.exe"), "old exe")
	# A folder where a new file must go cannot be replaced, so the swap fails after moving a.exe.
	_write(install.path_join("z/inside.txt"), "in the way")
	_write(stage.path_join("a.exe"), "new exe")
	_write(stage.path_join("z"), "new z")
	check(not U.swap_files(install, stage, old), "the swap fails")
	check(FileAccess.get_file_as_string(install.path_join("a.exe")) == "old exe", "the old file is back")
	check(FileAccess.get_file_as_string(stage.path_join("a.exe")) == "new exe", "the new file waits again")
	check(FileAccess.get_file_as_string(install.path_join("z/inside.txt")) == "in the way", "nothing else changed")
	U.remove_tree(DIR)


func test_updater_app_swap(_b: Dictionary) -> void:
	_fresh()
	var app := DIR.path_join("Game.app")
	var stage := DIR.path_join(".Game.update")
	var old := DIR.path_join(".Game.old.app")
	_write(app.path_join("Contents/version.txt"), "old")
	_write(stage.path_join("Game/Game.app/Contents/version.txt"), "new")
	var found := U.find_app(stage)
	check(found == stage.path_join("Game/Game.app"), "the new app is found one folder down")
	check(U.swap_app(app, found, old), "the apps swap")
	check(FileAccess.get_file_as_string(app.path_join("Contents/version.txt")) == "new", "the new app is in place")
	check(FileAccess.get_file_as_string(old.path_join("Contents/version.txt")) == "old", "the old app is set aside")
	check(not U.swap_app(app, "", old), "no new app means no swap")
	U.remove_tree(DIR)


func test_updater_deletes_only_hidden_folders(_b: Dictionary) -> void:
	_write("user://updater_visible/file.txt", "x")
	U.remove_tree("user://updater_visible")
	check(FileAccess.file_exists("user://updater_visible/file.txt"), "a folder whose name does not start with a dot is left alone")
	DirAccess.remove_absolute("user://updater_visible/file.txt")
	DirAccess.remove_absolute("user://updater_visible")


func test_updater_is_off_outside_the_website_build(_b: Dictionary) -> void:
	check(not Updater.enabled, "the tests' run is not an exported website build")
	check(Updater.take_resume().is_empty() and not Updater.resuming(), "nothing to resume")
	check(not Updater.install_and_restart(), "nothing to install")
	check(U.writable("user://"), "the user folder can be written")
