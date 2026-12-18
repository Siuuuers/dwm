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
