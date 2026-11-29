"""Check every shipped UI catalog against the source language."""

from collections import Counter
import json
from pathlib import Path
import re
import unicodedata


ROOT = Path(__file__).resolve().parents[2] / "localization"
PLACEHOLDER = re.compile(r"\{([A-Za-z_][A-Za-z0-9_]*)\}")


def read_json(path):
    def unique_members(pairs):
        result = {}
        for key, value in pairs:
            if key in result:
                raise ValueError(f"{path}: duplicate JSON member {key}")
            result[key] = value
        return result

    return json.loads(path.read_text(encoding="utf-8"), object_pairs_hook=unique_members)


def messages_for(record):
    locale = record["id"]
    path = ROOT / record["ui_file"]
    catalog = read_json(path)
    if (set(catalog) != {"schema_version", "locale", "messages"} or catalog["schema_version"] != 1
            or catalog["locale"] != locale or not isinstance(catalog["messages"], list) or not catalog["messages"]):
        raise ValueError(f"{path}: invalid or empty catalog for {locale}")
    messages = {}
    for item in catalog["messages"]:
        if not isinstance(item, dict) or set(item) != {"id", "text"}:
            raise ValueError(f"{path}: expected a message with id and text")
        key, text = item["id"], item["text"]
        if not isinstance(key, str) or not key.strip() or key in messages:
            raise ValueError(f"{locale}/{key}: empty or duplicate message ID")
        if not isinstance(text, str) or not text.strip():
            raise ValueError(f"{locale}/{key}: empty or invalid text")
        if unicodedata.normalize("NFC", text) != text:
            raise ValueError(f"{locale}/{key}: non-NFC text")
        messages[key] = text
    return messages


manifest = read_json(ROOT / "manifest.json")
locales = [record["id"] for record in manifest["locales"]]
if sorted(locales) != ["en", "ja", "ko", "zh_CN", "zh_HK"] or manifest["source_locale"] != "en":
    raise ValueError(f"manifest.json: expected English source and all five shipped UI catalogs, found {locales}")
catalogs = {record["id"]: messages_for(record) for record in manifest["locales"]}
source = catalogs[manifest["source_locale"]]
for locale, messages in catalogs.items():
    missing = sorted(source.keys() - messages.keys())
    extra = sorted(messages.keys() - source.keys())
    if missing or extra:
        raise ValueError(f"{locale}: missing IDs {missing}, extra IDs {extra}")
    for key, text in messages.items():
        if Counter(PLACEHOLDER.findall(text)) != Counter(PLACEHOLDER.findall(source[key])):
            raise ValueError(f"{locale}/{key}: changed placeholders")
        if text.count("\n") != source[key].count("\n"):
            raise ValueError(f"{locale}/{key}: changed line breaks")
    print(f"{locale}: {len(messages)} UI messages verified")
