module menu_background;

// Animated treetop background drawn with raylib 2D primitives.

import raylib;
import display : VIRTUAL_WIDTH, VIRTUAL_HEIGHT;
import colors : withAlpha;
import std.math : sin, cos, PI;
import std.string : toStringz;

private Shader gameplayShader;
private Texture2D gameplayQuadTexture;
private int gameplayTimeLocation = -1;
private bool gameplayShaderReady;
private bool gameplayQuadTextureReady;

private Color canopyColor(float phase)
{
    // Keep the animated canopy within the cyan/magenta palette.
    if (phase < 2.0f)
        return Color(83, 218, 255, 255);
    if (phase < 4.0f)
        return Color(255, 70, 205, 255);
    return Color(35, 225, 255, 255);
}

private void drawSparkle(Vector2 point, Color tint, float phase)
{
    float time = cast(float) GetTime();
    float pulse = 0.5f + 0.5f * cast(float) sin(time * 2.7f + phase);
    float radius = 2.6f + pulse * 3.6f;
    float alpha = 135.0f + pulse * 120.0f;
    Color glow = withAlpha(tint, cast(ubyte)(alpha * 0.22f));
    Color core = withAlpha(Color(225, 250, 255, 255), cast(ubyte)alpha);

    // Cyan and magenta fringes separate during the pulse.
    float split = 3.0f + pulse * 7.0f;
    Color cyanFringe = withAlpha(Color(45, 235, 255, 255),
                                 cast(ubyte)(95.0f + pulse * 145.0f));
    Color magentaFringe = withAlpha(Color(255, 70, 205, 255),
                                    cast(ubyte)(95.0f + pulse * 145.0f));
    DrawCircleV(Vector2(point.x - split, point.y), radius * 2.35f, magentaFringe);
    DrawCircleV(Vector2(point.x + split, point.y), radius * 2.35f, cyanFringe);
    DrawCircleV(point, radius * 4.8f, glow);
    DrawCircleV(point, radius, withAlpha(tint, cast(ubyte)alpha));
    DrawCircleV(point, 1.15f + pulse * 0.8f, core);

    float ray = 7.0f + pulse * 12.0f;
    DrawLineEx(Vector2(point.x - ray - split, point.y),
               Vector2(point.x + ray - split, point.y), 1.8f, magentaFringe);
    DrawLineEx(Vector2(point.x - ray + split, point.y),
               Vector2(point.x + ray + split, point.y), 1.8f, cyanFringe);
    DrawLineEx(Vector2(point.x, point.y - ray),
               Vector2(point.x, point.y + ray), 1.1f, core);
}

private void drawTwig(
    Vector2 start,
    float angle,
    float length,
    int depth,
    float phase,
    Color tint
)
{
    float time = cast(float) GetTime();
    float sway = cast(float) sin(time * 0.72f + phase + depth * 0.31f);
    float bentAngle = angle + sway * (0.035f + (4 - depth) * 0.009f);
    Vector2 finish = Vector2(
        start.x + cast(float) cos(bentAngle) * length,
        start.y + cast(float) sin(bentAngle) * length
    );

    float thickness = 1.0f + depth * 0.52f;
    float pulse = 0.5f + 0.5f * cast(float) sin(time * 2.1f + phase);
    float split = 3.0f + pulse * 5.5f;

    // Cyan and magenta fringes create a split-color effect without a shader.
    Color magentaFringe = withAlpha(Color(255, 65, 185, 255),
                                    cast(ubyte)(75.0f + pulse * 105.0f));
    Color cyanFringe = withAlpha(Color(55, 225, 255, 255),
                                 cast(ubyte)(75.0f + pulse * 105.0f));
    DrawLineEx(Vector2(start.x - split, start.y),
               Vector2(finish.x - split, finish.y), thickness * 1.05f, magentaFringe);
    DrawLineEx(Vector2(start.x + split, start.y),
               Vector2(finish.x + split, finish.y), thickness * 1.05f, cyanFringe);

    DrawLineEx(start, finish, thickness + 4.5f,
               withAlpha(tint, cast(ubyte)(17 + depth * 3)));
    DrawLineEx(start, finish, thickness,
               withAlpha(tint, cast(ubyte)(125 + depth * 22)));

    if (depth <= 0)
    {
        drawSparkle(finish, tint, phase);
        return;
    }

    // Asymmetric forks keep the canopy from looking repetitive.
    float spread = 0.48f + 0.045f * cast(float) sin(phase * 2.1f);
    float nextLength = length * 0.72f;
    drawTwig(finish, bentAngle - spread, nextLength, depth - 1,
             phase + 1.37f, tint);
    drawTwig(finish, bentAngle + spread * 0.88f, nextLength * 0.94f,
             depth - 1, phase + 2.41f, tint);
}

// Load the animated gameplay shader once after the raylib window/context exists.
void initializeMenuBackground()
{
    gameplayShader = LoadShader(null, "source/resources/shaders/gameplay_background.fs".toStringz);
    gameplayShaderReady = gameplayShader.id != 0;
    if (gameplayShaderReady)
    {
        gameplayTimeLocation = GetShaderLocation(gameplayShader, "uTime");
        if (gameplayTimeLocation < 0)
            TraceLog(cast(int)TraceLogLevel.LOG_WARNING,
                     "Gameplay background shader loaded without uTime; animation will be disabled.".toStringz);
    }
    else
    {
        TraceLog(cast(int)TraceLogLevel.LOG_WARNING,
                 "Gameplay background shader failed to load; using animated 2D fallback.".toStringz);
    }

    // A 1x1 white texture provides a reliable 0..1 UV quad for fragment shaders.
    Image whitePixel = GenImageColor(1, 1, Colors.WHITE);
    gameplayQuadTexture = LoadTextureFromImage(whitePixel);
    UnloadImage(whitePixel);
    gameplayQuadTextureReady = gameplayQuadTexture.id != 0;
    if (!gameplayQuadTextureReady)
        TraceLog(cast(int)TraceLogLevel.LOG_WARNING,
                 "Could not create the gameplay shader's white UV texture; using animated 2D fallback.".toStringz);
}

void unloadMenuBackground()
{
    if (gameplayShaderReady)
        UnloadShader(gameplayShader);
    if (gameplayQuadTextureReady)
        UnloadTexture(gameplayQuadTexture);
    gameplayShaderReady = false;
    gameplayQuadTextureReady = false;
    gameplayTimeLocation = -1;
}

void drawMenuBackground()
{
    DrawRectangle(0, 0, VIRTUAL_WIDTH, VIRTUAL_HEIGHT,
                  Color(11, 9, 27, 255));

    // Add haze behind the branches.
    DrawCircleV(Vector2(VIRTUAL_WIDTH * 0.5f, 150.0f), 430.0f,
                Color(65, 12, 55, 24));
    DrawCircleV(Vector2(VIRTUAL_WIDTH * 0.5f, 820.0f), 360.0f,
                Color(0, 62, 88, 16));

    // Draw branches inward from the left edge.
    drawTwig(Vector2(-35.0f, 880.0f), -1.16f, 315.0f, 4,
             0.4f, canopyColor(0.5f));
    drawTwig(Vector2(-30.0f, 635.0f), -0.72f, 260.0f, 4,
             1.8f, canopyColor(2.5f));
    drawTwig(Vector2(75.0f, 1040.0f), -1.48f, 300.0f, 4,
             3.1f, canopyColor(4.5f));

    // Balance the right side without exact mirroring.
    drawTwig(Vector2(VIRTUAL_WIDTH + 35.0f, 885.0f), -1.98f, 325.0f, 4,
             2.2f, canopyColor(2.7f));
    drawTwig(Vector2(VIRTUAL_WIDTH + 25.0f, 610.0f), -2.42f, 270.0f, 4,
             3.7f, canopyColor(4.7f));
    drawTwig(Vector2(VIRTUAL_WIDTH - 80.0f, 1040.0f), -1.68f, 295.0f, 4,
             5.1f, canopyColor(1.2f));

    // Form a loose arch along the top edge.
    drawTwig(Vector2(185.0f, -35.0f), 0.60f, 255.0f, 3,
             0.9f, canopyColor(2.2f));
    drawTwig(Vector2(VIRTUAL_WIDTH - 175.0f, -35.0f), 2.52f, 260.0f, 3,
             4.4f, canopyColor(4.2f));

    // Animate small glints between the branches.
    float t = cast(float) GetTime();
    foreach (i; 0 .. 13)
    {
        float x = 100.0f + cast(float)((i * 97) % (VIRTUAL_WIDTH - 200));
        float y = 90.0f + cast(float)((i * 67) % (VIRTUAL_HEIGHT - 180));
        float drift = cast(float) sin(t * 0.45f + i * 1.7f) * 5.0f;
        if (x > 420.0f && x < 980.0f && y > 120.0f && y < 760.0f)
            continue;
        drawSparkle(Vector2(x + drift, y), canopyColor(cast(float)i * 0.7f),
                    cast(float)i * 1.3f);
    }
}

// The game (all screens except the main menu) uses a midnight-purple
// shader field. A matching 2D fallback keeps the game styled if shader loading fails.
void drawGameplayBackground()
{
    if (gameplayShaderReady && gameplayQuadTextureReady)
    {
        float time = cast(float) GetTime();
        if (gameplayTimeLocation >= 0)
            SetShaderValue(gameplayShader, gameplayTimeLocation, &time,
                           ShaderUniformDataType.SHADER_UNIFORM_FLOAT);
        BeginShaderMode(gameplayShader);
        // Draw a textured quad rather than a shape primitive. Raylib shape
        // primitives use constant texture coordinates on some backends, which
        // makes UV-driven fragment shaders evaluate at one point and appear flat.
        // The owned 1x1 white texture provides a full 0..1 UV range without
        // changing the shader colour.
        Rectangle source = Rectangle(0.0f, 0.0f,
                                     cast(float)gameplayQuadTexture.width,
                                     cast(float)gameplayQuadTexture.height);
        Rectangle destination = Rectangle(0.0f, 0.0f,
                                          cast(float)VIRTUAL_WIDTH,
                                          cast(float)VIRTUAL_HEIGHT);
        DrawTexturePro(gameplayQuadTexture, source, destination,
                       Vector2(0.0f, 0.0f), 0.0f, Colors.WHITE);
        EndShaderMode();
        return;
    }

    // Visible 2D fallback for machines where the fragment shader cannot compile.
    // Keep the same purple / white / cyan / magenta identity instead of silently
    // reverting to a nearly black flat fill.
    DrawRectangle(0, 0, VIRTUAL_WIDTH, VIRTUAL_HEIGHT, Color(17, 5, 42, 255));
    DrawRectangleGradientV(0, 0, VIRTUAL_WIDTH, VIRTUAL_HEIGHT,
                           Color(29, 8, 58, 255), Color(12, 5, 34, 255));
    DrawCircleV(Vector2(VIRTUAL_WIDTH * 0.20f, VIRTUAL_HEIGHT * 0.43f), 430.0f,
                Color(105, 25, 160, 30));
    DrawCircleV(Vector2(VIRTUAL_WIDTH * 0.82f, VIRTUAL_HEIGHT * 0.62f), 450.0f,
                Color(0, 115, 155, 28));

    // Draw seven thin, animated luminous bands. The white core is deliberately
    // narrow; the cyan and magenta strokes provide a soft coloured halo.
    float time = cast(float) GetTime();
    foreach (band; 0 .. 8)
    {
        float baseY = 72.0f + band * 112.0f;
        Vector2 previous;
        bool hasPrevious = false;
        for (int x = -20; x <= VIRTUAL_WIDTH + 20; x += 20)
        {
            float xf = cast(float)x;
            float y = baseY
                    + 17.0f * cast(float) sin(xf * 0.0045f + time * 0.14f + band * 0.62f)
                    + 7.0f * cast(float) sin(xf * 0.011f - time * 0.10f + band * 0.37f);
            Vector2 point = Vector2(xf, y);
            if (hasPrevious)
            {
                DrawLineEx(Vector2(previous.x - 2.0f, previous.y),
                           Vector2(point.x - 2.0f, point.y), 7.0f,
                           Color(255, 52, 190, 24));
                DrawLineEx(Vector2(previous.x + 2.0f, previous.y),
                           Vector2(point.x + 2.0f, point.y), 7.0f,
                           Color(38, 210, 255, 24));
                DrawLineEx(previous, point, 2.1f, Color(210, 211, 255, 115));
            }
            previous = point;
            hasPrevious = true;
        }
    }

    // A restrained branching network at the outside edges adds a fallback
    // fractal motif without obscuring the centre of the board.
    foreach (side; 0 .. 2)
    {
        float rootX = side == 0 ? 24.0f : cast(float)VIRTUAL_WIDTH - 24.0f;
        foreach (branch; 0 .. 5)
        {
            float y = 130.0f + branch * 150.0f;
            float drift = 12.0f * cast(float) sin(time * 0.18f + branch * 1.4f + side);
            Vector2 a = Vector2(rootX, y);
            Vector2 b = Vector2(rootX + (side == 0 ? 46.0f : -46.0f) + drift, y - 34.0f);
            Vector2 c = Vector2(b.x + (side == 0 ? 28.0f : -28.0f), y - 82.0f);
            DrawLineEx(a, b, 6.0f, Color(255, 45, 190, 28));
            DrawLineEx(a, b, 2.0f, Color(255, 105, 220, 105));
            DrawLineEx(b, c, 5.0f, Color(28, 210, 255, 24));
            DrawLineEx(b, c, 1.7f, Color(100, 235, 255, 95));
        }
    }
}
