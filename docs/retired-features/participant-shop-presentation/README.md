# Participant-based shop presentation

The old shop port quoted an item through a purchase participant, staged a board checkpoint and asked a consequence coordinator to accept it. Its retry request lived in the port instance. It wrote no save fields of its own.

At revision e3c0c186, ApplicationBootstrap created the in-game shop only through configure_scene. GameState checks the active scene occurrence, applies catalog rules, and owns the purchase receipt. The port retains the issued transaction and original source across retries. Existing inventory, currency, SupportZ state, saved purchase data and receipt readers are unaffected by retiring the other configuration.

The only remaining uses of the participant configuration were unit fixtures. Catalog projection, pricing, localized art, retired item rejection, binding to the original owners, retry and session admission now run against the scene configuration. The scene purchase rules and Minesweeper capability tests cover quantity, balances and SupportZ eligibility.
