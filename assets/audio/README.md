# Musique du bilan de saison

`wrapped.mp3` est jouée en boucle en fond du bilan de saison.

## Origine et droits

La piste est **entièrement synthétisée par un programme** (`tool/generate_wrapped_music.py`) :
aucun échantillon, aucune boucle ni aucun morceau existant n'est utilisé. Elle
appartient donc au projet et peut être utilisée commercialement sans licence ni
mention.

Pour la régénérer :

```
python3 tool/generate_wrapped_music.py
ffmpeg -i wrapped.wav -codec:a libmp3lame -b:a 128k assets/audio/wrapped.mp3
```

Contraintes : boucler proprement, durée d'une minute environ (64 s, 120 BPM),
moins de deux mégaoctets.

## Piste d'AS Grinta

`as_grinta.mp3` (« L'esprit Niania Niania ») est la musique du récap d'AS Grinta,
jouée à partir de 0:34 du morceau d'origine (les 34 premières secondes sont coupées dans le fichier, la boucle repart donc aussi de là ; le club est reconnu à son nom). Morceau créé par le
responsable du club avec Suno, coupé et converti en MP3 128 kb/s (l'original m4a contenait de l'Opus, que
l'iPhone ne lit pas). Ses droits d'utilisation dépendent des conditions de l'abonnement Suno utilisé
pour le générer (à garder sous la main si le club passe en usage commercial).
