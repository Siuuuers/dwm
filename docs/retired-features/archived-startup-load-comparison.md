# Archived terminal startup and Load comparison

The Windows timing job used a fixed terminal slot from run 39988834004.
Its Save9 gameplay has four retired members (affection, friends, friend_attitude,
and inter_friend_affection) and lacks scene_choices and scene_challenge_outcomes.
The selector read the 6,079,431-byte archive and compared these members against
both revisions before it could schedule the job. Current master already skipped it.

The original archive and measured results remain available in historical evidence.
For current Load measurements, `tools/player_latency/run_checkpoint_load.py`
creates an authored save and starts two fresh loader processes. Windows coverage
continues to exercise current title and quick-load cases through focused-tests.

The manual Save9, restore-proof and terminal-proof preflights also seeded
this root before writing a fresh slot. Their archive-only runners, test children
and the manual terminal_admission suite were retired. The Windows matrix keeps
scene_backup_inspection, backup_current_build, current_quick_load and
current_terminal_fixture. The public-surfaces job keeps caller inventory checks.
