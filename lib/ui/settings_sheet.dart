import 'package:flutter/material.dart';

import '../app_state.dart';
import '../audio/sound_service.dart';

/// Volumes, vibração, movimento reduzido e apagar progresso.
class SettingsSheet extends StatelessWidget {
  const SettingsSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final s = app.settings;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Configurações', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
            const SizedBox(height: 12),
            _VolumeRow(
              icon: Icons.music_note_rounded,
              label: 'Música',
              value: s.musicVolume,
              onChanged: (v) => app.updateSettings(s.copyWith(musicVolume: v), persist: false),
              onChangeEnd: (v) => app.updateSettings(app.settings.copyWith(musicVolume: v)),
            ),
            _VolumeRow(
              icon: Icons.volume_up_rounded,
              label: 'Efeitos',
              value: s.sfxVolume,
              onChanged: (v) => app.updateSettings(s.copyWith(sfxVolume: v), persist: false),
              onChangeEnd: (v) {
                app.updateSettings(app.settings.copyWith(sfxVolume: v));
                app.sound.play(Sfx.correct, step: 2);
              },
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Reduzir movimento'),
              subtitle: const Text('Sem tremor, partículas nem cidade animada'),
              value: s.reduceMotion,
              onChanged: (v) => app.updateSettings(s.copyWith(reduceMotion: v)),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Vibração'),
              value: s.haptics,
              onChanged: (v) => app.updateSettings(s.copyWith(haptics: v)),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(foregroundColor: const Color(0xFFB3261E)),
              icon: const Icon(Icons.delete_outline_rounded),
              label: const Text('Apagar progresso'),
              onPressed: () async {
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('Apagar progresso?'),
                    content: const Text('A cidade e o arco-íris voltam a ficar cinza. Isso não pode ser desfeito.'),
                    actions: [
                      TextButton(autofocus: true, onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
                      TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Apagar')),
                    ],
                  ),
                );
                if (ok == true) {
                  await app.resetProgress();
                  if (context.mounted) Navigator.pop(context);
                }
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _VolumeRow extends StatelessWidget {
  const _VolumeRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.onChanged,
    required this.onChangeEnd,
  });

  final IconData icon;
  final String label;
  final double value;
  final ValueChanged<double> onChanged;
  final ValueChanged<double> onChangeEnd;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Icon(icon),
          const SizedBox(width: 8),
          SizedBox(width: 64, child: Text(label, style: const TextStyle(fontSize: 16))),
          Expanded(
            child: Slider(
              value: value,
              label: '${(value * 100).round()}%',
              divisions: 20,
              onChanged: onChanged,
              onChangeEnd: onChangeEnd,
            ),
          ),
        ],
      );
}
