#!/bin/bash
# Monta o Hiperion Suporte do Linux num arquivo unico, que abre sem instalar.
# Uso: montar-appimage.sh <pacote.deb> <libxdo.so.3> <saida.AppImage>
set -euo pipefail
deb=$(realpath "$1"); xdo=$(realpath "$2"); saida=$(realpath -m "$3")
marca=$(dirname "$(realpath "$0")"); nome=hiperionsuporte
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT

dpkg-deb -x "$deb" "$tmp/deb"
mv "$tmp/deb/usr/share/$nome" "$tmp/AppDir"
rm -rf "$tmp/AppDir/files"
# nem toda distro traz a libxdo, que faz o teclado e o mouse funcionarem
cp -L "$xdo" "$tmp/AppDir/lib/libxdo.so.3"
cat "$marca/arte/LICENCA.txt" "$marca/../../LICENCE" > "$tmp/AppDir/LICENCA.txt"
cp "$marca/arte/icone-suporte.png" "$tmp/AppDir/$nome.png"
cat > "$tmp/AppDir/$nome.desktop" <<EOF
[Desktop Entry]
Type=Application
Name=Hiperion Suporte
Exec=$nome
Icon=$nome
Categories=Network;
EOF
cat > "$tmp/AppDir/AppRun" <<EOF
#!/bin/sh
aqui=\$(dirname "\$(readlink -f "\$0")")
export LD_LIBRARY_PATH="\$aqui/lib\${LD_LIBRARY_PATH:+:\$LD_LIBRARY_PATH}"
exec "\$aqui/$nome" "\$@"
EOF
chmod +x "$tmp/AppDir/AppRun"

cd "$tmp"
curl -fsSL -o ferramenta https://github.com/AppImage/appimagetool/releases/download/1.9.1/appimagetool-x86_64.AppImage
curl -fsSL -o runtime https://github.com/AppImage/type2-runtime/releases/download/20251108/runtime-x86_64
sha256sum -c <<EOF
ed4ce84f0d9caff66f50bcca6ff6f35aae54ce8135408b3fa33abfc3cb384eb0  ferramenta
2fca8b443c92510f1483a883f60061ad09b46b978b2631c807cd873a47ec260d  runtime
EOF
chmod +x ferramenta
ARCH=x86_64 ./ferramenta --appimage-extract-and-run --no-appstream --runtime-file runtime AppDir "$saida"
