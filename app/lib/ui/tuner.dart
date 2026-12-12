import 'package:eiscp/eiscp.dart';
import 'package:material_ui/material_ui.dart';

import '../controller.dart';
import 'widgets.dart';

class TunerPage extends StatelessWidget {
  final ReceiverController c;
  const TunerPage({super.key, required this.c});

  Future<void> _direct(BuildContext context) async {
    final ctl = TextEditingController();
    final isAm = c.state.input == '25';
    final value = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isAm ? 'AM frequency (kHz)' : 'FM frequency (MHz)'),
        content: TextField(
          controller: ctl,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(hintText: isAm ? '1080' : '98.5'),
          onSubmitted: (v) => Navigator.pop(ctx, v),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, ctl.text), child: const Text('Tune')),
        ],
      ),
    );
    if (value == null) return;
    final n = double.tryParse(value.replaceAll(',', '.'));
    if (n == null) return;
    c.send(isAm ? Cmd.tuneAm(n.round()) : Cmd.tuneFm(n));
  }

  @override
  Widget build(BuildContext context) {
    final s = c.state;
    final ok = c.connected && s.power == true;
    final t = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 8),
      children: [
        SectionCard(
          child: Column(children: [
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: '24', label: Text('FM')),
                ButtonSegment(value: '25', label: Text('AM')),
              ],
              selected: {if (s.input == '24' || s.input == '25') s.input!},
              emptySelectionAllowed: true,
              onSelectionChanged: c.connected ? (v) => c.selectInput(v.first) : null,
            ),
            const SizedBox(height: 16),
            Text(s.isTuner ? (s.frequencyLabel ?? '—') : 'Tuner not selected',
                style: t.displaySmall),
            if (s.isTuner && s.preset != null && s.preset! > 0)
              Text('Preset ${s.preset}', style: t.titleMedium),
            const SizedBox(height: 16),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              IconButton.outlined(
                tooltip: 'Tune down',
                onPressed: ok && s.isTuner ? () => c.send(Cmd.tuneDown) : null,
                icon: const Icon(Icons.chevron_left),
              ),
              const SizedBox(width: 8),
              FilledButton.tonal(
                onPressed: ok && s.isTuner ? () => _direct(context) : null,
                child: const Text('Enter frequency'),
              ),
              const SizedBox(width: 8),
              IconButton.outlined(
                tooltip: 'Tune up',
                onPressed: ok && s.isTuner ? () => c.send(Cmd.tuneUp) : null,
                icon: const Icon(Icons.chevron_right),
              ),
            ]),
          ]),
        ),
        SectionCard(
          title: 'Presets',
          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
            IconButton(
              tooltip: 'Previous preset',
              onPressed: ok ? () => c.send(Cmd.presetDown) : null,
              icon: const Icon(Icons.skip_previous),
            ),
            IconButton(
              tooltip: 'Next preset',
              onPressed: ok ? () => c.send(Cmd.presetUp) : null,
              icon: const Icon(Icons.skip_next),
            ),
          ]),
          child: Wrap(spacing: 8, runSpacing: 8, children: [
            for (var i = 1; i <= 40; i++)
              SizedBox(
                width: 56,
                child: ChoiceChip(
                  label: Center(child: Text('$i')),
                  selected: s.isTuner && s.preset == i,
                  onSelected: ok
                      ? (_) {
                          if (!s.isTuner) c.selectInput('24');
                          c.send(Cmd.preset(i));
                        }
                      : null,
                ),
              ),
          ]),
        ),
      ],
    );
  }
}
