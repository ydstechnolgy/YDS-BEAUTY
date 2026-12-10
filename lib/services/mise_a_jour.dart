import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

import '../config.dart';

/// Au démarrage, vérifie si une version plus récente est publiée sur GitHub
/// et propose de la télécharger. Une seule vérification par ouverture de l'appli.
class MiseAJour {
  static const _depot = 'ydstechnolgy/YDS-BEAUTY';
  static bool _verifiee = false;

  static Future<void> verifier(BuildContext context) async {
    if (_verifiee || kIsWeb || NacreaConfig.appVersion.isEmpty) return;
    _verifiee = true;
    final local = _numero(NacreaConfig.appVersion);
    final fichier = _fichierPlateforme();
    if (local == null || fichier == null) return;
    try {
      final reponse = await http
          .get(
            Uri.parse('https://api.github.com/repos/$_depot/releases/latest'),
            headers: {'Accept': 'application/vnd.github+json'},
          )
          .timeout(const Duration(seconds: 8));
      if (reponse.statusCode != 200) return;
      final donnees = jsonDecode(reponse.body) as Map<String, dynamic>;
      final tag = donnees['tag_name'] as String? ?? '';
      final distant = _numero(tag);
      if (distant == null || distant <= local || !context.mounted) return;
      final lien = 'https://github.com/$_depot/releases/latest/download/$fichier';
      final version = tag.replaceFirst('v', '');
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Mise à jour disponible'),
          content: Text(
            'La version $version de YDS Beauty est disponible.\n\n'
            'Cliquez sur « Mettre à jour » : le fichier se télécharge. '
            'Ouvrez-le ensuite pour installer la nouvelle version.',
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Plus tard')),
            FilledButton(
              onPressed: () {
                launchUrl(Uri.parse(lien), mode: LaunchMode.externalApplication);
                Navigator.of(ctx).pop();
              },
              child: const Text('Mettre à jour'),
            ),
          ],
        ),
      );
    } catch (_) {
      // Pas de connexion ou GitHub indisponible : on ne dérange pas la patronne.
    }
  }

  /// Numéro de build à partir de « 1.0.N » ou « v1.0.N ».
  static int? _numero(String version) {
    final m = RegExp(r'1\.0\.(\d+)').firstMatch(version);
    return m == null ? null : int.tryParse(m.group(1)!);
  }

  static String? _fichierPlateforme() {
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return 'yds-beauty.apk';
      case TargetPlatform.windows:
        return 'YDS-Beauty-Installation.exe';
      default:
        return null;
    }
  }
}
