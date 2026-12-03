module icons;

// Loads UI icon textures from resources/icons; missing files use a fallback square.

import raylib;
import feeders : FeederKind;
import food : FoodType;
import std.string : toStringz;
import std.traits : EnumMembers;

enum Icon
{
    SEED, INSECT, BERRY, FISH, FLOWER, WORM,
    EGG,
    BIRD_FEEDER, FISH_POND, HUMMINGBIRD_FEEDER, BUG_CATCHER, BERRY_BUSH, DENSE_FEEDER,
    FLOCK,
    NEST_EMPTY, NEST_EGGS
}

immutable Icon[] allIcons = [EnumMembers!Icon];
enum ICON_COUNT = [EnumMembers!Icon].length;

struct IconSet
{
    Texture2D[ICON_COUNT] textures;
}

private string iconFile(Icon icon)
{
    final switch (icon)
    {
        case Icon.SEED:        return "seed.png";
        case Icon.INSECT:      return "insect.png";
        case Icon.BERRY:       return "berry.png";
        case Icon.FISH:        return "fish.png";
        case Icon.FLOWER:      return "flower.png";
        case Icon.WORM:        return "worm.png";
        case Icon.EGG:         return "egg.png";
        case Icon.BIRD_FEEDER: return "bird_feeder.png";
        case Icon.FISH_POND:   return "fish_pond.png";
        case Icon.HUMMINGBIRD_FEEDER: return "hummingbird_feeder.png";
        case Icon.BUG_CATCHER: return "bug_catcher.png";
        case Icon.BERRY_BUSH:  return "berry_bush.png";
        case Icon.DENSE_FEEDER:return "dense_feeder.png";
        case Icon.FLOCK:       return "flock.png";
        case Icon.NEST_EMPTY:  return "nest_empty.png";
        case Icon.NEST_EGGS:   return "nest_eggs.png";
    }
}

// Call after the window exists. `directory` ends with a slash.
IconSet loadIcons(string directory)
{
    IconSet icons;

    foreach (icon; allIcons)
    {
        Texture2D texture = LoadTexture((directory ~ iconFile(icon)).toStringz);

        // A texture id of 0 means the file could not be loaded.
        if (texture.id != 0)
            SetTextureFilter(texture, TextureFilter.TEXTURE_FILTER_BILINEAR);

        icons.textures[icon] = texture;
    }

    return icons;
}

void unloadIcons(ref IconSet icons)
{
    foreach (ref texture; icons.textures)
    {
        if (texture.id != 0)
        {
            UnloadTexture(texture);
            texture.id = 0;
        }
    }
}

Icon foodIcon(FoodType type)
{
    final switch (type)
    {
        case FoodType.SEED:   return Icon.SEED;
        case FoodType.INSECT: return Icon.INSECT;
        case FoodType.BERRY:  return Icon.BERRY;
        case FoodType.FISH:   return Icon.FISH;
        case FoodType.FLOWER: return Icon.FLOWER;
        case FoodType.WORM:   return Icon.WORM;
        case FoodType.EGG:    return Icon.EGG;
    }
}

Icon feederIcon(FeederKind kind)
{
    final switch (kind)
    {
        case FeederKind.BIRD_FEEDER:        return Icon.BIRD_FEEDER;
        case FeederKind.FISH_POND:          return Icon.FISH_POND;
        case FeederKind.HUMMINGBIRD_FEEDER: return Icon.HUMMINGBIRD_FEEDER;
        case FeederKind.BUG_CATCHER:        return Icon.BUG_CATCHER;
        case FeederKind.BERRY_BUSH:         return Icon.BERRY_BUSH;
        case FeederKind.DENSE_FEEDER:       return Icon.DENSE_FEEDER;
    }
}
