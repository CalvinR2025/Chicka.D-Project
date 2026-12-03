module colors;

// Colors for birds, food and shop items, shared by every screen.

import raylib;
import birds;
import food;
import shop_item;

immutable Color UI_CYAN = Color(35, 225, 255, 255);
immutable Color UI_CYAN_DARK = Color(0, 88, 112, 255);
immutable Color UI_MAGENTA = Color(255, 55, 210, 255);
immutable Color UI_MAGENTA_DARK = Color(112, 18, 91, 255);
immutable Color UI_BLACK = Color(5, 7, 13, 255);
immutable Color UI_WHITE = Color(252, 253, 255, 255);
immutable Color UI_TEXT_PRIMARY = Color(252, 253, 255, 255);
immutable Color UI_TEXT_SECONDARY = Color(245, 249, 255, 255);
immutable Color UI_TEXT_MUTED = Color(222, 233, 246, 255);
immutable Color UI_GRID_CELL = Color(14, 20, 31, 255);
immutable Color UI_GRID_HOVER = Color(55, 79, 111, 255);
immutable Color UI_GRID_BORDER = Color(218, 231, 247, 255);

Color birdColor(BirdKind kind)
{
    final switch (kind)
    {
        case BirdKind.SPARROW:     return Colors.ORANGE;
        case BirdKind.SWALLOW:     return Colors.SKYBLUE;
        case BirdKind.ROBIN:       return Colors.RED;
        case BirdKind.FINCH:       return Colors.YELLOW;
        case BirdKind.KINGFISHER:  return Colors.LIME;
        case BirdKind.WREN:        return Colors.PINK;
        case BirdKind.CHICKADEE:   return Colors.LIGHTGRAY;
        case BirdKind.SHRIKE:      return Colors.MAGENTA;
        case BirdKind.CUCKOO:      return Color(160, 160, 255, 255);
        case BirdKind.OSPREY:      return Color(0, 200, 170, 255);
        case BirdKind.HUMMINGBIRD: return Color(255, 120, 200, 255);
        case BirdKind.CROW:        return Color(120, 120, 140, 255);
        case BirdKind.WOODPECKER:  return Color(200, 80, 60, 255);
        case BirdKind.HERON:       return Color(120, 190, 230, 255);
        case BirdKind.OWL:         return Color(190, 150, 100, 255);
        case BirdKind.HAWK:        return UI_MAGENTA;
        case BirdKind.EAGLE:       return UI_CYAN;
        case BirdKind.RAVEN:       return Color(105, 112, 130, 255);
        case BirdKind.VULTURE:     return Color(175, 145, 105, 255);
    }
}

Color foodColor(FoodType type)
{
    final switch (type)
    {
        case FoodType.SEED:   return Colors.BEIGE;
        case FoodType.INSECT: return Colors.LIME;
        case FoodType.BERRY:  return Colors.PURPLE;
        case FoodType.FISH:   return Colors.SKYBLUE;
        case FoodType.FLOWER: return Color(255, 120, 205, 255);
        case FoodType.WORM:   return Color(210, 125, 85, 255);
        case FoodType.EGG:    return Colors.BEIGE;
    }
}

Color shopKindColor(ShopItemKind kind)
{
    final switch (kind)
    {
        case ShopItemKind.BIRD:     return UI_CYAN;
        case ShopItemKind.FEEDER:        return Colors.GOLD;
        case ShopItemKind.FEEDER_UNLOCK: return Color(230, 185, 75, 255);
        case ShopItemKind.TRINKET:  return UI_MAGENTA;
        case ShopItemKind.BIRDER:   return UI_CYAN;
    }
}

Color eggColor()
{
    return Color(250, 244, 220, 255);
}

Color withAlpha(Color color, ubyte alpha)
{
    color.a = alpha;
    return color;
}
