"""R4-192: one character is one character, however many rows introduce it.

A merged journal keeps every row, so a character can own several numbers; a login without region or GUID could add
another one. Nothing in the journal is rewritten: every reader asks here for the first number of the character.
OmniView/Journal/Store.lua (Store.Characters) has the same rules; tools/test_characters.py compares both.

1. The same GUID is the same character (a region that was not known does not matter, two different ones do).
2. A row without GUID belongs to the character of the same name and realm, if there is exactly one.
"""


def text(value):
    return value if isinstance(value, str) and value else None


class Characters:
    def __init__(self):
        self.up, self.info, self.guids, self.names = {}, {}, {}, {}

    def of(self, number):
        while number in self.up:
            number = self.up[number]
        return number

    def _single(self, numbers, test):
        found = {n for n in map(self.of, numbers) if test(self.info[n])}
        return found.pop() if len(found) == 1 else None

    def find(self, f):
        guid, region = text(f.get("guid")), f.get("region")
        if guid:
            known = self.guids.get(guid, ())
            found = self._single(known, lambda i: i.get("region") == region)
            if found is None:
                found = self._single(known, lambda i: i.get("region") is None or region is None)
            if found is not None:
                return found
        name, realm = text(f.get("name")), text(f.get("realm"))
        if not name or not realm:
            return None
        return self._single(self.names.get((name, realm), ()), lambda i: not (guid and i.get("guid"))
                            and (i.get("region") is None or region is None or i["region"] == region))

    def add(self, number, f):
        """number: row of identity.actor@1 (for identity.observed@1 the number it belongs to). Returns the first one."""
        root, same, guid = self.of(number), self.find(f), text(f.get("guid"))
        if root not in self.info:
            if same is not None and same != root:
                self.up[root] = same
                root = same
            else:
                self.info[root] = {}
        elif same is not None and same != root and self.info[root].get("guid") in (None, guid):
            first, later = min(root, same), max(root, same)
            a, b = self.info[first], self.info.pop(later)
            for key in ("guid", "region"):
                if a.get(key) is None:
                    a[key] = b.get(key)
            self.up[later] = first
            root = first
        info = self.info[root]
        if guid:
            if info.get("guid") is None:
                info["guid"] = guid
            self.guids.setdefault(guid, []).append(root)
        if info.get("region") is None:
            info["region"] = f.get("region")
        if text(f.get("name")) and text(f.get("realm")):
            self.names.setdefault((f["name"], f["realm"]), []).append(root)
        return root
