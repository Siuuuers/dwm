"""Count routes in the installed story registration from Day 1 to passage Finish.

Each registered choice or Challenge outcome counts as one decision, even when
two alternatives reach the same entry. A recall follows the outcome already
selected for that Challenge. This reads registration data without running
Godot, playing a board, or checking whether a player can produce each outcome.
"""

import json
from collections import Counter
from functools import cache
from pathlib import Path


REGISTRATION = Path(__file__).resolve().parents[4] / "data/manifests/scene_story_registration.json"


def audit(bundle):
    programme = bundle["scene_programme"]
    entries = {row["entry_id"]: row["markers"] for row in programme["entries"]}
    targets = {row["target_id"]: row["target"]["entry_id"] for row in bundle["targets"]}
    challenges = {row["challenge_id"]: row["targets"] for row in bundle["challenges"]}
    recalled_ids = {
        marker["payload"]["challenge_id"]
        for markers in entries.values()
        for marker in markers
        if marker["kind"] == "challenge.recall"
    }
    reached = set()
    edges = set()
    challenge_cases = set()
    recall_cases = set()
    finished_passages = set()

    @cache
    def count_routes(entry, saved_outcomes):
        reached.add(entry)
        markers = entries[entry]
        for marker in markers[:-1]:
            assert marker["kind"] in {"passage.start", "challenge.playable"}, (entry, marker)
        marker = markers[-1]
        kind = marker["kind"]
        payload = marker["payload"]
        if kind == "passage.finish":
            finished_passages.add(payload["passage_id"])
            return 1

        def follow(target, outcomes=saved_outcomes):
            destination = targets[target]
            edges.add((entry, destination))
            return count_routes(destination, outcomes)

        if kind == "scene.transition":
            return follow(payload["target_id"])
        if kind == "thought.pass":
            return follow(payload["yes_target_id"]) + follow(payload["pass_target_id"])
        if kind == "thought.options":
            return follow(payload["pass_target_id"]) + sum(
                follow(option["target_id"]) for option in payload["options"]
            )
        if kind == "challenge.recall":
            outcome = dict(saved_outcomes)[payload["challenge_id"]]
            recall_cases.add((entry, outcome))
            return follow(payload[outcome + "_target_id"])
        if kind == "challenge.end":
            challenge = payload["challenge_id"]
            count = 0
            for outcome, target in challenges[challenge].items():
                challenge_cases.add((challenge, outcome))
                next_outcomes = saved_outcomes
                if challenge in recalled_ids:
                    recorded = dict(saved_outcomes)
                    recorded[challenge] = outcome
                    next_outcomes = tuple(sorted(recorded.items()))
                count += follow(target, next_outcomes)
            return count
        raise ValueError(f"Unrecognized final marker {kind} in {entry}")

    routes = count_routes(programme["day_openers"]["1"], ())
    assert reached == entries.keys(), f"Unreachable entries: {sorted(entries.keys() - reached)}"
    assert routes and finished_passages
    return {
        "completed_decision_sequences": routes,
        "finished_passages": sorted(finished_passages),
        "reached_entries": len(reached),
        "entries_per_day": dict(sorted(Counter(programme["story_days"][entry] for entry in reached).items())),
        "distinct_entry_transitions": len(edges),
        "challenge_outcome_cases": len(challenge_cases),
        "recall_outcome_cases": len(recall_cases),
    }


if __name__ == "__main__":
    print(json.dumps(audit(json.loads(REGISTRATION.read_text(encoding="utf-8"))), indent=2))
