import 'package:eiscp/eiscp.dart';
import 'package:material_ui/material_ui.dart';

class SectionCard extends StatelessWidget {
  final String? title;
  final Widget child;
  final Widget? trailing;
  const SectionCard({super.key, this.title, required this.child, this.trailing});

  @override
  Widget build(BuildContext context) => Card(
        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (title != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(children: [
                  Expanded(child: Text(title!, style: Theme.of(context).textTheme.titleMedium)),
                  ?trailing,
                ]),
              ),
            child,
          ]),
        ),
      );
}

/// Power button + volume slider + mute, shared by the main zone and Zone 2.
class VolumeControl extends StatelessWidget {
  final bool? power;
  final int? volume;
  final bool? muted;
  final int cap;
  final bool enabled;
  final ValueChanged<bool> onPower;
  final ValueChanged<int> onVolume;
  final VoidCallback onMute;
  final VoidCallback? onUp;
  final VoidCallback? onDown;

  const VolumeControl({
    super.key,
    required this.power,
    required this.volume,
    required this.muted,
    required this.cap,
    required this.enabled,
    required this.onPower,
    required this.onVolume,
    required this.onMute,
    this.onUp,
    this.onDown,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final on = power == true;
    final v = (volume ?? 0).clamp(0, cap);
    return Column(children: [
      Row(children: [
        IconButton.filled(
          iconSize: 36,
          style: IconButton.styleFrom(
            backgroundColor: on ? scheme.primary : scheme.surfaceContainerHighest,
            foregroundColor: on ? scheme.onPrimary : scheme.onSurfaceVariant,
          ),
          tooltip: on ? 'Turn off' : 'Turn on',
          onPressed: enabled ? () => onPower(!on) : null,
          icon: const Icon(Icons.power_settings_new),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(power == null ? '—' : (on ? 'On' : 'Standby'),
                style: Theme.of(context).textTheme.titleLarge),
            Text(volume == null ? 'Volume —' : 'Volume $v${muted == true ? '  (muted)' : ''}',
                style: Theme.of(context).textTheme.bodyMedium),
          ]),
        ),
        Text('${volume ?? '–'}', style: Theme.of(context).textTheme.displaySmall),
      ]),
      const SizedBox(height: 8),
      Row(children: [
        IconButton(
          tooltip: muted == true ? 'Unmute' : 'Mute',
          onPressed: enabled && on ? onMute : null,
          icon: Icon(muted == true ? Icons.volume_off : Icons.volume_up),
          color: muted == true ? scheme.error : null,
        ),
        if (onDown != null)
          IconButton(onPressed: enabled && on ? onDown : null, icon: const Icon(Icons.remove)),
        Expanded(
          child: Slider(
            value: v.toDouble(),
            max: cap.toDouble(),
            divisions: cap,
            label: '$v',
            onChanged: enabled && on ? (x) => onVolume(x.round()) : null,
          ),
        ),
        if (onUp != null)
          IconButton(onPressed: enabled && on ? onUp : null, icon: const Icon(Icons.add)),
      ]),
    ]);
  }
}

/// Grid of selectable chips (inputs, listening modes).
class ChoiceGrid extends StatelessWidget {
  final List<Choice> choices;
  final String? selected;
  final bool enabled;
  final ValueChanged<String> onSelect;
  const ChoiceGrid({
    super.key,
    required this.choices,
    required this.selected,
    required this.enabled,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) => Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final c in choices)
            ChoiceChip(
              label: Text(c.label),
              selected: c.code == selected,
              onSelected: enabled ? (_) => onSelect(c.code) : null,
            ),
        ],
      );
}
