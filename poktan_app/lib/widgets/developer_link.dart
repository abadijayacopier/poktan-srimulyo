import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

/// Link lokasi / website developer (Supriyanto Abadi Jaya).
class DeveloperLink extends StatelessWidget {
  static const String url = 'https://abadijayacopier.vercel.app/';
  const DeveloperLink({super.key});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
      child: const Padding(
        padding: EdgeInsets.symmetric(vertical: 4, horizontal: 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.location_on, size: 13, color: Colors.redAccent),
            SizedBox(width: 3),
            Text('Lokasi: abadijayacopier.vercel.app',
                style: TextStyle(fontSize: 10.5, color: Colors.blue, decoration: TextDecoration.underline)),
          ],
        ),
      ),
    );
  }
}
