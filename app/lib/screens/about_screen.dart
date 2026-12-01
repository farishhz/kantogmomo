import 'package:flutter/material.dart';

import '../core/l10n.dart';
import '../core/theme.dart';
import '../core/widgets.dart';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(L10n.t('about.title'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 40),
        children: [
          SoftCard(
            padding: const EdgeInsets.all(22),
            radius: 18,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Image.asset(
                      'assets/momo/wink.webp',
                      width: 68,
                      height: 68,
                      fit: BoxFit.contain,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Kantong Momo',
                            style: context.theme.textTheme.displaySmall,
                          ),
                          const SizedBox(height: 3),
                          Row(
                            children: [
                              const Icon(Icons.circle,
                                  size: 7, color: Palette.crimson),
                              const SizedBox(width: 4),
                              const Icon(Icons.circle,
                                  size: 7, color: Palette.teal),
                              const SizedBox(width: 8),
                              Text(
                                'v1.0.0 • TransGood Clean Edition',
                                style: context.theme.textTheme.bodySmall?.copyWith(
                                  color: context.textSoft,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  'Kelola server, VPS, dan node Proxmox langsung dari ponsel — '
                  'monitoring live, layanan, Docker, SFTP, terminal SSH, dan asisten AI.',
                  style: context.theme.textTheme.bodyMedium?.copyWith(
                    color: context.textSoft,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          SoftCard(
            padding: const EdgeInsets.all(16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.verified_user_outlined,
                  color: context.text,
                  size: 20,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '100% Lokal & Privat',
                        style: context.theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Tanpa tracking SDK, tanpa iklan, tanpa backend pihak ketiga. '
                        'Seluruh kredensial SSH disimpan terenkripsi di Android Keystore.',
                        style: context.theme.textTheme.bodySmall?.copyWith(
                          color: context.textSoft,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          SoftCard(
            padding: const EdgeInsets.all(16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.dns_outlined,
                  color: context.text,
                  size: 20,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Siap untuk LAN, Tailscale & Publik',
                        style: context.theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Mendukung multi-server IP lokal maupun publik, pin host-key, '
                        'kunci Ed25519, perintah backup kustom, dan mode terang/gelap.',
                        style: context.theme.textTheme.bodySmall?.copyWith(
                          color: context.textSoft,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
