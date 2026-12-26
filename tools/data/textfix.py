# SPDX-FileCopyrightText: 2026 ccontino84
# SPDX-License-Identifier: LGPL-2.1-or-later
"""--fix NAME of the tools that read sentences: one spelling for a
language's text, the one of its wordlist (python3 -I: they put this folder
on sys.path).

  comma-below   Romanian ş ţ as ș ț
  old-tones     Vietnamese NFC, hoà as hòa (vietnamese.py)
  cyrillic      Serbian in Cyrillic letters (serbian.py)
  latin         Serbian in Latin letters
"""

import serbian
import vietnamese

COMMA_BELOW = str.maketrans("şţŞŢ", "șțȘȚ")
FIXES = {
    "comma-below": lambda text: text.translate(COMMA_BELOW),
    "old-tones": vietnamese.old_tones,
    "cyrillic": serbian.to_cyrillic,
    "latin": serbian.to_latin,
}


def add_argument(parser):
    parser.add_argument("--fix", choices=sorted(FIXES))


def function(args):
    """The change of text that `args` asks for: text → text."""
    return FIXES.get(args.fix, lambda text: text)
