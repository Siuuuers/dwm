from pathlib import Path
p=Path('tests/integration/scene_computer_child.gd');s=p.read_text();needle='\tvar hidden := -1\n';anchor=s.index(needle,s.index('func load_computer_board'));s=s[:anchor]+'''	for reopen in 2:
		await _click(_controls(host, "CheckComputer"))
		assert_false(host.is_computer_open())
		await _click(_controls(host, "CheckComputer"))
		assert_true(host.is_computer_open())
		assert_eq(panel.public_view.board, proof.board)
		assert_eq(game.capture_dating_challenge_state().value, proof.record)
		assert_eq(profile.get_profile_snapshot(), proof.profile)
		assert_eq(FileAccess.get_sha256("user://saves/slot_1.json"), proof.slot_sha256)
'''+s[anchor:];p.write_text(s)
