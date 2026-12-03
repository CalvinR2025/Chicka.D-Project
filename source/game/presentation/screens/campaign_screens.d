module campaign_screens;

// Full-screen campaign views: route map, boss challenge, season rewards, and endings.

import raylib;
import game_state;
import colors : UI_BLACK, UI_CYAN, UI_CYAN_DARK, UI_MAGENTA, UI_MAGENTA_DARK, withAlpha;
import widgets;
import progression;
import shop : enterShop;
import rounds : newGame;
import std.format : format;
import display : VIRTUAL_WIDTH, VIRTUAL_HEIGHT;

void drawCampaignScreen(ref GameState state, Vector2 mouse, bool clicked)
{
    DrawRectangle(0, 0, VIRTUAL_WIDTH, VIRTUAL_HEIGHT, withAlpha(Colors.BLACK, 238));

    final switch (state.run.campaign.screen)
    {
        case CampaignScreen.NONE:
            break;
        case CampaignScreen.ROUTE_MAP:
            drawRouteMap(state, mouse, clicked);
            break;
        case CampaignScreen.BOSS_CHALLENGE:
            drawBossChallenge(state, mouse, clicked);
            break;
        case CampaignScreen.SEASON_REWARD:
            drawSeasonRewards(state, mouse, clicked);
            break;
        case CampaignScreen.FAILURE:
            drawFailure(state, mouse, clicked);
            break;
        case CampaignScreen.COMPLETE:
            drawCampaignComplete(state, mouse, clicked);
            break;
    }
}

private void drawRouteMap(ref GameState state, Vector2 mouse, bool clicked)
{
    drawTextCentered("CHOOSE YOUR ROUTE", VIRTUAL_WIDTH / 2.0f, 72.0f, 38.0f, UI_CYAN);
    drawTextCentered(format("SEASON %d  •  NEXT ROUND %d OF %d",
        state.run.campaign.season, state.run.campaign.roundInSeason + 1, ROUNDS_PER_SEASON),
        VIRTUAL_WIDTH / 2.0f, 124.0f, 19.0f, Colors.LIGHTGRAY);

    RouteChoice choice = generateRouteChoice(state);
    // Compact branch diagram links the current node to the two route options.
    float centerX = VIRTUAL_WIDTH / 2.0f;
    float routeLeft = (VIRTUAL_WIDTH - (2.0f * 520.0f + 70.0f)) / 2.0f;
    DrawLineEx(Vector2(centerX, 174.0f), Vector2(routeLeft + 260.0f, 198.0f), 3.0f, UI_CYAN);
    DrawLineEx(Vector2(centerX, 174.0f), Vector2(routeLeft + 850.0f, 198.0f), 3.0f, UI_MAGENTA);
    DrawCircle(cast(int) centerX, 174, 8.0f, Colors.RAYWHITE);
    DrawCircle(cast(int) (routeLeft + 260.0f), 198, 7.0f, UI_CYAN);
    DrawCircle(cast(int) (routeLeft + 850.0f), 198, 7.0f, UI_MAGENTA);

    const float cardW = 520.0f;
    const float cardH = 520.0f;
    const float top = 205.0f;

    foreach (i; 0 .. ROUTES_PER_MAP)
    {
        RouteOption option = choice.options[i];
        float x = routeLeft + cast(float) i * 590.0f;
        Rectangle card = Rectangle(x, top, cardW, cardH);
        Color accent = i == 0 ? UI_CYAN : UI_MAGENTA;

        DrawRectangleRec(card, withAlpha(UI_BLACK, 248));
        DrawRectangleLinesEx(card, 2.0f, accent);
        drawText(format("ROUTE %d", i + 1), x + 24.0f, top + 22.0f, 16.0f, accent);
        drawText(option.name, x + 24.0f, top + 64.0f, 30.0f, Colors.RAYWHITE);

        float descY = drawParagraph(option.description, x + 24.0f, top + 124.0f,
                                    cardW - 48.0f, 19.0f, Colors.LIGHTGRAY);
        descY += 28.0f;
        drawText("RISK", x + 24.0f, descY, 15.0f, Colors.GRAY);
        drawText(routeRiskLabel(option.risk), x + 24.0f, descY + 27.0f, 22.0f,
                 option.risk >= 3 ? UI_MAGENTA : Colors.GOLD);

        drawText("REWARD TIER", x + 260.0f, descY, 15.0f, Colors.GRAY);
        drawText(format("%d", option.rewardTier), x + 260.0f, descY + 27.0f,
                 22.0f, UI_CYAN);

        drawText("CHALLENGE", x + 24.0f, top + 340.0f, 15.0f, Colors.GRAY);
        drawText(routeChallengeLabel(option.challengeId), x + 24.0f, top + 367.0f,
                 19.0f, Colors.RAYWHITE);

        if (drawButton(Rectangle(x + 24.0f, top + cardH - 72.0f, cardW - 48.0f, 48.0f),
                       "Take This Route", true, mouse, clicked,
                       i == 0 ? UI_CYAN_DARK : UI_MAGENTA_DARK, accent, 21.0f))
            selectRoute(state, cast(int) i);
    }

    drawTextCentered("Your chosen route affects the next round. Longer-lasting modifiers remain active across rounds.",
                     centerX, 770.0f, 16.0f, Colors.GRAY);
}

private string routeRiskLabel(int risk)
{
    if (risk >= 3) return "HIGH";
    if (risk == 2) return "MODERATE";
    return "LOW";
}

private string routeChallengeLabel(string id)
{
    switch (id)
    {
        case "clear_skies": return "Clear Skies";
        case "abundant_ground": return "Abundant Feeding Ground";
        case "crosswind": return "Crosswind";
        case "ancient_forest": return "Ancient Forest";
        default: return "Unmapped Challenge";
    }
}

private void drawBossChallenge(ref GameState state, Vector2 mouse, bool clicked)
{
    drawTextCentered("SEASON BOSS CHALLENGE", VIRTUAL_WIDTH / 2.0f, 82.0f, 38.0f, UI_MAGENTA);
    drawTextCentered(format("SEASON %d  •  ROUND %d", state.run.campaign.season, ROUNDS_PER_SEASON),
                     VIRTUAL_WIDTH / 2.0f, 132.0f, 19.0f, Colors.LIGHTGRAY);
    drawTextCentered("Choose the pressure you'll face in this boss round.",
                     VIRTUAL_WIDTH / 2.0f, 178.0f, 20.0f, Colors.RAYWHITE);

    const float cardW = 500.0f;
    const float cardH = 420.0f;
    const float top = 250.0f;

    float cardLeft = (VIRTUAL_WIDTH - (2.0f * cardW + 70.0f)) / 2.0f;
    Rectangle environment = Rectangle(cardLeft, top, cardW, cardH);
    DrawRectangleRec(environment, withAlpha(UI_BLACK, 248));
    DrawRectangleLinesEx(environment, 2.0f, UI_CYAN);
    drawText("ENVIRONMENTAL", environment.x + 28.0f, environment.y + 28.0f, 17.0f, UI_CYAN);
    drawText("Drought", environment.x + 28.0f, environment.y + 78.0f, 32.0f, Colors.RAYWHITE);
    drawParagraph("Each feeder scatters one fewer food item per flight. Every feeder still scatters at least one item.",
                  environment.x + 28.0f, environment.y + 142.0f, cardW - 56.0f, 19.0f, Colors.LIGHTGRAY);
    if (drawButton(Rectangle(environment.x + 28.0f, environment.y + cardH - 78.0f,
                             cardW - 56.0f, 48.0f), "Choose Environmental", true,
                   mouse, clicked, UI_CYAN_DARK, UI_CYAN, 20.0f))
        beginBossChallenge(state, "boss_drought");

    Rectangle scoring = Rectangle(cardLeft + cardW + 70.0f, top, cardW, cardH);
    DrawRectangleRec(scoring, withAlpha(UI_BLACK, 248));
    DrawRectangleLinesEx(scoring, 2.0f, UI_MAGENTA);
    drawText("SCORING", scoring.x + 28.0f, scoring.y + 28.0f, 17.0f, UI_MAGENTA);
    drawText("High Mark", scoring.x + 28.0f, scoring.y + 78.0f, 32.0f, Colors.RAYWHITE);
    drawParagraph(format("Beat your previous round's score of %d. The target is %d points.",
                         state.run.campaign.previousRoundScore,
                         state.run.campaign.previousRoundScore + 1),
                  scoring.x + 28.0f, scoring.y + 142.0f, cardW - 56.0f, 19.0f, Colors.LIGHTGRAY);
    if (drawButton(Rectangle(scoring.x + 28.0f, scoring.y + cardH - 78.0f,
                             cardW - 56.0f, 48.0f), "Choose Scoring", true,
                   mouse, clicked, UI_MAGENTA_DARK, UI_MAGENTA, 20.0f))
        beginBossChallenge(state, "boss_high_mark");

    drawTextCentered("A scoring challenge is won only by exceeding the previous round's score.",
                     VIRTUAL_WIDTH / 2.0f, 720.0f, 16.0f, Colors.GRAY);
}

private void drawSeasonRewards(ref GameState state, Vector2 mouse, bool clicked)
{
    drawTextCentered("SEASON COMPLETE", VIRTUAL_WIDTH / 2.0f, 64.0f, 38.0f, UI_CYAN);
    drawTextCentered("Choose one reward from these three options.", VIRTUAL_WIDTH / 2.0f, 116.0f, 20.0f, Colors.LIGHTGRAY);

    const float cardW = 385.0f;
    const float cardH = 500.0f;
    const float top = 205.0f;
    const float rewardGap = 35.0f;
    float rewardLeft = (VIRTUAL_WIDTH - (3.0f * cardW + 2.0f * rewardGap)) / 2.0f;

    foreach (i; 0 .. SEASON_REWARD_CHOICES)
    {
        RewardOption reward = state.run.campaign.rewardChoices[i];
        float x = rewardLeft + cast(float) i * (cardW + rewardGap);
        Rectangle card = Rectangle(x, top, cardW, cardH);
        Color accent = i == 1 ? UI_MAGENTA : UI_CYAN;

        DrawRectangleRec(card, withAlpha(UI_BLACK, 248));
        DrawRectangleLinesEx(card, 2.0f, accent);
        drawText(format("REWARD %d", i + 1), x + 22.0f, top + 22.0f, 16.0f, accent);
        drawText(reward.category, x + 22.0f, top + 70.0f, 15.0f, Colors.GRAY);
        float titleY = drawParagraph(reward.name, x + 22.0f, top + 112.0f,
                                     cardW - 44.0f, 28.0f, Colors.RAYWHITE);
        drawParagraph(reward.description, x + 22.0f, titleY + 26.0f,
                      cardW - 44.0f, 19.0f, Colors.LIGHTGRAY);

        if (drawButton(Rectangle(x + 22.0f, top + cardH - 76.0f,
                                 cardW - 44.0f, 48.0f), "Claim This Reward", true,
                       mouse, clicked, UI_CYAN_DARK, accent, 19.0f))
        {
            chooseSeasonReward(state, cast(int) i);
            enterShop(state);
        }
    }

    drawTextCentered("The shop opens after your reward is claimed.", VIRTUAL_WIDTH / 2.0f, 755.0f, 16.0f, Colors.GRAY);
}

private void drawFailure(ref GameState state, Vector2 mouse, bool clicked)
{
    Rectangle panel = Rectangle((VIRTUAL_WIDTH - 620.0f) / 2.0f, 230.0f, 620.0f, 430.0f);
    DrawRectangleRec(panel, UI_BLACK);
    DrawRectangleLinesEx(panel, 2.0f, UI_MAGENTA);
    drawTextCentered("CHALLENGE FAILED", VIRTUAL_WIDTH / 2.0f, 278.0f, 36.0f, UI_MAGENTA);
    drawTextCentered(format("Your score: %d   •   Target: %d",
        state.score, state.run.campaign.previousRoundScore + 1),
        VIRTUAL_WIDTH / 2.0f, 350.0f, 20.0f, Colors.RAYWHITE);
    drawTextCentered(format("Season retry used: %s", state.run.campaign.seasonRetryUsed ? "YES" : "NO"),
        VIRTUAL_WIDTH / 2.0f, 394.0f, 18.0f, Colors.LIGHTGRAY);

    if (!state.run.campaign.seasonRetryUsed)
    {
        drawParagraph("Use this season's additional attempt to replay the boss round from the beginning. All eggs are forfeited.",
                      (VIRTUAL_WIDTH - 470.0f) / 2.0f, 438.0f, 470.0f, 18.0f, Colors.LIGHTGRAY);
        if (drawButton(Rectangle((VIRTUAL_WIDTH - 440.0f) / 2.0f, 560.0f, 440.0f, 52.0f), "Use Season Retry", true,
                       mouse, clicked, UI_MAGENTA_DARK, UI_MAGENTA, 21.0f))
            retryFailedRound(state);
    }
    else
    {
        drawTextCentered("The season's additional attempt has already been used.",
                         VIRTUAL_WIDTH / 2.0f, 455.0f, 18.0f, Colors.LIGHTGRAY);
        if (drawButton(Rectangle((VIRTUAL_WIDTH - 440.0f) / 2.0f, 560.0f, 440.0f, 52.0f), "Start New Run", true,
                       mouse, clicked, UI_MAGENTA_DARK, UI_MAGENTA, 21.0f))
            newGame(state);
    }
}

private void drawCampaignComplete(ref GameState state, Vector2 mouse, bool clicked)
{
    Rectangle panel = Rectangle((VIRTUAL_WIDTH - 620.0f) / 2.0f, 230.0f, 620.0f, 430.0f);
    DrawRectangleRec(panel, UI_BLACK);
    DrawRectangleLinesEx(panel, 2.0f, UI_CYAN);
    drawTextCentered("CAMPAIGN COMPLETE", VIRTUAL_WIDTH / 2.0f, 278.0f, 36.0f, UI_CYAN);
    drawTextCentered("All four seasons have been completed.", VIRTUAL_WIDTH / 2.0f, 354.0f, 21.0f, Colors.RAYWHITE);
    drawTextCentered(format("Final round score: %d   •   Eggs remaining: %d",
        state.score, state.run.eggs), VIRTUAL_WIDTH / 2.0f, 406.0f, 18.0f, Colors.LIGHTGRAY);
    if (drawButton(Rectangle((VIRTUAL_WIDTH - 440.0f) / 2.0f, 555.0f, 440.0f, 52.0f), "Start New Run", true,
                   mouse, clicked, UI_CYAN_DARK, UI_CYAN, 21.0f))
        newGame(state);
}
