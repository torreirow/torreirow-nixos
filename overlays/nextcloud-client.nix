# nextcloud-client 35.0.3 (nixpkgs 26.11) bouwt niet tegen qtbase 6.12.1:
#   src/gui/tray/asyncimageresponse.cpp:81: invalid use of incomplete type 'class QFileInfo'
# Qt 6.12 haalt QFileInfo niet meer transitief binnen via <QFileIconProvider>; de ontbrekende
# include toevoegen is genoeg. Gebruikt door lobos (HM, GUI-wrapper) en mpenzi (systemPackages).
# Verwijderen zodra nixpkgs' nextcloud-client weer bouwt (unstable 35.0.4 doet dat al, 2026-12-09).
final: prev: {
  nextcloud-client = prev.nextcloud-client.overrideAttrs (old: {
    postPatch = (old.postPatch or "") + ''
      sed -i '1i #include <QFileInfo>' src/gui/tray/asyncimageresponse.cpp
    '';
  });
}
