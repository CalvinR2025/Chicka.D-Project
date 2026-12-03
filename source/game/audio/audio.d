module audio;

// Shared audio loading and playback. Missing files are skipped.

import raylib;
import std.file : exists;
import std.string : toStringz;

private enum string GAME_MUSIC_PATH = "source/resources/audio/backgroundmusic.mp3";
private enum string MENU_MUSIC_PATH = "source/resources/audio/mainmenumusic.mp3";
private enum string CLICK_PATH = "source/resources/audio/click.mp3";
private enum string CONFIRM_PATH = "source/resources/audio/confirm.mp3";

private enum ActiveMusic
{
    none,
    menu,
    gameplay
}

private Music backgroundMusic;
private Music mainMenuMusic;
private Sound buttonClick;
private Sound menuConfirm;

private bool audioDeviceReady;
private bool backgroundMusicLoaded;
private bool mainMenuMusicLoaded;
private bool clickLoaded;
private bool confirmLoaded;

private ActiveMusic activeMusic = ActiveMusic.none;

// Load available audio after InitWindow(); app.d selects the active track.
void initializeAudio()
{
    InitAudioDevice();
    audioDeviceReady = IsAudioDeviceReady();

    if (!audioDeviceReady)
        return;

    if (exists(GAME_MUSIC_PATH))
    {
        backgroundMusic = LoadMusicStream(GAME_MUSIC_PATH.toStringz);
        backgroundMusicLoaded = backgroundMusic.ctxData !is null &&
            backgroundMusic.stream.buffer !is null;

        if (backgroundMusicLoaded)
            SetMusicVolume(backgroundMusic, 0.35f);
    }

    if (exists(MENU_MUSIC_PATH))
    {
        mainMenuMusic = LoadMusicStream(MENU_MUSIC_PATH.toStringz);
        mainMenuMusicLoaded = mainMenuMusic.ctxData !is null &&
            mainMenuMusic.stream.buffer !is null;

        if (mainMenuMusicLoaded)
            SetMusicVolume(mainMenuMusic, 0.35f);
    }

    if (exists(CLICK_PATH))
    {
        buttonClick = LoadSound(CLICK_PATH.toStringz);
        clickLoaded = buttonClick.stream.buffer !is null;

        if (clickLoaded)
            SetSoundVolume(buttonClick, 0.50f);
    }

    if (exists(CONFIRM_PATH))
    {
        menuConfirm = LoadSound(CONFIRM_PATH.toStringz);
        confirmLoaded = menuConfirm.stream.buffer !is null;

        if (confirmLoaded)
            SetSoundVolume(menuConfirm, 0.50f);
    }
}

// Stop the active track before switching screens.
private void stopActiveMusic()
{
    final switch (activeMusic)
    {
        case ActiveMusic.menu:
            if (mainMenuMusicLoaded)
                StopMusicStream(mainMenuMusic);
            break;

        case ActiveMusic.gameplay:
            if (backgroundMusicLoaded)
                StopMusicStream(backgroundMusic);
            break;

        case ActiveMusic.none:
            break;
    }

    activeMusic = ActiveMusic.none;
}

// Start menu music unless it is already playing.
void playMainMenuMusic()
{
    if (!audioDeviceReady || activeMusic == ActiveMusic.menu)
        return;

    stopActiveMusic();

    if (!mainMenuMusicLoaded)
        return;

    PlayMusicStream(mainMenuMusic);
    activeMusic = ActiveMusic.menu;
}

// Start gameplay music unless it is already playing.
void playBackgroundMusic()
{
    if (!audioDeviceReady || activeMusic == ActiveMusic.gameplay)
        return;

    stopActiveMusic();

    if (!backgroundMusicLoaded)
        return;

    PlayMusicStream(backgroundMusic);
    activeMusic = ActiveMusic.gameplay;
}

// Update music streams once per frame.
void updateAudio()
{
    if (!audioDeviceReady)
        return;

    final switch (activeMusic)
    {
        case ActiveMusic.menu:
            if (mainMenuMusicLoaded)
                UpdateMusicStream(mainMenuMusic);
            break;

        case ActiveMusic.gameplay:
            if (backgroundMusicLoaded)
                UpdateMusicStream(backgroundMusic);
            break;

        case ActiveMusic.none:
            break;
    }
}

// Sound for standard UI buttons.
void playButtonClick()
{
    if (audioDeviceReady && clickLoaded)
        PlaySound(buttonClick);
}

// Use confirm.mp3 when available; otherwise use the regular click sound.
void playMenuConfirm()
{
    if (!audioDeviceReady)
        return;

    if (confirmLoaded)
        PlaySound(menuConfirm);
    else if (clickLoaded)
        PlaySound(buttonClick);
}

// Release audio before closing the window.
void shutdownAudio()
{
    if (audioDeviceReady)
    {
        stopActiveMusic();

        if (backgroundMusicLoaded)
            UnloadMusicStream(backgroundMusic);

        if (mainMenuMusicLoaded)
            UnloadMusicStream(mainMenuMusic);

        if (clickLoaded)
            UnloadSound(buttonClick);

        if (confirmLoaded)
            UnloadSound(menuConfirm);

        CloseAudioDevice();
    }

    audioDeviceReady = false;
    backgroundMusicLoaded = false;
    mainMenuMusicLoaded = false;
    clickLoaded = false;
    confirmLoaded = false;
    activeMusic = ActiveMusic.none;
}
