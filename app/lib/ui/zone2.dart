import 'package:eiscp/eiscp.dart';
import 'package:material_ui/material_ui.dart';

import '../controller.dart';
import 'widgets.dart';

class Zone2Page extends StatelessWidget {
  final ReceiverController c;
  const Zone2Page({super.key, required this.c});

  @override
  Widget build(BuildContext context) {
    final s = c.state;
    final ok = c.connected;
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 8),
      children: [
        SectionCard(
          title: 'Zone 2',
          child: VolumeControl(
            power: s.z2Power,
            volume: s.z2Volume,
            muted: s.z2Muted,
            cap: c.settings.volumeCap,
            enabled: ok,
            onPower: c.z2SetPower,
            onVolume: c.z2SetVolume,
            onMute: c.z2ToggleMute,
            onUp: () => c.send(Cmd.z2VolumeUp),
            onDown: () => c.send(Cmd.z2VolumeDown),
          ),
        ),
        SectionCard(
          title: 'Zone 2 input',
          trailing: Text(s.z2Input == null ? '—' : labelFor(zone2Inputs, s.z2Input!)),
          child: ChoiceGrid(
            choices: zone2Inputs,
            selected: s.z2Input,
            enabled: ok,
            onSelect: c.z2Input,
          ),
        ),
        const Padding(
          padding: EdgeInsets.all(16),
          child: Text(
            'Zone 2 volume only works when Zone 2 uses the powered speaker '
            'terminals or variable line out (set in the receiver\'s Speaker Setup).',
            style: TextStyle(fontSize: 12),
          ),
        ),
      ],
    );
  }
}
