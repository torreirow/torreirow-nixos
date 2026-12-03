# spogo: Spotify-CLI via de webcookies van je browser of OAuth (search, liken, playlists).
# Prebuilt release-binary: de Go-module vraagt toolchain 1.27.4 en bouwt alleen met de
# unstable-Go; de upstream linux_amd64-tarball is statisch en scheelt een grote build.
{ lib, stdenv, fetchurl, autoPatchelfHook }:

stdenv.mkDerivation rec {
  pname = "spogo";
  version = "0.13.2";

  src = fetchurl {
    url = "https://github.com/openclaw/spogo/releases/download/v${version}/spogo_${version}_linux_amd64.tar.gz";
    hash = "sha256-fgoKZWRBue9ghxuhlHn4ZQdOaCuCAHXmgALnr1RX6vE=";
  };

  nativeBuildInputs = [ autoPatchelfHook ];
  strictDeps = true;

  # De tarball heeft geen top-level map (alleen ./spogo), dus niet uitpakken maar
  # het bestand direct uit de archive installeren.
  dontUnpack = true;

  installPhase = ''
    runHook preInstall
    install -Dm755 <(tar -xzOf $src ./spogo) $out/bin/spogo
    runHook postInstall
  '';

  meta = {
    description = "Spotify CLI for search, playback, library and playlist management";
    homepage = "https://github.com/openclaw/spogo";
    license = lib.licenses.mit;
    mainProgram = "spogo";
    platforms = [ "x86_64-linux" ];
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
}
