module game_settings;

// Player settings and their text-file persistence. Window changes are applied by app.d.

import std.file : exists, readText, write;
import std.string : indexOf, splitLines, strip;

enum SETTINGS_FILE = "settings.cfg";

enum WindowSize
{
    FIT_SCREEN,   // the biggest window that fits the monitor (grows or shrinks)
    ACTUAL        // the game's own size (1600 x 900), shrunk only if the monitor is smaller
}

struct GameSettings
{
    bool startFullscreen = false;                 // the game always starts windowed unless this is on
    WindowSize windowSize = WindowSize.FIT_SCREEN;
    int targetFps = 30;                           // 30 or 60
    bool showFps = false;
}

string serializeSettings(const GameSettings config)
{
    string text;
    text ~= "start_fullscreen=" ~ (config.startFullscreen ? "true" : "false") ~ "\n";
    text ~= "window_size=" ~ (config.windowSize == WindowSize.FIT_SCREEN ? "fit" : "actual") ~ "\n";
    text ~= "target_fps=" ~ (config.targetFps == 60 ? "60" : "30") ~ "\n";
    text ~= "show_fps=" ~ (config.showFps ? "true" : "false") ~ "\n";
    return text;
}

// Unknown or missing values keep their defaults.
GameSettings parseSettings(string text)
{
    GameSettings config;

    foreach (line; text.splitLines())
    {
        ptrdiff_t at = line.indexOf('=');
        if (at < 0)
            continue;

        string key = line[0 .. at].strip();
        string value = line[at + 1 .. $].strip();

        switch (key)
        {
            case "start_fullscreen":
                config.startFullscreen = (value == "true");
                break;

            case "window_size":
                if (value == "actual")
                    config.windowSize = WindowSize.ACTUAL;
                else if (value == "fit")
                    config.windowSize = WindowSize.FIT_SCREEN;
                break;

            case "target_fps":
                if (value == "60")
                    config.targetFps = 60;
                else if (value == "30")
                    config.targetFps = 30;
                break;

            case "show_fps":
                config.showFps = (value == "true");
                break;

            default:
                break;
        }
    }

    return config;
}

GameSettings loadSettings()
{
    try
    {
        if (exists(SETTINGS_FILE))
            return parseSettings(readText(SETTINGS_FILE));
    }
    catch (Exception)
    {
        // Unreadable file: fall through to the defaults.
    }

    return GameSettings.init;
}

void saveSettings(const GameSettings config)
{
    try
    {
        write(SETTINGS_FILE, serializeSettings(config));
    }
    catch (Exception)
    {
        // Read-only folder etc.: the settings just won't persist.
    }
}

unittest
{
    GameSettings defaults;
    assert(!defaults.startFullscreen);               // windowed by default
    assert(defaults.windowSize == WindowSize.FIT_SCREEN);
    assert(defaults.targetFps == 30);
    assert(!defaults.showFps);
}

unittest
{
    GameSettings config;
    config.startFullscreen = true;
    config.windowSize = WindowSize.ACTUAL;
    config.targetFps = 60;
    config.showFps = true;

    assert(parseSettings(serializeSettings(config)) == config);
}

unittest
{
    // Garbage and unknown keys fall back to the defaults.
    GameSettings parsed = parseSettings("window_size=banana\ntarget_fps=45\nwhatever\nunknown=1\n");
    assert(parsed == GameSettings.init);

    // Windows line endings and stray spaces are fine.
    GameSettings spaced = parseSettings("show_fps = true\r\ntarget_fps=60\r\n");
    assert(spaced.showFps);
    assert(spaced.targetFps == 60);
}
