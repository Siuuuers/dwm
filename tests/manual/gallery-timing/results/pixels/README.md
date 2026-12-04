# Windows Gallery Records screenshot comparison

The earlier English warm-up hashes represent 06:47 on baseline 86604a57 and 06:48 on draft #701. The previous screenshot check used logical game coordinates to crop a smaller Windows render texture. Its crop included the title clock. Setting the clock through its existing test reader reproduced the original hashes on demand. The investigation changed the measurement scripts only.

The Day 7 fixture opened Gallery at 125% text size in English and Japanese. Each build and language ran twice on a shared Windows runner using the same standard Godot 4.6.3 executable and the verified release PCKs. Each launch saved the first Records frame, then six full frames with the game clock set to 06:46 through 06:51. It then verified the localized Artwork and Dialogue controls, the retained Dialogue destination, keyboard return focus, and the original profile, slot and issuer file contents.

Use the gallery-images artifact from the validation run. Extract it to windows/ next to analyze.py and prior-windows.json. Run python analyze.py with NumPy and Pillow, followed by python check.py. The reconstruction table maps the previous 28 Windows observations to the minutes that produced their exact SHA-256 hashes. build-differences.csv compares the full render textures for both builds at equal times. clock-differences.csv compares each fixed minute with 06:47 in the same launch. Pixel bounds use inclusive left and top edges and exclusive right and bottom edges.

The Linux control rendered a 1280×720 texture and the existing crop already matched the Records bounds. Windows rendered a 1024×576 texture for the same 1280×720 game layout. The corrected benchmark scales the logical bounds to the captured texture. An initial trial using the window transform included a vertical letterbox offset in its crop. The paired full-frame comparison was independent of that crop. The final run verifies the texture-coordinate correction.

[Earlier timing run](https://github.com/Siuuuers/dwm/actions/runs/47284014594) · [Initial clock comparison](https://github.com/Siuuuers/dwm/actions/runs/47284735488) · [Validation run and image archive](https://github.com/Siuuuers/dwm/actions/runs/47285103015)

All 28 previous hashes were reproduced. The English 06:47 and 06:48 comparison changed 102 pixels in the final minute digit. All 24 equal-time baseline/draft full-screen comparisons matched exactly. Across the six clock settings the corrected Records image had one hash per language, and all differences in the full render texture fell within the clock label.
