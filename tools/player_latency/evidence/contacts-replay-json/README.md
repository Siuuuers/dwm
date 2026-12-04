# Long Contacts history replay

Draft PR 712 builds on PR 688. A receipt identifies the SHA-256 digest of the entire Contacts state immediately before its command. Replaying a long thread previously serialized each earlier receipt on every subsequent step. When the state contains at least eight deeply immutable receipts eligible for canonical native JSON, the new implementation encodes each accepted receipt once and retains its JSON only for that validation call. It sorts the accepted command IDs for each digest, re-encodes the reconstructed fields and verifies every predecessor link and issuer proof. Mutable or ineligible receipts use the previous path. This trades temporary strings proportional to the encoded receipts for fewer full serializations. Peak memory was not measured.

The mounted benchmark registers a synthetic 65-message direct thread in English at 125% text size. Each process creates its own fresh test storage and issues each message through the game before measurements. Each of the three mouse releases starts a timer just before input dispatch. The frame measurement ends on the first post-draw signal after dispatch. The reply also records its pending-line draw callback and the first post-draw observation of adoption. The probe checks selected friend, unread state, registered facts, accessible transcript and reply labels, receipt count, gameplay and scene state. Input timing excludes fixture setup. It does not measure physical display or screen-reader delivery.

The original baseline is 86604a57b7b52f82a42046539766ea36ff4fe3f6. The parent is 7d8a88792738f6cb8c7fba2fb305f707591077bf and the candidate is a7599a2b18ff2ddf885eace42220eed408c6bf2b. Windows compared all three on one windows-2022 host with Godot 4.6.3. Linux compared the parent and candidate on one host with Godot 4.6.3, Mesa llvmpipe and Xvfb. Each revision has four fresh processes per platform. Samples, including slower observations, are in samples.csv. Medians and ratios are in medians.csv. Absolute times from separate hosts or series should not be combined.

After the last timed Linux click, the test warmed three representations of the same state and validated each three times. The corresponding samples report milliseconds per validation, with no creation, projection or drawing in the timer. The frozen state, mutable deep copy and shallow read-only receipt dictionary use identical data. A changed predecessor digest midway through the thread must be rejected for both a mutable and a frozen copy.

For reproduction on Windows, use windows.yml and the mounted probe.gd in this directory. On Linux, copy final/probe.gd to tests/manual/probe_contacts_len65.gd in an imported disposable checkout and adapt the paths in final/run.sh. Run summary.py from this evidence layout after the timing logs are available. The checks and long-save directories retain the regression procedures and logs. The long-save wrappers use the repository's production application ports for Save and Load and check the slot hash after restoration. They use the same registered synthetic messages on both revisions.

[Draft PR 712](https://github.com/Siuuuers/dwm/pull/712) · [Windows comparison](https://github.com/Siuuuers/dwm/actions/runs/47327850410)

## Results

Median release to first post-draw frame.

| Platform | Action | Original baseline | Prior draft | New draft |
|---|---|---:|---:|---:|
| Windows | Launch Contacts | 261.6 ms | 214.1 ms | 211.1 ms |
| Windows | Read thread | 597.3 ms | 267.7 ms | 212.9 ms |
| Windows | Reply | 753.4 ms | 327.5 ms | 273.5 ms |
| Linux | Launch Contacts | — | 332.0 ms | 365.0 ms |
| Linux | Read thread | — | 330.2 ms | 268.7 ms |
| Linux | Reply | — | 413.4 ms | 307.4 ms |

Linux median time per complete validation on the prior and new draft was published 227.4 → 167.9 ms, mutable 475.1 → 476.0 ms, shallow 487.8 → 447.3 ms.

checks contains 9 successful test processes with 1,914 assertions.

long-save contains 4 successful test processes with 586 assertions.

The one-message Linux control ran four fresh processes per revision and passed 344 assertions. Parent and candidate release-to-frame medians were 269.6 and 268.3 ms to launch, 32.9 and 32.0 ms to read, and 41.4 and 32.7 ms to reply. This history stays below the eight-receipt threshold, so the variation cannot be attributed to receipt-encoding reuse.
