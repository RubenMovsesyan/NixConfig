# Time zone, language and keyboard layout.
{ ... }:

{
  time.timeZone = "America/Los_Angeles";
  i18n.defaultLocale = "en_US.UTF-8";

  # US QWERTY, on the text console and in graphical sessions.
  console.keyMap = "us";
  services.xserver.xkb.layout = "us";
}
