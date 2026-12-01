import 'package:url_launcher/url_launcher.dart';

/// Same contact as the landing (footer and FAQ).
const supportWhatsApp = '51941163771';
const supportEmail = 'contacto@nexusdv.pe';

/// Opens WhatsApp with [text] ready to send, to [phone] (with country code) or,
/// without one, letting the user pick the chat. False if WhatsApp couldn't open.
Future<bool> openWhatsApp(String text, {String? phone}) {
  final uri = Uri.parse('https://wa.me/${phone ?? ''}?text=${Uri.encodeComponent(text)}');
  return launchUrl(uri, mode: LaunchMode.externalApplication);
}

/// Message to Lumo support. Negocio clients are tagged so they're answered first.
String supportMessage({required bool priority, String? email, String? business}) {
  final who = [?business, ?email].join(' · ');
  return [
    if (priority) '[Soporte prioritario · Plan Negocio]',
    'Hola, uso Lumo${who.isEmpty ? '' : ' ($who)'}.',
    'Necesito ayuda con: ',
  ].join('\n');
}
