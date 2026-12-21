# Exported art placement references

Windows staging used to replace repeated rows in the art placement catalog
with numeric references. ArtManifest expanded those references on first use.
Only the export pipeline produced this version 2 format. The matching reader
shipped inside each pack. Profiles, saves and authored fixtures use no such
references.

The editor and custom fixtures continue to read version 1 JSON. Windows
staging validates the source and uses the pinned Godot engine to encode it
as a gzip-compressed Variant. The player decodes only the bundled catalog
with object construction disabled. Export validation checks the packed file
hash, excludes the raw JSON and compares the decoded catalog with the
authored dictionary in order. Rebuild old staging directories from source
when updating the player and its pack together.

## UI catalog key references

The same export step converts the five UI message tables into one compressed
dictionary in manifest order. LocalizationCatalog loads it directly. Each
language retains its own message order, so export-only schema versions 3 and
4 and their key references and permutations are retired. The editor reads
the original version 1 files. LocalizationManager still receives version 2
tables in exports. No profile or save contains the exported tables.

The build rejects duplicate message IDs, malformed values and mismatched
locales. The pack audit compares each decoded table with the authored text
and order and checks that the separate JSON files were excluded.
