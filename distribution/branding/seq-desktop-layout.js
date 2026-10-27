// Initialize only a new Plasma layout; later user changes are left to Plasma.
loadTemplate("org.kde.plasma.desktop.defaultPanel");
var desktopsArray = desktopsForActivity(currentActivity());
for (var index = 0; index < desktopsArray.length; index++) {
    var desktop = desktopsArray[index];
    desktop.wallpaperPlugin = "org.kde.image";
    desktop.currentConfigGroup = ["Wallpaper", "org.kde.image", "General"];
    desktop.writeConfig("Image", "file:///usr/share/wallpapers/SeqLinux/contents/images/3840x2160.png");
}
