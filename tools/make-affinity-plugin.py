"""
Writes 4Affinity.esp, the plugin of the example mod in
examples/4Affinity (docs/EXAMPLE_MOD.md): a light (ESL-flagged) plugin
with

  800 QUST FourAffinity                   start game enabled, script FourAffinityQuest
  801 GLOB FourAffinity_ThresholdOffer   0 never, 1 Admiration (default), 2 Infatuation
  802 GLOB FourAffinity_RomanceMode      0 off, 1 ask, 2 start the scene (default)
  803 GLOB FourAffinity_RomancedOnly     0 (default) / 1
  804 GLOB FourAffinity_AffinityReward   0 (default): affinity added after a scene
  805 MESG FourAffinity_Offer            "Yes" / "Not now" / "Never with them"
  806 GLOB FourAffinity_SleepMode        after sleeping: 0 off, 1 any companion (default), 2 romanced only
  808 GLOB FourAffinity_Female           1 (default): female companions take part (MCM switch)
  809 GLOB FourAffinity_Male             1 (default): male companions take part (MCM switch)
  (807, FourAffinity_Who, was replaced by these two switches)

The script reads its forms with Game.GetFormFromFile, so the quest's script
has no properties to fill. Record layouts follow xEdit's wbDefinitionsFO4.pas.
Open the result in xEdit or the Creation Kit once to check it, as with any
generated plugin.

  python tools/make-affinity-plugin.py [out.esp]
"""
import struct, sys

PLUGIN = 'examples/4Affinity/4Affinity.esp'
FORM_VERSION = 131


def sub(tag, data):
    return tag.encode() + struct.pack('<H', len(data)) + data


def zstr(text):
    return text.encode('cp1252') + b'\0'


def lenstr(text):  # VMAD strings: u16 length, no terminator
    data = text.encode('cp1252')
    return struct.pack('<H', len(data)) + data


def record(tag, form_id, body, flags=0):
    return tag.encode() + struct.pack('<IIIIHH', len(body), flags, form_id, 0, FORM_VERSION, 0) + body


def group(label, records):
    data = b''.join(records)
    return b'GRUP' + struct.pack('<I', 24 + len(data)) + label.encode() + struct.pack('<iHHHH', 0, 0, 0, FORM_VERSION, 0) + data


def fid(local):
    return (1 << 24) | local  # one master (Fallout4.esm): the plugin's own forms are index 01


def quest(local, edid, name, script):
    vmad = (struct.pack('<hh', 6, 2)                       # version 6, object format 2
            + struct.pack('<H', 1)                         # one script
            + lenstr(script) + b'\0' + struct.pack('<H', 0)  # local, no properties
            + struct.pack('<bH', 3, 0) + lenstr('')        # fragments: bind data v3, none, no fragment script
            + struct.pack('<H', 0))                        # no alias scripts
    # Start Game Enabled | Starts Enabled | Run Once (0x0111), as Fallout4.esm's start-game quests
    # (DialogueDiamondCity and the others): Start Game Enabled alone (0x0001) left the quest unstarted.
    dnam = struct.pack('<HBBfB3x', 0x0111, 0, 0, 0.0, 0)  # priority 0, type None
    body = (sub('EDID', zstr(edid)) + sub('VMAD', vmad) + sub('FULL', zstr(name))
            + sub('DNAM', dnam) + sub('NEXT', b'') + sub('ANAM', struct.pack('<I', 0)))
    return record('QUST', fid(local), body)


def glob(local, edid, value):
    body = sub('EDID', zstr(edid)) + sub('FNAM', b'f') + sub('FLTV', struct.pack('<f', value))
    return record('GLOB', fid(local), body)


def message(local, edid, title, text, buttons):
    body = sub('EDID', zstr(edid)) + sub('DESC', zstr(text))
    if title:
        body += sub('FULL', zstr(title))
    body += (sub('INAM', struct.pack('<I', 0)) + sub('DNAM', struct.pack('<I', 1)))  # message box
    for button in buttons:
        body += sub('ITXT', zstr(button))
    return record('MESG', fid(local), body)


def main(out):
    quests = [quest(0x800, 'FourAffinity', '4Affinity', 'FourAffinityQuest')]
    globs = [
        glob(0x801, 'FourAffinity_ThresholdOffer', 1),
        glob(0x802, 'FourAffinity_RomanceMode', 2),
        glob(0x803, 'FourAffinity_RomancedOnly', 0),
        glob(0x804, 'FourAffinity_AffinityReward', 0),
        glob(0x806, 'FourAffinity_SleepMode', 1),
        glob(0x808, 'FourAffinity_Female', 1),
        glob(0x809, 'FourAffinity_Male', 1),
    ]
    messages = [message(0x805, 'FourAffinity_Offer', '',
                        'Your companion lingers close, the conversation still hanging in the air.\n\nSpend some time together?',
                        ['Yes', 'Not now', 'Never with them'])]
    groups = [('GLOB', globs), ('MESG', messages), ('QUST', quests)]
    count = sum(len(r) for _, r in groups) + len(groups)
    header = record('TES4', 0, b''.join([
        sub('HEDR', struct.pack('<fII', 1.0, count, 0x80A)),
        sub('CNAM', zstr('4Stim')),
        sub('SNAM', zstr("4Stim's example mod for its Papyrus API: a companion's affinity talk or passed romance check leads to a 4Stim scene.")),
        sub('MAST', zstr('Fallout4.esm')),
        sub('DATA', bytes(8)),
    ]), flags=0x200)  # light plugin
    with open(out, 'wb') as f:
        f.write(header + b''.join(group(tag, recs) for tag, recs in groups))
    print(out, count - len(groups), 'records')


if __name__ == '__main__':
    main(sys.argv[1] if len(sys.argv) > 1 else PLUGIN)
