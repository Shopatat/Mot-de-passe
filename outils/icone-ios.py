# Icône 1024 px de l'appli iPhone, tirée de icons/icon-512.png (le dessin du jeu).
# iOS arrondit lui-même les coins : on remplit les coins sombres hors du cadre chromé
# avec le chrome de la même ligne, pour qu'aucun point noir ne reste dans l'arrondi d'iOS.
# Usage : python3 outils/icone-ios.py
from PIL import Image
import numpy as np

src = Image.open("icons/icon-512.png").convert("RGB")
a = np.asarray(src).astype(np.int16).copy()
h, w, _ = a.shape
fond = np.array([3, 4, 5])
for y in range(h):
    ref = a[y, 0] if np.abs(a[y, 0] - fond).sum() > 30 else None
    if ref is None:  # ligne d'un coin : prendre le chrome de la ligne la plus proche du milieu qui en a
        for dy in range(1, h):
            yy = y + dy if y < h // 2 else y - dy
            if np.abs(a[yy, 0] - fond).sum() > 30:
                ref = a[yy, 0]
                break
    for xs in (range(0, w // 2), range(w - 1, w // 2, -1)):
        for x in xs:
            if np.abs(a[y, x] - fond).sum() > 30:
                break
            a[y, x] = ref
out = Image.fromarray(a.clip(0, 255).astype(np.uint8)).resize((1024, 1024), Image.LANCZOS)
out.save("appli-ios/ios/App/App/Assets.xcassets/AppIcon.appiconset/AppIcon-512@2x.png")
print("icône écrite")
