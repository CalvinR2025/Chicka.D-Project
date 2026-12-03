import raylib;
import audio;
import main_menu;
import game_logic;
import game_screen;
import game_screen_state;
import game_settings;
import settings_screen;
import display;
import resources;
import menu_background;
import colors : UI_BLACK;

enum Screen
{
    MAIN_MENU,
    GAME,
    SETTINGS
}

int main()
{
    // Check the raylib binding version.
    validateRaylibBinding();

    // Load saved settings or defaults.
    GameSettings config = loadSettings();

    // Create the window before loading textures and fonts.
    SetConfigFlags(ConfigFlags.FLAG_WINDOW_RESIZABLE);
    InitWindow(VIRTUAL_WIDTH, VIRTUAL_HEIGHT, "ChickaD_Engine");
    SetWindowMinSize(700, 450);

    // Audio files are optional.
    initializeAudio();
    playMainMenuMusic();

    // The game screen uses Esc for its pause menu; outside the game it navigates back or exits.
    SetExitKey(KeyboardKey.KEY_NULL);

    // Apply the saved window size, then restore fullscreen if requested.
    applyWindowSize(config.windowSize);
    if (config.startFullscreen)
        toggleFullscreenMode();

    // Load graphics after window creation; release them before closing it.
    GameResources res = loadResources();
    initializeMenuBackground();

    RenderTexture2D screenTarget = LoadRenderTexture(VIRTUAL_WIDTH, VIRTUAL_HEIGHT);

    SetTargetFPS(config.targetFps);

    Screen currentScreen = Screen.MAIN_MENU;
    Screen screenBeforeSettings = Screen.MAIN_MENU;
    bool running = true;

    // Apply pending resize requests after leaving fullscreen.
    bool resizeWhenWindowed = false;

    // All game data lives here; the UI draws it and game_logic changes it.
    GameState gameState;
    newGame(gameState);

    // Game-screen UI state.
    GameScreenState gameUi;

    // Main loop.
    while (running && !WindowShouldClose())
    {
        updateAudio();
        // F11/Alt+Enter remains a keyboard shortcut; the visible fullscreen control is in Pause.
        bool altEnter = (IsKeyDown(KeyboardKey.KEY_LEFT_ALT) || IsKeyDown(KeyboardKey.KEY_RIGHT_ALT))
                        && IsKeyPressed(KeyboardKey.KEY_ENTER);
        bool toggleFullscreenNow = IsKeyPressed(KeyboardKey.KEY_F11) || altEnter;

        if (IsKeyPressed(KeyboardKey.KEY_ESCAPE))
        {
            if (IsWindowFullscreen())
                toggleFullscreenNow = true;
            else if (currentScreen == Screen.SETTINGS)
                currentScreen = screenBeforeSettings;
            else if (currentScreen != Screen.GAME)
                running = false;
        }

        // Apply windowed resize requests between frames.
        if (resizeWhenWindowed && !IsWindowFullscreen())
        {
            applyWindowSize(config.windowSize);
            resizeWhenWindowed = false;
        }

        // Draw and read input in the 1600 x 900 virtual coordinate space.
        Viewport viewport = computeViewport();
        applyViewport(viewport);

        BeginDrawing();
        ClearBackground(Colors.BLACK);
        BeginTextureMode(screenTarget);
        ClearBackground(UI_BLACK);

        switch (currentScreen)
        {
            case Screen.MAIN_MENU:
            {
                final switch (drawMainMenu(res.menuFont))
                {
                    case MenuAction.PLAY:
                        currentScreen = Screen.GAME;
                        playBackgroundMusic();
                        break;
                    case MenuAction.SETTINGS:
                        screenBeforeSettings = Screen.MAIN_MENU;
                        currentScreen = Screen.SETTINGS;
                        break;
                    case MenuAction.EXIT:
                        running = false;
                        break;
                    case MenuAction.NONE:
                        break;
                }
                break;
            }

            case Screen.GAME:
            {
                final switch (drawGameScreen(gameState, gameUi, res.gameFont, res.icons))
                {
                    case GameScreenAction.BACK_TO_MENU:
                        currentScreen = Screen.MAIN_MENU;
                        playMainMenuMusic();
                        break;
                    case GameScreenAction.OPEN_SETTINGS:
                        screenBeforeSettings = Screen.GAME;
                        currentScreen = Screen.SETTINGS;
                        break;
                    case GameScreenAction.TOGGLE_FULLSCREEN:
                        toggleFullscreenNow = true;
                        break;
                    case GameScreenAction.NONE:
                        break;
                }
                break;
            }

            case Screen.SETTINGS:
            {
                GameSettings before = config;
                SettingsResult result = drawSettingsScreen(config, res.menuFont, res.gameFont);

                if (result.toggleFullscreen)
                    toggleFullscreenNow = true;

                if (result.refitWindow || config.windowSize != before.windowSize)
                    resizeWhenWindowed = true;

                if (config.targetFps != before.targetFps)
                    SetTargetFPS(config.targetFps);

                if (config != before)
                    saveSettings(config);

                if (result.back)
                    currentScreen = screenBeforeSettings;
                break;
            }

            default:
                break;
        }

        if (config.showFps)
            drawFps(res.gameFont);

        EndTextureMode();

        Rectangle source = Rectangle(0.0f, 0.0f, cast(float) VIRTUAL_WIDTH, -cast(float) VIRTUAL_HEIGHT);
        Rectangle destination = Rectangle(
            viewport.offsetX,
            viewport.offsetY,
            VIRTUAL_WIDTH * viewport.scale,
            VIRTUAL_HEIGHT * viewport.scale
        );

        DrawTexturePro(screenTarget.texture, source, destination, Vector2(0.0f, 0.0f), 0.0f, Colors.WHITE);

        EndDrawing();

        // Apply display-mode changes between frames.
        if (toggleFullscreenNow)
            toggleFullscreenMode();
    }

    shutdownAudio();
    unloadMenuBackground();
    unloadResources(res);
    UnloadRenderTexture(screenTarget);
    CloseWindow();
    return 0;
}
