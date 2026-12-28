# Use alongside the realm's basic template profile. Networking is set by the realm.
{ pkgs, ... }:
{
  environment.systemPackages = with pkgs; [
    wordcraft
    gridcraft
    deckcraft
    pdfcraft
    nautilus
    brave
  ];
}
