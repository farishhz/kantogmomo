import 'package:flutter/material.dart';

import '../core/theme.dart';
import 'docker_screen.dart';
import 'proxmox_screen.dart';
import 'services_screen.dart';
import 'web_apps_screen.dart';

/// Pusat Kontrol Infrastruktur Kantong Momo:
/// Menyatukan Layanan (`systemd`), Docker, Web Apps, dan Proxmox VE dalam
/// satu ruang kerja bersih dengan sub-tab garis bawah minimalis.
class ControlHubScreen extends StatefulWidget {
  const ControlHubScreen({super.key, this.initialSubTab = 0});

  final int initialSubTab;

  @override
  State<ControlHubScreen> createState() => _ControlHubScreenState();
}

class _ControlHubScreenState extends State<ControlHubScreen> {
  static const _labels = ['Layanan', 'Docker', 'Web', 'Proxmox'];
  late int _subIndex;
  late final Set<int> _mounted;
  final List<Widget?> _pages = List<Widget?>.filled(4, null);

  @override
  void initState() {
    super.initState();
    _subIndex = widget.initialSubTab.clamp(0, 3);
    _mounted = {_subIndex};
    _ensure(_subIndex);
  }

  void _ensure(int idx) {
    _mounted.add(idx);
    _pages[idx] ??= switch (idx) {
      0 => const ServicesScreen(),
      1 => const DockerScreen(),
      2 => const WebAppsScreen(),
      _ => const ProxmoxScreen(),
    };
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 0),
          decoration: BoxDecoration(
            color: context.surface,
            border: Border(bottom: BorderSide(color: context.border)),
          ),
          child: Row(
            children: [
              for (var i = 0; i < _labels.length; i++)
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      if (i == _subIndex) return;
                      setState(() {
                        _subIndex = i;
                        _ensure(i);
                      });
                    },
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          child: Text(
                            _labels[i],
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: i == _subIndex
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: i == _subIndex
                                  ? context.text
                                  : context.textSoft,
                            ),
                          ),
                        ),
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          height: 2,
                          width: i == _subIndex ? 28 : 0,
                          color: context.text,
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: IndexedStack(
            index: _subIndex,
            children: List<Widget>.generate(
              4,
              (i) => _mounted.contains(i)
                  ? _pages[i]!
                  : const SizedBox.shrink(),
            ),
          ),
        ),
      ],
    );
  }
}
