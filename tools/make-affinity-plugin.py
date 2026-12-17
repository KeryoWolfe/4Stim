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
  80A-811 GLOB FourAffinity_Choice1..8   1 while that row of the chooser shows a companion, 2 picked
  812 MESG FourAffinity_Choose           "Who joins you?": [  ] / [X] <Alias=ChoiceN> per companion, Start, Nobody;
                                         owner quest 813, a name's buttons shown by its global (1 / 2)
  813 QUST FourAffinity_Chooser          no script, not start-game-enabled: aliases Choice1..8
                                         (optional), filled by the script for the chooser's names
  814 GLOB FourAffinity_Picked           how many the chooser has picked (Start shows above 0)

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


def chooser_quest(local, edid, aliases):
    """A quest with optional reference aliases the script fills (ForceRefTo) for a
    message's <Alias=...> text, started and stopped around it."""
    dnam = struct.pack('<HBBfB3x', 0x0000, 0, 0, 0.0, 0)  # not start-game-enabled
    body = sub('EDID', zstr(edid)) + sub('DNAM', dnam) + sub('NEXT', b'') + sub('ANAM', struct.pack('<I', len(aliases)))
    for i, name in enumerate(aliases):
        body += (sub('ALST', struct.pack('<I', i)) + sub('ALID', zstr(name))
                 # Optional | Stores Text (needed for its name in <Alias=...>; without it the
                 # buttons came out blank in game) | Allow Reserved (companions sit in
                 # Followers' reserving aliases)
                 + sub('FNAM', struct.pack('<I', 0x0002 | 0x0100 | 0x0200))
                 + sub('ALED', b''))
    return record('QUST', fid(local), body)


def condition_global(global_local, value, op=0):
    """CTDA: GetGlobalValue(global) <op> value (function 74, run on subject). op is the
    comparison in the type byte's top three bits: 0 ==, 1 !=, 2 >, 3 >=, 4 <, 5 <=."""
    return sub('CTDA', struct.pack('<B3xfH2xIIIIi', op << 5, float(value), 74, fid(global_local), 0, 0, 0, -1))


def glob(local, edid, value):
    body = sub('EDID', zstr(edid)) + sub('FNAM', b'f') + sub('FLTV', struct.pack('<f', value))
    return record('GLOB', fid(local), body)


def message(local, edid, title, text, buttons, owner=None):
    """buttons: text, or (text, [condition subrecords])."""
    body = sub('EDID', zstr(edid)) + sub('DESC', zstr(text))
    if title:
        body += sub('FULL', zstr(title))
    body += sub('INAM', struct.pack('<I', 0))
    if owner:
        body += sub('QNAM', struct.pack('<I', fid(owner)))  # owner quest: its aliases fill <Alias=...>
    body += sub('DNAM', struct.pack('<I', 1))  # message box
    for button in buttons:
        text_, conditions = (button, []) if isinstance(button, str) else button
        body += sub('ITXT', zstr(text_)) + b''.join(conditions)
    return record('MESG', fid(local), body)


def main(out):
    choices = ['Choice%d' % n for n in range(1, 9)]
    quests = [quest(0x800, 'FourAffinity', '4Affinity', 'FourAffinityQuest'),
              chooser_quest(0x813, 'FourAffinity_Chooser', choices)]
    globs = [
        glob(0x801, 'FourAffinity_ThresholdOffer', 1),
        glob(0x802, 'FourAffinity_RomanceMode', 2),
        glob(0x803, 'FourAffinity_RomancedOnly', 0),
        glob(0x804, 'FourAffinity_AffinityReward', 0),
        glob(0x806, 'FourAffinity_SleepMode', 1),
        glob(0x808, 'FourAffinity_Female', 1),
        glob(0x809, 'FourAffinity_Male', 1),
    ] + [glob(0x80A + n, 'FourAffinity_Choice%d' % (n + 1), 0) for n in range(8)] + [
        glob(0x814, 'FourAffinity_Picked', 0),
    ]
    messages = [message(0x805, 'FourAffinity_Offer', '',
                        'Your companion lingers close, the conversation still hanging in the air.\n\nSpend some time together?',
                        ['Yes', 'Not now', 'Never with them']),
                # Pick one or more: a name toggles its [X] and the box comes back; Start
                # shows once someone is picked. Slot n's buttons are 2n (not picked,
                # its global 1) and 2n+1 (picked, 2); Start 16, Nobody 17.
                message(0x812, 'FourAffinity_Choose', '',
                        'You wake up. More than one of your companions wants to join you.\n\n'
                        'Who joins you? Pick one or more, then Start.\n\n'
                        # The names again in the text, in the buttons' order: in game the buttons'
                        # <Alias=...> came out blank (12-16) even with Stores Text; if the text
                        # shows them, buttons don't take text replacement.
                        + '\n'.join('<Alias=Choice%d>' % n for n in range(1, 9)),
                        [b for n in range(8) for b in (
                            ('[  ] <Alias=Choice%d>' % (n + 1), [condition_global(0x80A + n, 1)]),
                            ('[X] <Alias=Choice%d>' % (n + 1), [condition_global(0x80A + n, 2)]))]
                        + [('Start', [condition_global(0x814, 0, op=1)]), 'Nobody'],
                        owner=0x813)]
    groups = [('GLOB', globs), ('MESG', messages), ('QUST', quests)]
    count = sum(len(r) for _, r in groups) + len(groups)
    header = record('TES4', 0, b''.join([
        sub('HEDR', struct.pack('<fII', 1.0, count, 0x815)),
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
