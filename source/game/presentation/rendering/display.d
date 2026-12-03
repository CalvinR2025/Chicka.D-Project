module display;

import audio;

// Virtual-screen scaling keeps UI coordinates fixed when the window resizes.

import raylib;
import game_settings : WindowSize;
import std.string : toStringz;
import std.format : format;

enum int VIRTUAL_WIDTH = 1600;
enum int VIRTUAL_HEIGHT = 900;

struct Viewport
{
    float scale = 1.0f;     // virtual pixels -> real pixels
    float offsetX = 0.0f;   // where the virtual area starts in the window
    float offsetY = 0.0f;
}

// Largest virtual area that fits in the window, centered.
Viewport computeViewport()
{
    float windowW = GetScreenWidth();
    float windowH = GetScreenHeight();

    float scaleX = windowW / VIRTUAL_WIDTH;
    float scaleY = windowH / VIRTUAL_HEIGHT;

    Viewport viewport;
    viewport.scale = scaleX < scaleY ? scaleX : scaleY;

    // A minimized window can report a size of 0.
    if (viewport.scale < 0.01f)
        viewport.scale = 0.01f;

    // Whole-pixel offsets keep the mouse math exact.
    viewport.offsetX = cast(int) ((windowW - VIRTUAL_WIDTH * viewport.scale) / 2.0f);
    viewport.offsetY = cast(int) ((windowH - VIRTUAL_HEIGHT * viewport.scale) / 2.0f);
    return viewport;
}

// Makes GetMousePosition() return virtual-space coordinates.
void applyViewport(Viewport viewport)
{
    SetMouseOffset(cast(int) -viewport.offsetX, cast(int) -viewport.offsetY);
    SetMouseScale(1.0f / viewport.scale, 1.0f / viewport.scale);
}

// Scale world drawing to the viewport while keeping screen-space UI sharp.
Camera2D cameraFor(Viewport viewport)
{
    Camera2D camera;
    camera.offset = Vector2(viewport.offsetX, viewport.offsetY);
    camera.target = Vector2(0.0f, 0.0f);
    camera.rotation = 0.0f;
    camera.zoom = viewport.scale;
    return camera;
}

// Window helpers

// Size the window to the monitor or to 1600 x 900; ignored in fullscreen.
void applyWindowSize(WindowSize mode)
{
    if (IsWindowFullscreen())
        return;

    int monitor = GetCurrentMonitor();
    int monitorW = GetMonitorWidth(monitor);
    int monitorH = GetMonitorHeight(monitor);

    if (monitorW <= 0 || monitorH <= 0)
        return;

    // Leave room for the title bar and taskbar.
    float fitW = monitorW * 0.95f / VIRTUAL_WIDTH;
    float fitH = monitorH * 0.88f / VIRTUAL_HEIGHT;
    float scale = fitW < fitH ? fitW : fitH;

    if (mode == WindowSize.ACTUAL && scale > 1.0f)
        scale = 1.0f;

    // A maximized window ignores resize requests.
    if (IsWindowMaximized())
        RestoreWindow();

    int width = cast(int) (VIRTUAL_WIDTH * scale);
    int height = cast(int) (VIRTUAL_HEIGHT * scale);
    SetWindowSize(width, height);

    int y = (monitorH - height) / 2 - 20;
    if (y < 0)
        y = 0;

    SetWindowPosition((monitorW - width) / 2, y);
}

// Toggle fullscreen between frames, after EndDrawing.
void toggleFullscreenMode()
{
    ToggleFullscreen();
}

// Small frame-rate readout in the bottom right corner.
void drawFps(Font font)
{
    string text = format("FPS: %d", GetFPS());
    DrawTextEx(font, text.toStringz, Vector2(VIRTUAL_WIDTH - 100.0f, 16.0f), 23.0f, 1.0f, Color(222, 233, 246, 255));
}
