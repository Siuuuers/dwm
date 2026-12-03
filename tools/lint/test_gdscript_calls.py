import unittest

from gdscript_calls import forbidden_calls


class GodotCallRule(unittest.TestCase):
    def test_inventory_preview_does_not_consume_an_item(self):
        script = '''static func preview_item(item):
    # consume_item() belongs to use_item.
    return "consume_item()"
var next_item = consume_item()
func use_item():
    inventory.consume_item()
'''
        self.assertEqual(forbidden_calls(script, 'preview_item', ['consume_item']), [])
        self.assertEqual(forbidden_calls(script, 'use_item', ['consume_item']), ['use_item: calls consume_item()'])
        self.assertEqual(forbidden_calls(script, 'removed', ['consume_item']), ['removed: guarded function missing'])
