// Vérification anti-robot (Cloudflare Turnstile) du formulaire d'inscription :
// un vrai champ dans le navigateur, rien ailleurs (tests).
export 'captcha_field_stub.dart'
    if (dart.library.js_interop) 'captcha_field_web.dart';
