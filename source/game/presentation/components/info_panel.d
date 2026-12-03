module info_panel;

// Status, phase actions, feeder choices, and the active-bird list live on the right.

import raylib;
import birds;
import feeders;
import game_logic;
import feeding : purchaseExtraFeeder, IN_ROUND_EXTRA_FEEDER_COST, MAX_EXTRA_FEEDERS;
import layout;
import colors;
import widgets;
import icons;
import bird_anim;
import game_screen_state;
import shop_item : STANDARD_SHOP_SLOTS, COLLECTIBLE_SHOP_SLOT;
import progression : isBossRound, resolveBossResult;
import shop : enterShop;
import std.format : format;

void drawInfoPanel(ref GameState state, ref GameScreenState ui, Vector2 mouse, bool clicked, int next)
{
    Rectangle panel = Rectangle(PANEL_X, INFO_PANEL_Y, PANEL_W, INFO_PANEL_H);
    DrawRectangleRec(panel, withAlpha(Color(7, 22, 24, 255), 238));
    DrawRectangleLinesEx(panel, 1.5f, withAlpha(UI_CYAN, 180));

    float x = PANEL_X + 14.0f;
    float right = PANEL_X + PANEL_W - 14.0f;
    float width = PANEL_W - 28.0f;

    Rectangle scoreCard = Rectangle(x - 8.0f, 72.0f, width + 16.0f, 108.0f);
    DrawRectangleRec(scoreCard, withAlpha(Color(4, 17, 20, 255), 248));
    DrawRectangleLinesEx(scoreCard, 2.0f, withAlpha(UI_CYAN, 210));
    drawText("SCORE", x, 78.0f, 18.0f, UI_CYAN);
    if (isBossRound(state.run))
        drawTextRight("BOSS ROUND", right, 78.0f, 14.0f, UI_MAGENTA);
    drawText(format("%d", state.score), x, 99.0f, 46.0f, Colors.GOLD);
    drawTextFitted(format("STREAK %d", state.returnStreak),
                   Rectangle(x + 236.0f, 116.0f, width - 238.0f, 26.0f),
                   15.0f, 12.0f, UI_MAGENTA, true);

    drawEgg(x + 8.0f, 166.0f, 1.1f);
    drawText(format("%d eggs", state.run.eggs), x + 27.0f, 154.0f, 20.0f, Colors.GOLD);
    drawText(format("Season %d / %d", state.run.campaign.season, SEASONS_PER_RUN),
             x, 190.0f, 15.0f, Colors.LIGHTGRAY);
    drawTextRight(format("Round %d / %d", state.run.campaign.roundInSeason, ROUNDS_PER_SEASON),
                  right, 190.0f, 15.0f, Colors.LIGHTGRAY);
    drawText(format("Turn %d of %d", state.playerTurn, PLAYER_TURNS_PER_ROUND),
             x, 212.0f, 15.0f, Colors.GRAY);
    drawTextRight(format("Food %d", foodRemaining(state)), right, 212.0f, 15.0f, Colors.GRAY);

    final switch (state.phase)
    {
        case Phase.PLACING:
        {
            drawText("PLACE", x, 242.0f, 20.0f, UI_CYAN);
            drawLines(["Choose a feeder, then click the board.", "Select a bird, then click an empty nest."],
                      x, 268.0f, 15.0f, Colors.RAYWHITE);

            drawText("FEEDERS", x, 326.0f, 16.0f, Colors.GOLD);
            drawFeederTray(state, mouse, clicked, x, 350.0f, width);
            drawText(format("Feeders left: %d", feedersLeft(state)),
                     x, 486.0f, 14.0f, Colors.GOLD);
            drawTextRight(format("Birds placed: %d", cast(int) state.placed.length),
                          right, 486.0f, 14.0f, Colors.GOLD);

            string feederBuyLabel = state.run.extraFeeders >= MAX_EXTRA_FEEDERS
                ? "Feeder upgrades maxed"
                : format("Buy +1 feeder  (%d eggs)", IN_ROUND_EXTRA_FEEDER_COST);
            if (drawButton(Rectangle(x, 508.0f, width, 32.0f), feederBuyLabel,
                           state.run.extraFeeders < MAX_EXTRA_FEEDERS
                               && state.run.eggs >= IN_ROUND_EXTRA_FEEDER_COST,
                           mouse, clicked, UI_MAGENTA_DARK, UI_MAGENTA, 15.0f))
                purchaseExtraFeeder(state);

            if (drawButton(Rectangle(x, 548.0f, width, 42.0f), "Scatter & Fly", canStartFlight(state),
                           mouse, clicked, UI_CYAN_DARK, UI_CYAN, 20.0f))
                startFlight(state);

            drawText("ACTIVE BIRDS", x, 596.0f, 16.0f, Colors.GOLD);
            drawTurnOrder(state, ui, mouse, x, 618.0f, next, width, 3);
            break;
        }

        case Phase.RESOLVING:
        {
            drawText(format("FLIGHT   Pass %d", state.pass), x, 242.0f, 20.0f, UI_CYAN);
            drawLines(["Birds move one tile per pass.", "Higher initiative moves first."], x, 270.0f, 15.0f, Colors.RAYWHITE);
            drawTextFitted("Mixed-food chain: +1 / +2", Rectangle(x, 322.0f, width, 20.0f),
                           14.0f, 12.0f, UI_MAGENTA, false);
            drawTextFitted("Route +2 · return streak +1", Rectangle(x, 344.0f, width, 20.0f),
                           14.0f, 12.0f, UI_MAGENTA, false);

            string nextName = "Next bird";
            if (next >= 0)
                nextName = birdCards[state.placed[next].kind].name;

            bool busy = anyBirdAnimating(state);
            bool moveClicked = drawButton(Rectangle(x, 372.0f, width, 42.0f), "Move " ~ nextName,
                                          !busy && !ui.autoPlay && next >= 0, mouse, clicked,
                                          UI_CYAN_DARK, UI_CYAN, 18.0f);
            bool autoClicked = drawButton(Rectangle(x, 422.0f, width, 40.0f),
                                          ui.autoPlay ? "Pause Auto-Play" : "Auto-Play", true,
                                          mouse, clicked, UI_MAGENTA_DARK, UI_MAGENTA, 18.0f);
            bool skipClicked = drawButton(Rectangle(x, 470.0f, width, 40.0f), "Skip to End", true,
                                          mouse, clicked, Colors.DARKGRAY, Colors.GRAY, 18.0f);

            if (moveClicked)
                resolveNextTurn(state);
            else if (autoClicked)
                ui.autoPlay = !ui.autoPlay;
            else if (skipClicked)
            {
                ui.autoPlay = false;
                resolveAll(state);
                snapBirdAnimations(state);
            }

            drawText("ACTIVE BIRDS", x, 542.0f, 16.0f, Colors.GOLD);
            drawTurnOrder(state, ui, mouse, x, 566.0f, next, width, 4);
            break;
        }

        case Phase.RESULTS:
        {
            bool lastTurn = roundComplete(state);
            drawText(lastTurn ? "ROUND COMPLETE" : "TURN COMPLETE", x, 244.0f, 20.0f, UI_CYAN);
            drawText(format("This turn: +%d", state.score - state.turnStartScore),
                     x, 276.0f, 20.0f, Colors.GOLD);
            drawEgg(x + 8.0f, 322.0f, 1.0f);
            drawText(format("Eggs this turn: %d", state.eggsEarned - state.turnStartEggs),
                     x + 28.0f, 312.0f, 16.0f, Colors.RAYWHITE);

            drawText("ACTIVE BIRDS", x, 364.0f, 16.0f, Colors.GOLD);
            drawTurnOrder(state, ui, mouse, x, 388.0f, next, width, 6);

            if (lastTurn)
            {
                if (isBossRound(state.run))
                {
                    if (drawButton(Rectangle(x, 690.0f, width, 42.0f), "Resolve Boss", true, mouse, clicked,
                                   UI_MAGENTA, UI_MAGENTA_DARK, 20.0f))
                        resolveBossResult(state);
                }
                else if (drawButton(Rectangle(x, 690.0f, width, 42.0f), "Visit Shop", true, mouse, clicked,
                                    UI_MAGENTA, UI_MAGENTA_DARK, 20.0f))
                    enterShop(state);
            }
            else if (drawButton(Rectangle(x, 690.0f, width, 42.0f), "Next Turn", true, mouse, clicked,
                                UI_CYAN_DARK, UI_CYAN, 20.0f))
            {
                startNextTurn(state);
            }
            break;
        }

        case Phase.SHOP:
        {
            drawText("SHOP", x, 244.0f, 20.0f, UI_CYAN);
            drawLines(["Spend eggs on birds, feeders,", "Trinkets, and Birders.", "Multiple purchases are allowed."],
                      x, 274.0f, 15.0f, Colors.RAYWHITE);
            drawText(format("Standard offers: %d / 6", countStandardPurchases(state)), x, 356.0f, 15.0f, Colors.GOLD);
            drawTextFitted(state.offers[COLLECTIBLE_SHOP_SLOT].sold
                ? "Collectible offer: purchased" : "Eighth slot: Trinket or Birder",
                Rectangle(x, 378.0f, width, 22.0f), 14.0f, 12.0f,
                state.offers[COLLECTIBLE_SHOP_SLOT].sold ? UI_CYAN : Colors.LIGHTGRAY, false);
            drawTextFitted(state.run.campaign.shopSeventhUnlocked
                ? "Bonus bird: unlocked for this run" : "Buy all 6 standard offers to unlock the bonus bird",
                Rectangle(x, 400.0f, width, 24.0f), 14.0f, 12.0f,
                state.run.campaign.shopSeventhUnlocked ? UI_CYAN : UI_TEXT_SECONDARY, false);
            drawText("Continue from the shop view.", x, 690.0f, 15.0f, Colors.GRAY);
            break;
        }
    }
}

private int countStandardPurchases(ref const(GameState) state)
{
    int count = 0;
    foreach (i; 0 .. STANDARD_SHOP_SLOTS)
        if (state.offers[i].sold)
            count++;
    return count;
}

// Feeder choices use a compact two-column tray so the expanded feeder
// catalogue does not push the active-bird panel off the screen.
private void drawFeederTray(ref GameState state, Vector2 mouse, bool clicked, float x, float y, float width)
{
    const float columnGap = 7.0f;
    float cardWidth = (width - columnGap) / 2.0f;
    foreach (i, kind; allFeederKinds)
    {
        const FeederSpec spec = feederSpecs[kind];
        int column = cast(int) i % 2;
        int rowIndex = cast(int) i / 2;
        Rectangle row = Rectangle(x + column * (cardWidth + columnGap),
                                  y + rowIndex * 46.0f, cardWidth, 44.0f);
        bool unlocked = feederUnlocked(state, kind);
        bool selected = state.selectedFeeder == kind;
        bool hovered = CheckCollisionPointRec(mouse, row);
        Color border = selected ? UI_CYAN : (hovered ? UI_MAGENTA : UI_WHITE);
        if (!unlocked)
            border = UI_TEXT_MUTED;

        DrawRectangleRec(row, UI_BLACK);
        DrawRectangleLinesEx(row, selected ? 2.0f : 1.0f, border);
        drawIcon(feederIcon(kind), row.x + 17.0f, row.y + 21.0f, 25.0f, unlocked ? Colors.BROWN : Colors.GRAY);

        string label = unlocked ? spec.name : spec.name ~ "  LOCKED";
        Color nameColor = unlocked ? Colors.RAYWHITE : UI_TEXT_MUTED;
        drawTextFitted(label, Rectangle(row.x + 34.0f, row.y + 1.0f,
                                        cardWidth - 42.0f, 20.0f),
                       14.0f, 12.0f, nameColor, false);
        string details = unlocked
            ? format("r%d  x%d  %d left", spec.radius, spec.drops, feedersAvailable(state, kind))
            : "Unlock in shop";
        drawTextFitted(details, Rectangle(row.x + 34.0f, row.y + 22.0f,
                                          cardWidth - 42.0f, 18.0f),
                       11.0f, 12.0f, unlocked ? Colors.LIGHTGRAY : Colors.GRAY, false);

        if (unlocked && hovered && clicked)
            selectFeeder(state, kind);
    }
}

// Scrollable active-bird list, clipped to its viewport.
private void drawTurnOrder(ref GameState state, ref GameScreenState ui, Vector2 mouse,
                           float x, float y, int next, float width, int visibleRows)
{
    int[] order = state.phase == Phase.PLACING ? currentTurnOrder(state) : state.turnOrder;

    const float rowHeight = 34.0f;
    const float rowStep = 38.0f;
    float viewHeight = cast(float) visibleRows * rowStep + 2.0f;
    Rectangle view = Rectangle(x, y, width, viewHeight);

    int maxScroll = cast(int) order.length - visibleRows;
    if (maxScroll < 0)
        maxScroll = 0;

    if (maxScroll > 0 && CheckCollisionPointRec(mouse, view))
    {
        float wheel = GetMouseWheelMove();
        if (wheel > 0.0f) ui.turnOrderScroll--;
        else if (wheel < 0.0f) ui.turnOrderScroll++;
    }
    if (ui.turnOrderScroll < 0) ui.turnOrderScroll = 0;
    if (ui.turnOrderScroll > maxScroll) ui.turnOrderScroll = maxScroll;

    DrawRectangleRec(view, withAlpha(Colors.BLACK, 65));
    DrawRectangleLinesEx(view, 1.0f, withAlpha(UI_GRID_BORDER, 190));

    if (order.length == 0)
    {
        drawTextCentered("No birds placed yet", x + width / 2.0f, y + 18.0f,
                         15.0f, UI_TEXT_MUTED);
        return;
    }

    int end = ui.turnOrderScroll + visibleRows;
    if (end > cast(int) order.length) end = cast(int) order.length;

    for (int pos = ui.turnOrderScroll; pos < end; pos++)
    {
        int index = order[pos];
        PlacedBird bird = state.placed[index];
        float rowY = y + cast(float) (pos - ui.turnOrderScroll) * rowStep;
        Rectangle row = Rectangle(x + 1.0f, rowY, width - 8.0f, rowHeight);

        if (CheckCollisionPointRec(mouse, row))
        {
            ui.hoveredBird = index;
            DrawRectangleRec(row, withAlpha(Colors.WHITE, 30));
        }
        if (index == next)
            DrawRectangleLinesEx(row, 2.0f, UI_CYAN);

        DrawRectangle(cast(int) (x + 7.0f), cast(int) (rowY + 7.0f), 16, 16, birdColor(bird.kind));
        Color textColor = bird.finished ? Colors.GRAY : Colors.RAYWHITE;
        drawTextFitted(format("%d. %s", pos + 1, birdCards[bird.kind].name),
                       Rectangle(x + 30.0f, rowY + 2.0f, width - 105.0f, rowHeight - 4.0f),
                       15.0f, 12.0f, textColor, false);

        float statRight = x + width - 17.0f;
        if (bird.finished && bird.eaten)
            drawTextRight("EATEN", statRight, rowY + 4.0f, 14.0f, UI_MAGENTA);
        else if (state.phase == Phase.PLACING)
            drawTextRight(format("INIT %d", effectiveInitiative(state, index)),
                          statRight, rowY + 4.0f, 14.0f, Colors.GRAY);
        else if (bird.finished)
            drawTextRight(format("+%d  x%d", bird.pointsEarned, bird.eggsLaid), statRight,
                          rowY + 4.0f, 14.0f, Colors.GOLD);
        else if (bird.mobbingProtected)
            drawTextRight("FLOCKED", statRight, rowY + 4.0f, 14.0f, UI_CYAN);
        else
            drawTextRight(format("%d/%d", bird.progress, cast(int) bird.path.length),
                          statRight, rowY + 4.0f, 14.0f, Colors.GRAY);
    }

    if (maxScroll > 0)
    {
        Rectangle track = Rectangle(x + width - 5.0f, y + 2.0f, 3.0f, viewHeight - 4.0f);
        float thumbHeight = view.height * cast(float) visibleRows / cast(float) order.length;
        if (thumbHeight < 20.0f) thumbHeight = 20.0f;
        float travel = track.height - thumbHeight;
        float fraction = cast(float) ui.turnOrderScroll / cast(float) maxScroll;
        DrawRectangleRec(track, withAlpha(UI_GRID_BORDER, 130));
        DrawRectangleRec(Rectangle(track.x, track.y + travel * fraction, track.width, thumbHeight), UI_CYAN);
    }
}
