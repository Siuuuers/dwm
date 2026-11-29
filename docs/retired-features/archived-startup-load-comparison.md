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
