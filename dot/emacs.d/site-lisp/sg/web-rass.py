"""Preset of `rass` for the language servers that `sg/web` runs together.

The servers come from the command line. The logic of the bundled `tslint` preset answers the
configuration requests of the ESLint server, which otherwise reports nothing.
"""

from rassumfrassum.presets.tslint import logic_class


def servers():
    return []
