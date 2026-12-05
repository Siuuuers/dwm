
## Decision

Keep the optional background request experimental. Across 12 fresh pairs per platform it reduced median first Minesweeper draw from 154.12 to 134.59 ms on Linux and 117.35 to 89.87 ms on Windows. When another app preceded Minesweeper, the median dropped from 133.25 to 86.49 ms on Linux and 115.00 to 71.42 ms on Windows. When Minesweeper was the first app, Windows was slower in all four pairs and Linux improved in two. Preloading completed before the Minesweeper click in only four of twelve candidate sessions per host. Windows Contacts was slower in ten of twelve pairs, and total measured time from New Account through first close was faster in only five of twelve Linux pairs and six of twelve Windows pairs. The restored Day 7 load through the first challenge had mixed paired results.

Four additional matched Linux restores waited for optional loading to finish after closing the Day 7 challenge. The candidate retained the unused Minesweeper scene in all four processes. At that point Godot reported four more resources and approximately 0.57 MiB more static allocation on the median. All eight runs retained their original manual-slot bytes.
