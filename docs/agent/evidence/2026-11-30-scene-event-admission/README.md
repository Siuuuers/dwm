# Scene event admission

The shipped marker producer in GameState emits schema 2 events. A retry keeps the original issued envelope. A fresh dispatch inspected the event against the installed registration, asked GameState for the registration, then repeated the first inspection in the same port. The port now retains the registration it inspected and compares the owner's selection against it. The owner still validates the event when preparing a receipt.

GameState already refused every non-Scene event before commitment. The bridge now refuses unsupported versions directly. Historical schema 1 notification receipt inspection still reconstructs the digest, registration fingerprint and result when validating older records.

## Measurements

Baseline commit `64345bbb`, Linux x86-64, Godot 4.6.3. The benchmark dispatched the installed `Day1.reading.playable` marker through the real command port, mutation gate and identity issuer. Both implementations received the same issued envelope and ran in alternating order for 130 batches of 20 calls each. The first batch warmed both implementations. The benchmark owner validated registration as GameState does and returned the received digest at admission. Timings exclude checkpoint publication and disk I/O.

| Command admission time per call | Baseline | Reused registration |
| --- | ---: | ---: |
| Median | 599.50 µs | 415.35 µs |
| 25th percentile | 535.00 µs | 359.00 µs |
| 75th percentile | 722.80 µs | 491.60 µs |

Every dispatch matched the independently serialized semantic envelope's SHA-256 `29a959e2880b6a3d70efbc6060d2e3c3df8f04c2d73ff2010268bcc343bd29fd`. The canonical JSON included the issued command and omitted the live playback token.

## Focused checks

The contract, historical receipt and playable preparation suites passed 55 tests with 593 assertions after the port change. The historical receipt, command owner and playable preparation suites passed 30 tests with 288 assertions after calendar handoff retirement. These runs overlap.

Two fresh Linux X11 processes exercised playable creation and load. The 39 creation assertions covered availability, exact duplicate dispatch, retained caption, manual slot write and persisted checkpoint. The 27 load assertions covered restored progress and continuation.
