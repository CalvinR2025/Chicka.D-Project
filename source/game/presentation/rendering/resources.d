module resources;

// Loads and releases fonts and icons used by the UI.

import raylib;
import icons;
import std.string : toStringz;

// Resolve resource paths relative to the working directory.
private enum RESOURCE_DIR = "source/resources/";

struct GameResources
{
    Font menuFont;              // Bungee: titles and the main menu
    Font gameFont;              // Comic Neue: the game screens
    IconSet icons;

    bool menuFontLoaded;        // false = raylib's default font is standing in
    bool gameFontLoaded;
}

GameResources loadResources()
{
    GameResources res;
    res.menuFont = loadFont("fonts/Bungee/Bungee-Regular.ttf", 64, res.menuFontLoaded);
    res.gameFont = loadFont("fonts/Comic_Neue/ComicNeue-Regular.ttf", 40, res.gameFontLoaded);
    res.icons = loadIcons(RESOURCE_DIR ~ "icons/");
    return res;
}

void unloadResources(ref GameResources res)
{
    // Only unload fonts that this program loaded, never raylib's default font.
    if (res.menuFontLoaded)
        UnloadFont(res.menuFont);

    if (res.gameFontLoaded)
        UnloadFont(res.gameFont);

    unloadIcons(res.icons);
}

// Loads a font, or falls back to raylib's default font if the file is missing.
private Font loadFont(string relativePath, int size, out bool loaded)
{
    Font font = LoadFontEx((RESOURCE_DIR ~ relativePath).toStringz, size, null, 0);

    loaded = font.texture.id != 0;
    if (loaded)
        SetTextureFilter(font.texture, TextureFilter.TEXTURE_FILTER_BILINEAR);
    else
        font = GetFontDefault();

    return font;
}
