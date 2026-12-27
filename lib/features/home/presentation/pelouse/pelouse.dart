// La pelouse de l'accueil : dessinée en 3D dans le navigateur, une version
// simple et fixe ailleurs (tests) ou quand l'appareil refuse la 3D.
export 'pelouse_stub.dart' if (dart.library.js_interop) 'pelouse_web.dart';
